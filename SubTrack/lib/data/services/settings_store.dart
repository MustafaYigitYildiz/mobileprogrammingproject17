import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum HomeViewMode { list, categories }

/// Small key-value settings kept in SharedPreferences.
class SettingsStore {
  SettingsStore(this._p);

  final SharedPreferences _p;

  static Future<SettingsStore> load() async => SettingsStore(await SharedPreferences.getInstance());

  // ---- onboarding / account ----
  bool get onboarded => _p.getBool('onboarded') ?? false;
  set onboarded(bool v) => _p.setBool('onboarded', v);

  /// 'gmail', 'demo' or null (manual only).
  String? get inboxMode => _p.getString('inbox_mode');
  set inboxMode(String? v) => v == null ? _p.remove('inbox_mode') : _p.setString('inbox_mode', v);

  String? get accountEmail => _p.getString('account_email');
  set accountEmail(String? v) => v == null ? _p.remove('account_email') : _p.setString('account_email', v);

  DateTime? get lastScan {
    final ms = _p.getInt('last_scan');
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  set lastScan(DateTime? v) => v == null ? _p.remove('last_scan') : _p.setInt('last_scan', v.millisecondsSinceEpoch);

  // ---- preferences ----
  bool get autoScanWeekly => _p.getBool('auto_scan') ?? true;
  set autoScanWeekly(bool v) => _p.setBool('auto_scan', v);

  HomeViewMode get defaultView => _p.getString('default_view') == 'categories' ? HomeViewMode.categories : HomeViewMode.list;
  set defaultView(HomeViewMode v) => _p.setString('default_view', v.name);

  String get currency => _p.getString('currency') ?? 'USD';
  set currency(String v) => _p.setString('currency', v);

  bool get soundsEnabled => _p.getBool('sounds') ?? true;
  set soundsEnabled(bool v) => _p.setBool('sounds', v);

  bool get remindersEnabled => _p.getBool('reminders') ?? true;
  set remindersEnabled(bool v) => _p.setBool('reminders', v);

  ThemeMode get themeMode => switch (_p.getString('theme')) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };
  set themeMode(ThemeMode v) => _p.setString('theme', v.name);

  // ---- notification bookkeeping ----
  Set<String> get notifiedKeys => (_p.getStringList('notified') ?? const []).toSet();
  set notifiedKeys(Set<String> v) => _p.setStringList('notified', v.toList());

  // ---- caches ----
  String? getCache(String key) => _p.getString('cache_$key');
  void setCache(String key, String value) => _p.setString('cache_$key', value);

  Future<void> clearAccount() async {
    await _p.remove('inbox_mode');
    await _p.remove('account_email');
    await _p.remove('last_scan');
    await _p.remove('notified');
    await _p.setBool('onboarded', false);
  }
}
