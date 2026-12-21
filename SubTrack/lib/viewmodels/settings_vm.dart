import 'package:flutter/material.dart';

import '../core/feedback.dart';
import '../data/services/currency_service.dart';
import '../data/services/notification_reader.dart';
import '../data/services/notification_service.dart';
import '../data/services/settings_store.dart';
import 'subscription_list_vm.dart';

/// Settings screen state. Changes are saved immediately.
class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel(this._store, this._notifications, this._currency, this._list);

  final SettingsStore _store;
  final NotificationService _notifications;
  final CurrencyService _currency;
  final SubscriptionListViewModel _list;

  ThemeMode get themeMode => _store.themeMode;
  String get currency => _store.currency;
  HomeViewMode get defaultView => _store.defaultView;
  bool get remindersEnabled => _store.remindersEnabled;
  bool get autoScanWeekly => _store.autoScanWeekly;
  bool get soundsEnabled => _store.soundsEnabled;

  final NotificationReader _reader = NotificationReader();
  bool notificationAccess = false;

  /// Re-checks Android's "Notification access" (called on resume).
  Future<void> refreshNotificationAccess() async {
    final v = await _reader.isEnabled();
    if (v != notificationAccess) {
      notificationAccess = v;
      notifyListeners();
    }
  }

  /// Android only lets the user change this in system settings.
  Future<void> openNotificationAccess() => _reader.openSettings();

  void setSounds(bool v) {
    _store.soundsEnabled = v;
    Sfx.enabled = v;
    notifyListeners();
  }

  DateTime? get lastScan => _store.lastScan;

  void setThemeMode(ThemeMode m) {
    _store.themeMode = m;
    notifyListeners();
  }

  Future<void> setCurrency(String code) async {
    _store.currency = code;
    await _currency.load();
    _list.refreshFromSettings();
    notifyListeners();
  }

  void setDefaultView(HomeViewMode v) {
    _store.defaultView = v;
    _list.refreshFromSettings(resetView: true);
    notifyListeners();
  }

  void setAutoScan(bool v) {
    _store.autoScanWeekly = v;
    notifyListeners();
  }

  /// Returns false if the user refused the Android notification permission.
  Future<bool> setReminders(bool v) async {
    var granted = true;
    if (v) granted = await _notifications.requestPermission();
    _store.remindersEnabled = v;
    notifyListeners();
    if (v) {
      await _list.rescheduleReminders();
    } else {
      await _notifications.cancelAll();
    }
    return granted;
  }

  void refresh() => notifyListeners();
}
