import 'package:flutter/foundation.dart';

import '../data/services/gmail_service.dart';
import '../data/services/google_auth_service.dart';
import '../data/services/settings_store.dart';

enum InboxMode { none, gmail, demo }

enum ConnectResult { connected, cancelled, notConfigured, failed }

/// Who is signed in and where emails come from.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel(this._auth, this._settings) {
    _mode = switch (_settings.inboxMode) {
      'gmail' => InboxMode.gmail,
      'demo' => InboxMode.demo,
      _ => InboxMode.none,
    };
    _email = _settings.accountEmail;
  }

  final AuthService _auth;
  final SettingsStore _settings;

  InboxMode _mode = InboxMode.none;
  String? _email;
  bool _busy = false;
  String? lastError;

  InboxMode get mode => _mode;
  String? get email => _email;
  bool get busy => _busy;
  bool get isConnected => _mode != InboxMode.none;
  bool get isDemo => _mode == InboxMode.demo;

  static const demoEmail = 'demo@subtrack.app';

  EmailSource? get emailSource => switch (_mode) {
    InboxMode.gmail => GmailService(_auth),
    InboxMode.demo => DemoEmailSource(),
    InboxMode.none => null,
  };

  /// For the weekly auto-scan: never opens Google's permission screen.
  EmailSource? get backgroundEmailSource => switch (_mode) {
    InboxMode.gmail => GmailService(_auth, allowPrompt: false),
    InboxMode.demo => DemoEmailSource(),
    InboxMode.none => null,
  };

  /// Restores a Google session silently on app start.
  Future<void> restore() async {
    if (_mode != InboxMode.gmail) return;
    final email = await _auth.restoreSession();
    if (email != null && email != _email) {
      _email = email;
      _settings.accountEmail = email;
      notifyListeners();
    }
  }

  Future<ConnectResult> connectGmail() async {
    _busy = true;
    lastError = null;
    notifyListeners();
    try {
      final email = await _auth.signIn();
      _mode = InboxMode.gmail;
      _email = email;
      _settings
        ..inboxMode = 'gmail'
        ..accountEmail = email
        ..onboarded = true;
      return ConnectResult.connected;
    } on AuthCancelledException {
      return ConnectResult.cancelled;
    } on AuthConfigException catch (e) {
      lastError = e.message;
      return ConnectResult.notConfigured;
    } catch (e) {
      lastError = e.toString();
      return ConnectResult.failed;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  void useDemoInbox() {
    _mode = InboxMode.demo;
    _email = demoEmail;
    _settings
      ..inboxMode = 'demo'
      ..accountEmail = demoEmail
      ..onboarded = true;
    notifyListeners();
  }

  /// "Add subscriptions manually" without connecting Gmail.
  void continueManually() {
    _settings.onboarded = true;
  }

  Future<void> signOut() async {
    if (_mode == InboxMode.gmail) {
      try {
        await _auth.signOut();
      } catch (_) {}
    }
    _mode = InboxMode.none;
    _email = null;
    await _settings.clearAccount();
    notifyListeners();
  }
}
