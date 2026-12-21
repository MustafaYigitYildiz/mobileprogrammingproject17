import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/repositories/subscription_repository.dart';
import '../data/services/bank_charge_parser.dart';
import '../data/services/gmail_service.dart';
import '../data/services/notification_reader.dart';
import '../data/services/receipt_parser.dart';
import '../data/services/recurring_detector.dart';
import '../data/services/settings_store.dart';
import '../models/email_models.dart';
import 'subscription_list_vm.dart';

enum ScanState { searching, scanning, saving, done, failed, cancelled }

/// Drives the "Scanning your inbox" screen.
class ScanViewModel extends ChangeNotifier {
  ScanViewModel({
    required EmailSource source,
    required SubscriptionListViewModel list,
    required SettingsStore settings,
    ReceiptParser parser = const RuleBasedReceiptParser(),
    NotificationReader? notifications,
  }) : _notifications = notifications ?? NotificationReader(),
       _source = source, // ignore: prefer_initializing_formals
       _list = list, // ignore: prefer_initializing_formals
       _settings = settings, // ignore: prefer_initializing_formals
       _parser = parser; // ignore: prefer_initializing_formals

  final EmailSource _source;
  final SubscriptionListViewModel _list;
  final SettingsStore _settings;
  final ReceiptParser _parser;
  final NotificationReader _notifications;
  static const _bank = BankChargeParser();
  static const _recurring = RecurringDetector();

  /// Card charges and plain receipts, turned into subscriptions at the end.
  final List<ChargeEvent> _charges = [];

  ScanState state = ScanState.searching;

  /// Gmail searches done / total while in [ScanState.searching].
  int searchesDone = 0;
  int searchesTotal = 0;
  int total = 0;
  int checked = 0;
  String? error;
  MergeResult? result;

  /// Unique services found so far (newest first), for the live list.
  final List<SubscriptionCandidate> found = [];
  final List<SubscriptionCandidate> _all = [];
  bool _cancelled = false;
  bool _disposed = false;

  double get progress => total == 0 ? 0 : checked / total;
  bool get running => state == ScanState.searching || state == ScanState.scanning || state == ScanState.saving;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _fullScan = true;

  Future<void> start({DateTime? since}) async {
    _cancelled = false;
    _fullScan = since == null;
    state = ScanState.searching;
    error = null;
    checked = 0;
    total = 0;
    found.clear();
    _all.clear();
    _charges.clear();
    _notify();
    try {
      final ids = await _source.findBillingMessageIds(
        since: since,
        onProgress: (done, all) {
          searchesDone = done;
          searchesTotal = all;
          _notify();
        },
      );
      // Saved bank / app notifications are read like extra emails.
      final notes = await _notifications.captured();
      if (_cancelled) return;
      total = ids.length + notes.length;
      state = ScanState.scanning;
      _notify();

      // Download a few emails at a time to stay within Gmail's rate limits.
      const parallel = 6;
      for (var i = 0; i < ids.length && !_cancelled; i += parallel) {
        final chunk = ids.sublist(i, (i + parallel).clamp(0, ids.length));
        final messages = await Future.wait(chunk.map((id) => _source.getMessage(id).then<EmailMessage?>((m) => m).catchError((_) => null)));
        for (final m in messages) {
          if (m != null) _process(m);
        }
        checked += chunk.length;
        _notify();
      }
      for (final n in notes) {
        if (_cancelled) break;
        _process(n);
      }
      checked += notes.length;
      _addRecurring();
      await _save();
    } catch (e) {
      if (_cancelled) return;
      error = _friendly(e);
      state = ScanState.failed;
      _notify();
    }
  }

  /// Sends one message to the right parser.
  void _process(EmailMessage m) {
    // Bank alerts and notifications: card charges (approach C).
    if (BankChargeParser.isBankSender(m) || BankChargeParser.isNotification(m)) {
      final charge = _bank.parseBankCharge(m);
      if (charge != null) {
        _charges.add(charge);
        return;
      }
      if (BankChargeParser.isBankSender(m)) return;
    }
    // Merchant receipts (approach A finds more of them).
    final c = _parser.parse(m);
    if (c != null) {
      _all.add(c);
      if (!found.any((f) => f.serviceKey == c.serviceKey)) found.insert(0, c);
      return;
    }
    // Unknown banks, then plain receipts that might repeat (approach B).
    final charge = _bank.parseBankCharge(m) ?? _bank.parseReceiptCharge(m);
    if (charge != null) _charges.add(charge);
  }

  /// Approach B: repeating charges (and known merchants on bank statements).
  void _addRecurring() {
    for (final c in _recurring.detect(_charges)) {
      _all.add(c);
      if (!found.any((f) => f.serviceKey == c.serviceKey)) found.insert(0, c);
    }
    _notify();
  }

  Future<void> _save() async {
    state = ScanState.saving;
    _notify();
    result = await _list.mergeScan(_all, fullScan: _fullScan && _source.complete);
    _settings.lastScan = DateTime.now();
    state = _cancelled ? ScanState.cancelled : ScanState.done;
    _notify();
  }

  /// Stops the scan but keeps what was found so far.
  Future<void> cancel() async {
    if (!running) return;
    _cancelled = true;
    _addRecurring();
    if (_all.isNotEmpty) {
      result = await _list.mergeScan(_all);
    }
    state = ScanState.cancelled;
    _notify();
  }

  static String _friendly(Object e) {
    final s = e.toString();
    if (s.contains('SocketException') || s.contains('ClientException') || s.contains('Failed host lookup')) {
      return 'No internet connection. Check your connection and try again.';
    }
    if (e is GmailApiException && e.status == 401) return 'Gmail access expired. Please connect your account again.';
    if (e is TimeoutException || (e is GmailApiException && e.status == 504)) {
      return 'Gmail is not responding. Check your connection and try again.';
    }
    if (e is GmailApiException && e.status == 403) {
      return 'Gmail API is not enabled for this app, or your account is not a test user yet (see SETUP.md).';
    }
    return 'Something went wrong while reading your inbox. Please try again.';
  }

  /// Background sync used by pull-to-refresh and the weekly auto-scan.
  static Future<MergeResult?> quickSync({
    required EmailSource source,
    required SubscriptionListViewModel list,
    required SettingsStore settings,
  }) async {
    final vm = ScanViewModel(source: source, list: list, settings: settings);
    final last = settings.lastScan;
    await vm.start(since: last?.subtract(const Duration(days: 2)));
    final r = vm.result;
    vm.dispose();
    return r;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
