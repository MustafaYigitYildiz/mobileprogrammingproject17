import 'package:flutter/foundation.dart' hide Category;

import '../data/repositories/subscription_repository.dart';
import '../data/services/currency_service.dart';
import '../data/services/notification_service.dart';
import '../data/services/settings_store.dart';
import '../models/billing_cycle.dart';
import '../models/category.dart';
import '../models/email_models.dart';
import '../models/receipt.dart';
import '../models/subscription.dart';

enum ListFilter { all, paid, free, renewingSoon }

enum SortMode { renewal, price, name }

class CategoryStat {
  final Category category;
  final int count;
  final double monthly;
  const CategoryStat(this.category, this.count, this.monthly);
}

/// All subscriptions and everything the Home, Category and Detail screens
/// compute from them (totals, filters, spend per category, ...).
class SubscriptionListViewModel extends ChangeNotifier {
  SubscriptionListViewModel(this._repo, this._notifications, this._currency, this._settings) {
    _viewMode = _settings.defaultView;
  }

  final SubscriptionRepository _repo;
  final NotificationService _notifications;
  final CurrencyService _currency;
  final SettingsStore _settings;

  List<Subscription> _all = [];
  List<Category> _categories = [];
  bool loaded = false;

  ListFilter filter = ListFilter.all;
  SortMode sort = SortMode.renewal;
  late HomeViewMode _viewMode;

  static const soonDays = 7;

  // ------------------------------------------------------------ getters
  HomeViewMode get viewMode => _viewMode;
  List<Category> get categories => _categories;
  List<Subscription> get active => _all.where((s) => s.isActive).toList();
  String get displayCurrency => _settings.currency;

  Category categoryOf(String id) =>
      _categories.firstWhere((c) => c.id == id, orElse: () => _categories.firstWhere((c) => c.id == Category.other));

  Subscription? byId(String id) {
    for (final s in _all) {
      if (s.id == id) return s;
    }
    return null;
  }

  double toDisplay(double amount, String currency) => _currency.convert(amount, currency, displayCurrency);

  double monthlyInDisplay(Subscription s) => toDisplay(s.monthlyCost, s.currency);

  double get monthlyTotal => active.fold(0.0, (sum, s) => sum + monthlyInDisplay(s));
  int get paidCount => active.where((s) => !s.isFree).length;
  int get freeCount => active.where((s) => s.isFree).length;
  int get renewingThisWeek => active.where((s) => !s.isFree && s.renewsWithin(soonDays)).length;

  List<Subscription> _sorted(Iterable<Subscription> list) {
    final l = list.toList();
    int byRenewal(Subscription a, Subscription b) {
      final ra = a.nextRenewal, rb = b.nextRenewal;
      if (ra == null && rb == null) return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      if (ra == null) return 1;
      if (rb == null) return -1;
      return ra.compareTo(rb);
    }

    switch (sort) {
      case SortMode.renewal:
        l.sort(byRenewal);
      case SortMode.price:
        l.sort((a, b) => monthlyInDisplay(b).compareTo(monthlyInDisplay(a)));
      case SortMode.name:
        l.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    return l;
  }

  List<Subscription> get visible {
    final list = active.where(
      (s) => switch (filter) {
        ListFilter.all => true,
        ListFilter.paid => !s.isFree,
        ListFilter.free => s.isFree,
        ListFilter.renewingSoon => !s.isFree && s.renewsWithin(soonDays),
      },
    );
    return _sorted(list);
  }

  String get sortLabel => switch (sort) {
    SortMode.renewal => 'Sorted by next renewal',
    SortMode.price => 'Sorted by price',
    SortMode.name => 'Sorted by name',
  };

  List<Subscription> inCategory(String categoryId) {
    final saved = sort;
    sort = SortMode.renewal;
    final l = _sorted(active.where((s) => s.categoryId == categoryId));
    sort = saved;
    return l;
  }

  /// Categories that have at least one active subscription, biggest spend first.
  List<CategoryStat> get categoryStats {
    final stats = <CategoryStat>[];
    for (final c in _categories) {
      final subs = active.where((s) => s.categoryId == c.id).toList();
      if (subs.isEmpty) continue;
      stats.add(CategoryStat(c, subs.length, subs.fold(0.0, (t, s) => t + monthlyInDisplay(s))));
    }
    stats.sort((a, b) => b.monthly != a.monthly ? b.monthly.compareTo(a.monthly) : b.count.compareTo(a.count));
    return stats;
  }

  List<Subscription> upcoming({int days = 30}) => _sorted(active.where((s) => !s.isFree && s.renewsWithin(days))).toList();

  List<Subscription> search(String q) {
    final t = q.trim().toLowerCase();
    if (t.isEmpty) return const [];
    return _sorted(
      active.where(
        (s) =>
            s.name.toLowerCase().contains(t) ||
            categoryOf(s.categoryId).name.toLowerCase().contains(t) ||
            (s.plan ?? '').toLowerCase().contains(t),
      ),
    );
  }

  // ------------------------------------------------------------ actions
  Future<void> load() async {
    await _repo.purgeFalseDetections();
    await _repo.normalizeServices();
    await _repo.applyCatalogPrices();
    final subs = await _repo.loadAll();
    _all = await _repo.rollForwardRenewals(subs);
    _categories = await _repo.loadCategories();
    loaded = true;
    notifyListeners();
  }

  Future<void> rescheduleReminders() => _notifications.rescheduleAll(active);

  void setFilter(ListFilter f) {
    filter = f;
    notifyListeners();
  }

  void cycleSort() {
    sort = SortMode.values[(sort.index + 1) % SortMode.values.length];
    notifyListeners();
  }

  void setViewMode(HomeViewMode m) {
    _viewMode = m;
    notifyListeners();
  }

  /// Called after Settings → Default view or Currency changes.
  void refreshFromSettings({bool resetView = false}) {
    if (resetView) _viewMode = _settings.defaultView;
    notifyListeners();
  }

  Subscription newManual({
    required String name,
    String? plan,
    double? price,
    required String currency,
    required BillingCycle cycle,
    required String categoryId,
    DateTime? nextRenewal,
    bool remindEnabled = true,
    int remindDaysBefore = 1,
    String? notes,
  }) {
    final now = DateTime.now();
    return Subscription(
      id: _repo.newId(),
      serviceKey: serviceKeyFor(name),
      name: name,
      plan: plan,
      price: price,
      currency: currency,
      cycle: cycle,
      categoryId: categoryId,
      categoryLocked: true,
      nextRenewal: nextRenewal,
      source: SubscriptionSource.manual,
      remindEnabled: remindEnabled,
      remindDaysBefore: remindDaysBefore,
      notes: notes,
      userEdited: true,
      createdAt: now,
      updatedAt: now,
    );
  }

  Future<void> save(Subscription s) async {
    if (_settings.remindersEnabled && s.remindEnabled && !s.isFree) {
      await _notifications.requestPermission();
    }
    await _repo.upsert(s);
    final i = _all.indexWhere((x) => x.id == s.id);
    if (i == -1) {
      _all.add(s);
    } else {
      _all[i] = s;
    }
    notifyListeners();
    await _notifications.schedule(s);
  }

  Future<Subscription?> markCancelled(String id) async {
    final s = byId(id);
    if (s == null) return null;
    await save(s.copyWith(status: SubscriptionStatus.cancelled));
    return s;
  }

  /// Undo for "Mark as cancelled".
  Future<void> restore(Subscription previous) => save(previous.copyWith(updatedAt: DateTime.now()));

  Future<void> changeCategory(String id, String categoryId) async {
    final s = byId(id);
    if (s == null) return;
    await save(s.copyWith(categoryId: categoryId, categoryLocked: true));
  }

  Future<void> setReminder(String id, {bool? enabled, int? daysBefore}) async {
    final s = byId(id);
    if (s == null) return;
    await save(s.copyWith(remindEnabled: enabled, remindDaysBefore: daysBefore));
  }

  Future<Category> addCategory(String name) async {
    final existing = _categories.where((c) => c.name.toLowerCase() == name.trim().toLowerCase());
    if (existing.isNotEmpty) return existing.first;
    final c = await _repo.addCategory(name, _categories.where((c) => !c.builtIn).length);
    _categories = await _repo.loadCategories();
    notifyListeners();
    return c;
  }

  Future<List<Receipt>> receiptsFor(String id) => _repo.receiptsFor(id);

  Future<MergeResult> mergeScan(List<SubscriptionCandidate> found, {bool fullScan = false}) async {
    final r = await _repo.mergeScanResults(found, fullScan: fullScan);
    await load();
    if (_settings.remindersEnabled && active.any((s) => s.remindEnabled && !s.isFree)) {
      await _notifications.requestPermission();
    }
    await rescheduleReminders();
    return r;
  }

  Future<void> wipe() async {
    await _notifications.cancelAll();
    await _repo.clearAll();
    filter = ListFilter.all;
    await load();
  }
}
