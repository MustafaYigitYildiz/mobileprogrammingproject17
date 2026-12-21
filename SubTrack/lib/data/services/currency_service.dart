import 'dart:convert';

import 'package:http/http.dart' as http;

import 'settings_store.dart';

/// Converts prices into the currency chosen in Settings, using the free
/// Frankfurter API (European Central Bank rates, no key needed).
/// Rates are cached for 12 hours; offline it uses the last known rates.
class CurrencyService {
  CurrencyService(this._settings, {http.Client? client}) : _http = client ?? http.Client();

  final SettingsStore _settings;
  final http.Client _http;

  static const supported = ['USD', 'EUR', 'GBP', 'TRY'];

  /// Units per 1 USD. Rough fallback used only before the first download.
  Map<String, double> _rates = const {'USD': 1, 'EUR': 0.86, 'GBP': 0.75, 'TRY': 42.0};
  bool _live = false;

  bool get hasLiveRates => _live;

  Future<void> load() async {
    final cached = _settings.getCache('fx');
    if (cached != null) {
      final m = jsonDecode(cached) as Map<String, dynamic>;
      _rates = (m['rates'] as Map).map((k, v) => MapEntry(k as String, (v as num).toDouble()));
      _live = true;
      final age = DateTime.now().millisecondsSinceEpoch - (m['t'] as int);
      if (age < const Duration(hours: 12).inMilliseconds) return;
    }
    await _refresh();
  }

  Future<void> _refresh() async {
    const urls = [
      'https://api.frankfurter.dev/v1/latest?base=USD&symbols=EUR,GBP,TRY',
      'https://api.frankfurter.app/latest?from=USD&to=EUR,GBP,TRY',
    ];
    for (final url in urls) {
      try {
        final res = await _http.get(Uri.parse(url)).timeout(const Duration(seconds: 6));
        if (res.statusCode != 200) continue;
        final json = jsonDecode(res.body) as Map<String, dynamic>;
        final rates = <String, double>{'USD': 1};
        (json['rates'] as Map).forEach((k, v) => rates[k as String] = (v as num).toDouble());
        if (rates.length < 4) continue;
        _rates = rates;
        _live = true;
        _settings.setCache('fx', jsonEncode({'t': DateTime.now().millisecondsSinceEpoch, 'rates': rates}));
        return;
      } catch (_) {
        // try the next mirror / keep cached rates
      }
    }
  }

  double convert(double amount, String from, String to) {
    if (from == to) return amount;
    final f = _rates[from], t = _rates[to];
    if (f == null || t == null) return amount;
    return amount / f * t;
  }
}
