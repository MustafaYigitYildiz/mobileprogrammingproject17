import 'dart:convert';

import 'package:flutter/services.dart';

import '../../models/email_models.dart';

/// Bridge to the Android notification listener (MainActivity.kt /
/// SubTrackNotificationListener.kt). The user turns it on in Android's
/// "Notification access" settings; after that, notifications that contain an
/// amount (bank card alerts, app receipts) are kept on the phone and are read
/// during every scan, like extra emails.
class NotificationReader {
  static const _channel = MethodChannel('subtrack/notifications');

  Future<bool> isEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openSettings() => _channel.invokeMethod('openSettings');

  Future<void> clear() => _channel.invokeMethod('clear');

  /// Saved notifications, as email-like messages for the parsers.
  Future<List<EmailMessage>> captured() async {
    try {
      final raw = await _channel.invokeMethod<String>('getAll') ?? '[]';
      final list = jsonDecode(raw) as List;
      return [
        for (final item in list.cast<Map<String, dynamic>>())
          EmailMessage(
            id: 'notif:${item['id']}',
            fromName: item['app'] as String? ?? '',
            fromEmail: 'notification@${item['package']}',
            subject: item['title'] as String? ?? '',
            date: DateTime.fromMillisecondsSinceEpoch((item['time'] as num?)?.toInt() ?? 0),
            body: item['text'] as String? ?? '',
          ),
      ];
    } catch (_) {
      return const [];
    }
  }
}
