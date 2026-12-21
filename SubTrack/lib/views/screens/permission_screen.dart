import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/feedback.dart';
import '../../core/routes.dart';
import '../../core/theme.dart';
import '../../viewmodels/auth_vm.dart';
import '../widgets/common.dart';
import 'edit_subscription_screen.dart';
import 'home_screen.dart';
import 'scan_screen.dart';

/// 02 · Gmail permission: explains the read-only scope before Google's dialog.
class PermissionScreen extends StatelessWidget {
  const PermissionScreen({super.key});

  Future<void> _allow(BuildContext context) async {
    final auth = context.read<AuthViewModel>();
    final result = await auth.connectGmail();
    if (!context.mounted) return;
    switch (result) {
      case ConnectResult.connected:
        Sfx.success();
        Navigator.of(context).pushReplacement(AppRoutes.fade(const ScanScreen()));
      case ConnectResult.cancelled:
        break;
      case ConnectResult.notConfigured:
        final demo = await _askDemo(context);
        if (demo == true && context.mounted) {
          auth.useDemoInbox();
          Sfx.success();
          Navigator.of(context).pushReplacement(AppRoutes.fade(const ScanScreen()));
        }
      case ConnectResult.failed:
        showSnack(context, 'Could not connect to Google. Check your connection and try again.');
    }
  }

  Future<bool?> _askDemo(BuildContext context) {
    final c = context.colors;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: Icon(Icons.info_outline_rounded, color: c.link),
        title: const Text("Google Sign-In isn't set up yet"),
        content: const Text(
          'This build has no Google OAuth client, so it cannot read a real Gmail inbox yet. '
          'Follow SETUP.md to connect your own Gmail.\n\n'
          'You can try SubTrack now with a sample inbox instead.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('Cancel', style: TextStyle(color: c.text2)),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Use demo inbox')),
        ],
      ),
    );
  }

  Future<void> _manual(BuildContext context) async {
    context.read<AuthViewModel>().continueManually();
    final saved = await Navigator.of(context).push<bool>(AppRoutes.modal(const EditSubscriptionScreen()));
    if (saved == true && context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(AppRoutes.fade(const HomeScreen()), (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final busy = context.select<AuthViewModel, bool>((a) => a.busy);
    final items = [
      (Icons.mail_outline_rounded, 'What we read', 'Receipts, invoices and renewal notices from paid services.', c.link, c.primaryLight),
      (Icons.cancel_outlined, 'What we never do', 'Read personal chats, send, delete or change any of your emails.', c.red, c.redLight),
      (
        Icons.smartphone_rounded,
        'Where your data stays',
        'On this phone. Revoke access any time in your Google Account.',
        c.teal,
        c.tealLight,
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: BoxDecoration(color: c.primaryLight, shape: BoxShape.circle),
                      child: Icon(Icons.verified_user_outlined, color: c.link, size: 36),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'SubTrack needs read-only\naccess to your Gmail',
                      textAlign: TextAlign.center,
                      style: AppText.headline(c.text).copyWith(fontSize: 23),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'We only look for billing and receipt emails\nto build your subscription list.',
                      textAlign: TextAlign.center,
                      style: AppText.body(c.text2),
                    ),
                    const SizedBox(height: 22),
                    for (final (icon, title, text, fg, bg) in items)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: AppCard(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
                                child: Icon(icon, color: fg, size: 22),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(title, style: AppText.bodyLarge(c.text)),
                                    const SizedBox(height: 3),
                                    Text(text, style: AppText.small(c.text2)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
              child: PrimaryButton(label: 'Allow Gmail access', loading: busy, onPressed: () => _allow(context)),
            ),
            const SizedBox(height: 10),
            LinkButton(label: 'Not now, add manually', onPressed: busy ? null : () => _manual(context)),
            Padding(
              padding: const EdgeInsets.only(top: 2, bottom: 14),
              child: Text(
                'Scope: gmail.readonly · You can revoke it later',
                style: AppText.label(c.text3, w: FontWeight.w400).copyWith(fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
