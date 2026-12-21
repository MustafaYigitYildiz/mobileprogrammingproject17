import '../../models/billing_cycle.dart';
import '../../models/category.dart';
import '../../models/email_models.dart';
import '../../models/subscription.dart';
import 'known_services.dart';
import 'receipt_parser.dart';

/// Approach B: turns charges into subscriptions.
///
/// * A charge whose merchant is a known subscription (e.g. "AMAZON PRIME")
///   is a subscription straight away.
/// * Other merchants need at least two charges of a similar amount about a
///   week, a month or a year apart (e.g. a gym charging 750 TL every month).
class RecurringDetector {
  const RecurringDetector();

  /// Amounts within this ratio of the median count as "the same price".
  static const _priceTolerance = 0.15;

  List<SubscriptionCandidate> detect(List<ChargeEvent> charges, {DateTime? now}) {
    final today = now ?? DateTime.now();
    final groups = <String, List<ChargeEvent>>{};
    for (final c in charges) {
      final key = c.knownName != null ? serviceKeyFor(c.knownName!) : _merchantKey(c.merchant);
      groups.putIfAbsent(key, () => []).add(c);
    }

    final out = <SubscriptionCandidate>[];
    for (final entry in groups.entries) {
      final list = entry.value..sort((a, b) => a.date.compareTo(b.date));
      final knownName = list.first.knownName;
      final cycle = _cycleOf(list);

      if (knownName == null) {
        // Unknown merchant: only a repeating, stable charge is a subscription.
        if (list.length < 2 || cycle == null || !_stablePrice(list)) continue;
        final last = list.last.date;
        if (today.difference(last).inDays > _days(cycle) * 1.6) continue; // stopped paying
      }

      final effectiveCycle = cycle ?? BillingCycle.monthly;
      final known = knownName == null ? null : knownServiceByName(knownName);
      final name = known?.name ?? knownName ?? _prettyName(list.first.merchant);
      var next = DateTime(list.last.date.year, list.last.date.month, list.last.date.day);
      do {
        next = effectiveCycle.addTo(next);
      } while (next.isBefore(DateTime(today.year, today.month, today.day)));

      for (final c in list) {
        out.add(
          SubscriptionCandidate(
            serviceKey: serviceKeyFor(name),
            name: name,
            price: c.amount,
            currency: c.currency,
            cycle: effectiveCycle,
            categoryId: known?.categoryId ?? (knownName == null ? RuleBasedReceiptParser.guessCategory(name) : Category.other),
            renewalDate: c == list.last ? next : null,
            senderEmail: c.source == 'notification'
                ? 'Bank notification'
                : (c.source == 'bank' ? 'Bank card statement' : c.merchant.toLowerCase()),
            accountUrl: known?.accountUrl,
            tmdbProviderId: known?.tmdbProviderId,
            messageId: c.messageId,
            emailDate: c.date,
            subject: '${c.merchant} · ${c.subject}',
          ),
        );
      }
    }
    return out;
  }

  static int _days(BillingCycle c) => switch (c) {
    BillingCycle.weekly => 7,
    BillingCycle.monthly => 30,
    BillingCycle.yearly => 365,
  };

  /// Billing cycle from the gaps between charges (null if irregular).
  static BillingCycle? _cycleOf(List<ChargeEvent> sorted) {
    if (sorted.length < 2) return null;
    final gaps = <int>[];
    for (var i = 1; i < sorted.length; i++) {
      final g = sorted[i].date.difference(sorted[i - 1].date).inDays;
      if (g >= 3) gaps.add(g); // ignore duplicates (email + notification)
    }
    if (gaps.isEmpty) return null;
    gaps.sort();
    final median = gaps[gaps.length ~/ 2];
    if (median >= 6 && median <= 8) return BillingCycle.weekly;
    // 25–35 days, or a missed month (55–65) still counts as monthly
    if ((median >= 25 && median <= 35) || (median >= 55 && median <= 65)) return BillingCycle.monthly;
    if (median >= 350 && median <= 380) return BillingCycle.yearly;
    return null;
  }

  static bool _stablePrice(List<ChargeEvent> list) {
    final prices = list.map((c) => c.amount).toList()..sort();
    final median = prices[prices.length ~/ 2];
    return list.every((c) => (c.amount - median).abs() <= median * _priceTolerance);
  }

  static String _merchantKey(String merchant) => serviceKeyFor(merchant.replaceAll(RegExp(r'\d{3,}'), ''));

  /// "SPORSALONU" → "Sporsalonu", "FIT LIFE GYM" → "Fit Life Gym"
  static String _prettyName(String merchant) =>
      merchant.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).map((w) => w[0].toUpperCase() + w.substring(1)).join(' ');
}
