import 'dart:ui';

import 'package:intl/intl.dart';

import '../models/subscription.dart';

const currencySymbols = {'USD': r'$', 'EUR': '€', 'GBP': '£', 'TRY': '₺'};
const currencyNames = {'USD': r'USD ($)', 'EUR': 'EUR (€)', 'GBP': 'GBP (£)', 'TRY': 'TRY (₺)'};

final _money = NumberFormat('#,##0.00', 'en_US');
final _count = NumberFormat('#,##0', 'en_US');

/// 15.49, 'USD' -> "$15.49"
String formatMoney(double amount, String currency) => '${currencySymbols[currency] ?? '$currency '}${_money.format(amount)}';

String formatCount(int n) => _count.format(n);

/// "Nov 9, 2026"
String formatDate(DateTime d) => DateFormat('MMM d, y', 'en_US').format(d);

/// "Nov 21"
String formatShortDate(DateTime d) => DateFormat('MMM d', 'en_US').format(d);

/// "today, 09:12" / "yesterday, 18:40" / "Nov 3, 09:12"
String formatRelativeTime(DateTime d) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(d.year, d.month, d.day);
  final time = DateFormat('HH:mm').format(d);
  if (day == today) return 'today, $time';
  if (day == today.subtract(const Duration(days: 1))) return 'yesterday, $time';
  return '${formatShortDate(d)}, $time';
}

/// "Renews in 2 days", "Renews tomorrow", "Renews Nov 21", "Free plan"
String renewalText(Subscription s) {
  if (!s.isActive) return 'Cancelled';
  final days = s.daysUntilRenewal();
  if (days == null) return s.isFree ? 'Free plan' : 'No renewal date';
  if (days == 0) return 'Renews today';
  if (days == 1) return 'Renews tomorrow';
  if (days <= 7) return 'Renews in $days days';
  return 'Renews ${formatShortDate(s.nextRenewal!)}';
}

/// Short pill text for the detail screen.
String renewalPill(Subscription s) {
  final days = s.daysUntilRenewal();
  if (days == null) return s.isFree ? 'Free plan' : 'No date';
  if (days == 0) return 'Renews today';
  if (days == 1) return 'Renews tomorrow';
  return 'Renews in $days days';
}

String daysBeforeText(int days) => days == 1 ? '1 day before' : '$days days before';

/// Country used for streaming catalogues (e.g. "TR").
String deviceRegion() => PlatformDispatcher.instance.locale.countryCode?.toUpperCase() ?? 'US';

String plural(int n, String one, [String? many]) => n == 1 ? '$n $one' : '$n ${many ?? '${one}s'}';
