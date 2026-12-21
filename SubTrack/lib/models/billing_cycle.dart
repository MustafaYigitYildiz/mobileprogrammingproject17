/// How often a subscription is charged.
enum BillingCycle {
  weekly,
  monthly,
  yearly;

  String get label => switch (this) {
    BillingCycle.weekly => 'Weekly',
    BillingCycle.monthly => 'Monthly',
    BillingCycle.yearly => 'Yearly',
  };

  /// Short suffix shown under prices, e.g. "/ month".
  String get perLabel => switch (this) {
    BillingCycle.weekly => '/ week',
    BillingCycle.monthly => '/ month',
    BillingCycle.yearly => '/ year',
  };

  String get perWord => switch (this) {
    BillingCycle.weekly => 'per week',
    BillingCycle.monthly => 'per month',
    BillingCycle.yearly => 'per year',
  };

  /// Multiply a price in this cycle by this factor to get a monthly cost.
  double get monthlyFactor => switch (this) {
    BillingCycle.weekly => 52 / 12,
    BillingCycle.monthly => 1,
    BillingCycle.yearly => 1 / 12,
  };

  /// Multiply a price in this cycle by this factor to get a yearly cost.
  double get yearlyFactor => monthlyFactor * 12;

  /// The next charge date after [date].
  DateTime addTo(DateTime date) {
    switch (this) {
      case BillingCycle.weekly:
        return DateTime(date.year, date.month, date.day + 7);
      case BillingCycle.monthly:
        return _addMonths(date, 1);
      case BillingCycle.yearly:
        return _addMonths(date, 12);
    }
  }

  static BillingCycle fromName(String? name) => BillingCycle.values.firstWhere((c) => c.name == name, orElse: () => BillingCycle.monthly);
}

/// Adds months while keeping the day valid (Jan 31 + 1 month = Feb 28/29).
DateTime _addMonths(DateTime d, int months) {
  final targetMonth = d.month + months;
  final year = d.year + (targetMonth - 1) ~/ 12;
  final month = (targetMonth - 1) % 12 + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, d.day > lastDay ? lastDay : d.day);
}
