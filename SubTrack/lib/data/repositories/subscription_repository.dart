import 'dart:math';

import 'package:sqflite/sqflite.dart';

import '../../models/billing_cycle.dart';
import '../../models/category.dart';
import '../../models/email_models.dart';
import '../../models/receipt.dart';
import '../../models/subscription.dart';
import '../services/known_services.dart';
import '../services/local_database.dart';
import '../services/price_catalog.dart';
import '../services/receipt_parser.dart';

class MergeResult {
  final int added;
  final int updated;
  final int receipts;

  /// Subscriptions removed because they were cancelled or stopped.
  final int ended;
  const MergeResult(this.added, this.updated, this.receipts, [this.ended = 0]);
}

/// Single source of truth for subscriptions. Merges Gmail results with the
/// user's own edits so a rescan never overwrites what the user changed.
class SubscriptionRepository {
  SubscriptionRepository(this._local);

  final LocalDatabase _local;
  Database get _db => _local.db;
  final _random = Random();

  String newId() => '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_random.nextInt(1 << 20).toRadixString(36)}';

  Future<List<Subscription>> loadAll() async {
    final rows = await _db.query('subscriptions');
    return rows.map(Subscription.fromMap).toList();
  }

  Future<List<Category>> loadCategories() async {
    final rows = await _db.query('categories', orderBy: 'sort_order, name');
    return rows.map(Category.fromMap).toList();
  }

  Future<Category> addCategory(String name, int existingCustomCount) async {
    final id = 'c_${newId()}';
    final c = Category(
      id: id,
      name: name.trim(),
      color: Category.customPalette[existingCustomCount % Category.customPalette.length],
      iconKey: 'star',
      sortOrder: 50 + existingCustomCount,
    );
    await _db.insert('categories', c.toMap());
    return c;
  }

  Future<void> upsert(Subscription s) => _db.insert('subscriptions', s.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> delete(String id) async {
    await _db.delete('receipts', where: 'subscription_id = ?', whereArgs: [id]);
    await _db.delete('subscriptions', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Receipt>> receiptsFor(String id) async {
    final rows = await _db.query('receipts', where: 'subscription_id = ?', whereArgs: [id], orderBy: 'date DESC');
    return rows.map(Receipt.fromMap).toList();
  }

  /// Older versions sometimes turned shop / food orders into "subscriptions"
  /// (e.g. "Sipariş edildi: …"). Removes Gmail-detected entries whose
  /// receipts are all order emails, unless the user edited them.
  Future<int> purgeFalseDetections() async {
    var removed = 0;
    for (final s in await loadAll()) {
      if (s.source != SubscriptionSource.gmail || s.userEdited) continue;
      final receipts = await receiptsFor(s.id);
      if (receipts.isNotEmpty && receipts.every((r) => RuleBasedReceiptParser.isOrderSubject(r.subject))) {
        await delete(s.id);
        removed++;
      }
    }
    return removed;
  }

  /// v1.3: "Prime Video" is part of Amazon Prime in Türkiye. Merges an older
  /// separate Prime Video entry into Amazon Prime.
  Future<void> normalizeServices() async {
    final all = await loadAll();
    for (final s in all.where((s) => s.serviceKey == 'prime video')) {
      final prime = all.where((p) => p.serviceKey == 'amazon prime').toList();
      if (prime.isNotEmpty) {
        await _db.update('receipts', {'subscription_id': prime.first.id}, where: 'subscription_id = ?', whereArgs: [s.id]);
        await _db.delete('subscriptions', where: 'id = ?', whereArgs: [s.id]);
      } else {
        await _db.update('subscriptions', {'service_key': 'amazon prime', 'name': 'Amazon Prime'}, where: 'id = ?', whereArgs: [s.id]);
      }
    }
  }

  /// Uses the current Türkiye list price for well-known services instead of
  /// an amount read from an email (unless the user typed the price).
  Future<void> applyCatalogPrices() async {
    for (final s in await loadAll()) {
      if (s.source != SubscriptionSource.gmail || s.userEdited || s.isFree || !s.isActive) continue;
      final r = PriceCatalog.resolve(
        s.name,
        planText: '${s.plan ?? ''} ${s.cycle == BillingCycle.yearly ? 'yıllık' : ''}',
        emailPrice: s.price,
        emailCurrency: s.currency,
      );
      if (r == null) continue;
      if (r.price != s.price || r.currency != s.currency || r.note != s.priceNote || r.cycle != s.cycle) {
        await upsert(s.copyWith(price: r.price, currency: r.currency, cycle: r.cycle, plan: '${r.plan} plan', priceNote: r.note));
      }
    }
  }

  Future<DateTime?> _lastReceipt(String subId) async {
    final v = Sqflite.firstIntValue(await _db.rawQuery('SELECT MAX(date) FROM receipts WHERE subscription_id = ?', [subId]));
    return v == null ? null : DateTime.fromMillisecondsSinceEpoch(v);
  }

  /// A service that emails a receipt every billing period but has not sent
  /// one for much longer than a period has most likely ended.
  Future<bool> _looksStopped(Subscription s, DateTime now) async {
    final rows = await _db.query('receipts', columns: ['date'], where: 'subscription_id = ?', whereArgs: [s.id], orderBy: 'date');
    if (rows.isEmpty) return false;
    final dates = rows.map((r) => DateTime.fromMillisecondsSinceEpoch(r['date'] as int)).toList();
    if (rows.length == 1) {
      // v1.4: one monthly/weekly payment and nothing for over two periods
      // (e.g. Coursera Plus paid once, then only course emails). Marketplace
      // memberships (Amazon Prime, Trendyol Plus, Hepsiburada Premium) are
      // skipped: they don't email every month.
      if (s.cycle == BillingCycle.yearly) return false;
      if (knownServiceByName(s.name)?.gmailHint != null) return false;
      final period = s.cycle == BillingCycle.weekly ? 7 : 30;
      return now.difference(dates.single).inDays > period * 2 + 7;
    }
    final gaps = <int>[for (var i = 1; i < dates.length; i++) dates[i].difference(dates[i - 1]).inDays]..sort();
    final median = gaps[gaps.length ~/ 2];
    final period = switch (s.cycle) {
      BillingCycle.weekly => 7,
      BillingCycle.monthly => 30,
      BillingCycle.yearly => 365,
    };
    final sendsEveryPeriod = median >= period * 0.6 && median <= period * 1.5;
    return sendsEveryPeriod && now.difference(dates.last).inDays > period * 1.6 + 7;
  }

  /// Moves renewal dates that are in the past to the next billing date.
  Future<List<Subscription>> rollForwardRenewals(List<Subscription> subs) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final out = <Subscription>[];
    for (final s in subs) {
      var r = s.nextRenewal;
      if (s.isActive && r != null && r.isBefore(today)) {
        while (r!.isBefore(today)) {
          r = s.cycle.addTo(r);
        }
        final updated = s.copyWith(nextRenewal: r);
        await upsert(updated);
        out.add(updated);
      } else {
        out.add(s);
      }
    }
    return out;
  }

  /// Adds the result of a Gmail scan to the database.
  /// The price to show for a service: the newest receipt, unless it is far
  /// away from the usual price (e.g. a one-off purchase from the same sender).
  static SubscriptionCandidate pickPriced(List<SubscriptionCandidate> newestFirst) {
    final paid = newestFirst.where((c) => c.price != null).toList();
    if (paid.length < 3) return paid.isEmpty ? newestFirst.first : paid.first;
    final sorted = paid.map((c) => c.price!).toList()..sort();
    final median = sorted[sorted.length ~/ 2];
    return paid.firstWhere((c) => c.price! >= median * 0.5 && c.price! <= median * 1.6, orElse: () => paid.first);
  }

  /// [fullScan] = the whole inbox was scanned, so receipts that no longer
  /// qualify (e.g. product orders found by an older version) are removed.
  Future<MergeResult> mergeScanResults(List<SubscriptionCandidate> all, {bool fullScan = false}) async {
    // Cancellation emails are handled after the receipts.
    final cancelledOn = <String, DateTime>{};
    for (final c in all.where((c) => c.isCancellation)) {
      final d = cancelledOn[c.serviceKey];
      if (d == null || c.emailDate.isAfter(d)) cancelledOn[c.serviceKey] = c.emailDate;
    }
    final found = all.where((c) => !c.isCancellation).toList();
    final groups = <String, List<SubscriptionCandidate>>{};
    for (final c in found) {
      groups.putIfAbsent(c.serviceKey, () => []).add(c);
    }
    final existing = {for (final s in await loadAll()) s.serviceKey: s};
    var added = 0, updated = 0, receipts = 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (final entry in groups.entries) {
      final list = entry.value..sort((a, b) => b.emailDate.compareTo(a.emailDate));
      final latest = list.first;
      final latestPaid = pickPriced(list);
      final isFree = latestPaid.price == null;
      // Current Türkiye list price for known services (v1.3).
      final listPrice = isFree
          ? null
          : PriceCatalog.resolve(
              latestPaid.name,
              planText: '${latestPaid.plan ?? ''} ${latestPaid.subject} ${latestPaid.cycle == BillingCycle.yearly ? 'yıllık' : ''}',
              emailPrice: latestPaid.price,
              emailCurrency: latestPaid.currency,
            );

      DateTime? renewal;
      for (final c in list) {
        if (c.renewalDate != null) {
          renewal = c.renewalDate;
          break;
        }
      }
      if (renewal == null && !isFree) {
        var r = DateTime(latestPaid.emailDate.year, latestPaid.emailDate.month, latestPaid.emailDate.day);
        do {
          r = latestPaid.cycle.addTo(r);
        } while (r.isBefore(today));
        renewal = r;
      }
      final firstSeen = list.map((c) => c.emailDate).reduce((a, b) => a.isBefore(b) ? a : b);

      final old = existing[entry.key];
      final subId = old?.id ?? newId();

      Future<int> countReceipts() async =>
          Sqflite.firstIntValue(await _db.rawQuery('SELECT COUNT(*) FROM receipts WHERE subscription_id = ?', [subId])) ?? 0;
      if (fullScan && old != null) {
        final keep = list.map((c) => c.messageId).toList();
        await _db.delete(
          'receipts',
          where: 'subscription_id = ? AND message_id NOT IN (${List.filled(keep.length, '?').join(',')})',
          whereArgs: [subId, ...keep],
        );
      }
      final before = await countReceipts();
      final batch = _db.batch();
      for (final c in list) {
        batch.insert(
          'receipts',
          Receipt(
            messageId: c.messageId,
            subscriptionId: subId,
            date: c.emailDate,
            amount: c.price,
            currency: c.currency,
            subject: c.subject,
          ).toMap(),
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }
      await batch.commit(noResult: true);
      final count = await countReceipts();
      final inserted = count - before;
      if (inserted > 0) receipts += inserted;

      if (old == null) {
        await upsert(
          Subscription(
            id: subId,
            serviceKey: entry.key,
            name: latestPaid.name,
            plan: listPrice == null ? latestPaid.plan : '${listPrice.plan} plan',
            price: listPrice?.price ?? latestPaid.price,
            currency: listPrice?.currency ?? latestPaid.currency,
            cycle: listPrice?.cycle ?? latestPaid.cycle,
            priceNote: listPrice?.note,
            categoryId: latestPaid.categoryId,
            nextRenewal: renewal,
            source: SubscriptionSource.gmail,
            senderEmail: latestPaid.senderEmail,
            accountUrl: latestPaid.accountUrl,
            tmdbProviderId: latestPaid.tmdbProviderId,
            firstDetected: firstSeen,
            receiptCount: count,
            createdAt: now,
            updatedAt: now,
          ),
        );
        added++;
      } else {
        var s = old.copyWith(receiptCount: count, updatedAt: old.updatedAt);
        final reactivate = !old.isActive && !isFree && latest.emailDate.isAfter(old.updatedAt);
        if (reactivate) s = s.copyWith(status: SubscriptionStatus.active);
        if (!old.userEdited) {
          final keepRenewal = old.nextRenewal != null && renewal != null && old.nextRenewal!.isAfter(renewal);
          s = s.copyWith(
            plan: listPrice == null ? (latestPaid.plan ?? old.plan) : '${listPrice.plan} plan',
            price: listPrice?.price ?? latestPaid.price,
            currency: listPrice?.currency ?? latestPaid.currency,
            cycle: listPrice?.cycle ?? latestPaid.cycle,
            priceNote: listPrice?.note,
            nextRenewal: keepRenewal ? old.nextRenewal : renewal,
          );
        }
        if (!old.categoryLocked) s = s.copyWith(categoryId: latestPaid.categoryId);
        s = s.copyWith(
          accountUrl: old.accountUrl ?? latestPaid.accountUrl,
          tmdbProviderId: old.tmdbProviderId ?? latestPaid.tmdbProviderId,
          senderEmail: old.senderEmail ?? latestPaid.senderEmail,
          firstDetected: old.firstDetected == null || firstSeen.isBefore(old.firstDetected!) ? firstSeen : old.firstDetected,
          updatedAt: reactivate ? now : old.updatedAt,
        );
        await upsert(s);
        if (inserted > 0 || reactivate) updated++;
      }
    }

    // Cancellations: newer than the last receipt → remove from the list.
    var ended = 0;
    final byKey = {for (final s in await loadAll()) s.serviceKey: s};
    for (final e in cancelledOn.entries) {
      final s = byKey[e.key];
      if (s == null || !s.isActive) continue;
      final last = await _lastReceipt(s.id);
      if (last == null || e.value.isAfter(last)) {
        await upsert(s.copyWith(status: SubscriptionStatus.cancelled, updatedAt: now));
        ended++;
      }
    }
    // A full scan also retires services that stopped sending receipts.
    if (fullScan) {
      for (final s in byKey.values) {
        if (!s.isActive || s.isFree || s.userEdited || s.source != SubscriptionSource.gmail) continue;
        if (cancelledOn.containsKey(s.serviceKey)) continue;
        // Nothing in the whole inbox supports it any more (e.g. an old false
        // detection from an advert): hide it. A new receipt brings it back.
        if (!groups.containsKey(s.serviceKey) || await _looksStopped(s, now)) {
          await upsert(s.copyWith(status: SubscriptionStatus.cancelled, updatedAt: now));
          ended++;
        }
      }
    }
    return MergeResult(added, updated, receipts, ended);
  }

  Future<void> clearAll() => _local.wipe();
}
