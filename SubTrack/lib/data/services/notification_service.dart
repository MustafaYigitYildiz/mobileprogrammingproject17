import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../core/formatters.dart';
import '../../models/subscription.dart';
import 'settings_store.dart';

abstract class ReminderScheduler {
  Future<void> schedule(Subscription s);
  Future<void> cancel(String subscriptionId);
}

/// Renewal reminders. By default a reminder is shown at 09:00 one day before
/// each charge ("Netflix renews tomorrow"). Reminders for the next three
/// renewals are scheduled ahead, so they arrive even if the app isn't opened,
/// and they survive phone restarts.
class NotificationService implements ReminderScheduler {
  NotificationService(this._settings);

  final SettingsStore _settings;
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();

  /// Called with a subscription id when the user taps a reminder.
  void Function(String subscriptionId)? onOpen;
  String? launchSubscriptionId;
  bool _ready = false;

  static const _channelId = 'renewal_reminders';
  static const _reminderHour = 9;
  static const _occurrences = 3;

  Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (_) {
      // Unknown zone id: fall back to UTC offsets handled by tz.local.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_subtrack')),
      onDidReceiveNotificationResponse: (r) {
        final id = r.payload;
        if (id != null && id.isNotEmpty) onOpen?.call(id);
      },
    );
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      launchSubscriptionId = launch!.notificationResponse?.payload;
    }
    _ready = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Asks for the Android 13+ notification permission. Returns true if allowed.
  Future<bool> requestPermission() async {
    if (kIsWeb) return false;
    return await _android?.requestNotificationsPermission() ?? true;
  }

  NotificationDetails get _details => const NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Renewal reminders',
      channelDescription: 'A reminder the day before a subscription is charged',
      importance: Importance.high,
      priority: Priority.high,
      color: Color(0xFF4F46E5),
      category: AndroidNotificationCategory.reminder,
    ),
  );

  /// Stable notification ids: 4 slots per subscription.
  static int _baseId(String subscriptionId) {
    var h = 0;
    for (final c in subscriptionId.codeUnits) {
      h = (h * 31 + c) & 0x0FFFFFFF;
    }
    return (h % 100000000) * 4;
  }

  static String _key(Subscription s, DateTime renewal) => '${s.id}@${DateFormat('yyyy-MM-dd').format(renewal)}';

  static String titleFor(Subscription s, int daysBefore) {
    if (daysBefore <= 0) return '${s.name} renews today';
    if (daysBefore == 1) return '${s.name} renews tomorrow';
    return '${s.name} renews in $daysBefore days';
  }

  static String bodyFor(Subscription s, DateTime renewal) {
    final when = DateFormat('MMM d').format(renewal);
    final price = s.isFree ? 'Your plan' : '${formatMoney(s.price!, s.currency)} will be charged';
    return '$price on $when. Tap to review or cancel it.';
  }

  @override
  Future<void> schedule(Subscription s) async {
    await cancel(s.id);
    if (!_settings.remindersEnabled || !s.isActive || !s.remindEnabled || s.isFree || s.nextRenewal == null) return;

    final now = tz.TZDateTime.now(tz.local);
    final notified = _settings.notifiedKeys;
    var renewal = s.nextRenewal!;
    for (var k = 0; k < _occurrences; k++) {
      final day = DateTime(renewal.year, renewal.month, renewal.day);
      final fireDay = day.subtract(Duration(days: s.remindDaysBefore));
      final at = tz.TZDateTime(tz.local, fireDay.year, fireDay.month, fireDay.day, _reminderHour);
      final renewalMoment = tz.TZDateTime(tz.local, day.year, day.month, day.day, 23, 59);
      final key = _key(s, day);
      if (at.isAfter(now)) {
        await _plugin.zonedSchedule(
          id: _baseId(s.id) + k,
          scheduledDate: at,
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: titleFor(s, s.remindDaysBefore),
          body: bodyFor(s, day),
          payload: s.id,
        );
      } else if (k == 0 && renewalMoment.isAfter(now) && !notified.contains(key)) {
        // The reminder time already passed (e.g. added the day before):
        // show it right away, once.
        final daysLeft = day.difference(DateTime(now.year, now.month, now.day)).inDays;
        await _plugin.show(
          id: _baseId(s.id) + 3,
          title: titleFor(s, daysLeft),
          body: bodyFor(s, day),
          notificationDetails: _details,
          payload: s.id,
        );
        _settings.notifiedKeys = {...notified, key};
      }
      renewal = s.cycle.addTo(renewal);
    }
  }

  Future<void> rescheduleAll(Iterable<Subscription> subs) async {
    await _plugin.cancelAllPendingNotifications();
    for (final s in subs) {
      await schedule(s);
    }
  }

  @override
  Future<void> cancel(String subscriptionId) async {
    final base = _baseId(subscriptionId);
    for (var i = 0; i < _occurrences; i++) {
      await _plugin.cancel(id: base + i);
    }
  }

  Future<void> cancelAll() => _plugin.cancelAll();
}
