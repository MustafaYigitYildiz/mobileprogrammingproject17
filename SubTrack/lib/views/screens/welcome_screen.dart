import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/routes.dart';
import '../../core/theme.dart';
import '../../viewmodels/auth_vm.dart';
import '../widgets/common.dart';
import 'edit_subscription_screen.dart';
import 'home_screen.dart';
import 'permission_screen.dart';

/// 01 · Welcome / Sign in
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  Future<void> _addManually(BuildContext context) async {
    context.read<AuthViewModel>().continueManually();
    final saved = await Navigator.of(context).push<bool>(AppRoutes.modal(const EditSubscriptionScreen()));
    if (saved == true && context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(AppRoutes.fade(const HomeScreen()), (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: box.maxHeight),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(height: 24),
                    const _Illustration(),
                    const SizedBox(height: 28),
                    Text('SubTrack', style: AppText.display(c.text)),
                    const SizedBox(height: 10),
                    Text(
                      'Find every subscription hiding\nin your Gmail inbox, in one tap.',
                      textAlign: TextAlign.center,
                      style: AppText.bodyLarge(c.text2, w: FontWeight.w400),
                    ),
                    const SizedBox(height: 24),
                    for (final f in const [
                      'Detects subscriptions from receipts',
                      'Groups them: films, sports, education…',
                      'Reminds you before each renewal',
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            const SizedBox(width: 12),
                            Container(
                              width: 24,
                              height: 24,
                              decoration: BoxDecoration(color: c.tealLight, shape: BoxShape.circle),
                              child: Icon(Icons.check_rounded, size: 16, color: c.teal),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(f, style: AppText.body(c.text, w: FontWeight.w500)),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 24),
                    PrimaryButton(
                      label: 'Continue with Google',
                      leading: Container(
                        width: 32,
                        height: 32,
                        alignment: Alignment.center,
                        decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                        child: Text(
                          'G',
                          style: TextStyle(color: c.primary, fontWeight: FontWeight.w700, fontSize: 16),
                        ),
                      ),
                      onPressed: () => Navigator.of(context).push(AppRoutes.slide(const PermissionScreen())),
                    ),
                    const SizedBox(height: 12),
                    LinkButton(label: 'Add subscriptions manually', size: 14, onPressed: () => _addManually(context)),
                    const SizedBox(height: 6),
                    Text(
                      'Emails are processed on your device only.',
                      style: AppText.label(c.text3, w: FontWeight.w400).copyWith(fontSize: 11),
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Illustration extends StatelessWidget {
  const _Illustration();

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final dark = Theme.of(context).brightness == Brightness.dark;
    const rows = [('N', Color(0xFF9333EA), r'$15.49'), ('S', Color(0xFFDB2777), r'$10.99'), ('C', Color(0xFF2563EB), r'$59.00')];
    return SizedBox(
      width: 280,
      height: 250,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: 250,
            height: 250,
            decoration: BoxDecoration(color: c.primaryLight, shape: BoxShape.circle),
          ),
          Container(
            width: 184,
            height: 184,
            decoration: BoxDecoration(color: dark ? const Color(0xFF2B3266) : const Color(0xFFE0E7FF), shape: BoxShape.circle),
          ),
          for (var i = 0; i < rows.length; i++)
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: Duration(milliseconds: 500 + i * 160),
              curve: Curves.easeOutBack,
              builder: (_, v, child) => Positioned(
                top: 30 + i * 65.0 + (1 - v) * 24,
                left: 18 + (i % 2) * 22.0,
                child: Opacity(opacity: v.clamp(0, 1), child: child),
              ),
              child: Container(
                width: 184,
                height: 54,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [BoxShadow(color: c.shadow, blurRadius: 0, offset: const Offset(2, 4))],
                ),
                child: Row(
                  children: [
                    ServiceAvatar(name: rows[i].$1, color: rows[i].$2, size: 32),
                    const SizedBox(width: 10),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 64,
                          height: 8,
                          decoration: BoxDecoration(color: c.border, borderRadius: BorderRadius.circular(4)),
                        ),
                        const SizedBox(height: 7),
                        Container(
                          width: 40,
                          height: 7,
                          decoration: BoxDecoration(color: c.track.withValues(alpha: 0.7), borderRadius: BorderRadius.circular(4)),
                        ),
                      ],
                    ),
                    const Spacer(),
                    Text(rows[i].$3, style: AppText.price(c.text, size: 13)),
                  ],
                ),
              ),
            ),
          Positioned(
            top: 4,
            right: 10,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 44,
                height: 44,
                decoration: const BoxDecoration(color: Color(0xFF0F766E), shape: BoxShape.circle),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 24),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
