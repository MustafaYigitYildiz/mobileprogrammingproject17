import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/feedback.dart';
import '../../core/formatters.dart';
import '../../core/routes.dart';
import '../../core/theme.dart';
import '../../data/services/currency_service.dart';
import '../../data/services/settings_store.dart';
import '../../viewmodels/auth_vm.dart';
import '../../viewmodels/settings_vm.dart';
import '../../viewmodels/subscription_list_vm.dart';
import '../widgets/common.dart';
import '../widgets/sheets.dart';
import 'permission_screen.dart';
import 'scan_screen.dart';
import 'welcome_screen.dart';

/// 09 · Settings.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _connectOrScan(BuildContext context) {
    final auth = context.read<AuthViewModel>();
    Navigator.of(context).push(auth.isConnected ? AppRoutes.fade(const ScanScreen()) : AppRoutes.slide(const PermissionScreen()));
  }

  Future<void> _deleteData(BuildContext context) async {
    final yes = await confirmDialog(
      context,
      title: 'Delete local data?',
      message:
          'All subscriptions, receipts and reminders will be removed from this phone. '
          'Your emails are not affected.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    Sfx.destructive();
    final store = context.read<SettingsStore>();
    await context.read<SubscriptionListViewModel>().wipe();
    store.lastScan = null;
    if (context.mounted) showSnack(context, 'Local data deleted');
  }

  Future<void> _signOut(BuildContext context) async {
    final yes = await confirmDialog(
      context,
      title: 'Sign out?',
      message: 'SubTrack will lose access to your Gmail and remove your subscriptions from this phone.',
      confirmLabel: 'Sign out',
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    Sfx.destructive();
    final list = context.read<SubscriptionListViewModel>();
    await context.read<AuthViewModel>().signOut();
    await list.wipe();
    if (!context.mounted) return;
    Navigator.of(context).pushAndRemoveUntil(AppRoutes.fade(const WelcomeScreen()), (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final vm = context.watch<SettingsViewModel>();
    final auth = context.watch<AuthViewModel>();
    final themeName = switch (vm.themeMode) {
      ThemeMode.light => 'Light',
      ThemeMode.dark => 'Dark',
      ThemeMode.system => 'System',
    };

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const ScreenHeader(title: 'Settings'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  AppCard(
                    radius: 20,
                    onTap: auth.isConnected ? null : () => _connectOrScan(context),
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(color: auth.isConnected ? c.primary : c.track, shape: BoxShape.circle),
                          child: auth.isConnected
                              ? Text(
                                  (auth.email ?? 'S').characters.first.toUpperCase(),
                                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 18),
                                )
                              : Icon(Icons.person_outline_rounded, color: c.text2),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(switch (auth.mode) {
                                InboxMode.gmail => 'Signed in with Google',
                                InboxMode.demo => 'Demo inbox',
                                InboxMode.none => 'Gmail not connected',
                              }, style: AppText.label(c.text3)),
                              const SizedBox(height: 2),
                              Text(
                                auth.email ?? 'Connect Gmail',
                                style: AppText.bodyLarge(auth.isConnected ? c.text : c.link),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        if (!auth.isConnected) Icon(Icons.chevron_right_rounded, color: c.text3),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  const SectionLabel('Inbox scan'),
                  _Section(
                    rows: [
                      _Row(
                        icon: Icons.refresh_rounded,
                        title: 'Rescan inbox',
                        subtitle: !auth.isConnected
                            ? 'Connect Gmail first'
                            : vm.lastScan == null
                            ? 'Not scanned yet'
                            : 'Last scan: ${formatRelativeTime(vm.lastScan!)}',
                        trailing: _chevron(c),
                        onTap: () => _connectOrScan(context),
                      ),
                      _Row(
                        icon: Icons.notifications_active_outlined,
                        title: 'Read bank notifications',
                        subtitle: vm.notificationAccess
                            ? 'On · charges from banking apps are found'
                            : 'Off · finds charges your bank notifies you about',
                        trailing: AppToggle(
                          value: vm.notificationAccess,
                          semanticLabel: 'Read bank notifications',
                          onChanged: (_) => vm.openNotificationAccess(),
                        ),
                        // The whole row is tappable, not only the switch.
                        onTap: vm.openNotificationAccess,
                      ),
                      _Row(
                        icon: Icons.schedule_rounded,
                        title: 'Auto-scan every week',
                        trailing: AppToggle(value: vm.autoScanWeekly, onChanged: vm.setAutoScan, semanticLabel: 'Auto-scan every week'),
                        onTap: () => vm.setAutoScan(!vm.autoScanWeekly),
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const SectionLabel('Preferences'),
                  _Section(
                    rows: [
                      _Row(
                        icon: Icons.format_list_bulleted_rounded,
                        title: 'Default view',
                        trailing: _value(c, vm.defaultView == HomeViewMode.list ? 'List' : 'Categories'),
                        onTap: () async {
                          final v = await showChoiceSheet<HomeViewMode>(
                            context,
                            title: 'Default view',
                            selected: vm.defaultView,
                            options: const [(HomeViewMode.list, 'List'), (HomeViewMode.categories, 'Categories')],
                          );
                          if (v != null) vm.setDefaultView(v);
                        },
                      ),
                      _Row(
                        icon: Icons.language_rounded,
                        title: 'Currency',
                        trailing: _value(c, currencyNames[vm.currency] ?? vm.currency),
                        onTap: () async {
                          final v = await showChoiceSheet<String>(
                            context,
                            title: 'Show totals in',
                            selected: vm.currency,
                            options: [for (final code in CurrencyService.supported) (code, currencyNames[code]!)],
                          );
                          if (v != null) await vm.setCurrency(v);
                        },
                      ),
                      _Row(
                        icon: Icons.notifications_none_rounded,
                        title: 'Renewal reminders',
                        trailing: AppToggle(
                          value: vm.remindersEnabled,
                          semanticLabel: 'Renewal reminders',
                          onChanged: (v) => _setReminders(context, vm, v),
                        ),
                        onTap: () => _setReminders(context, vm, !vm.remindersEnabled),
                      ),
                      _Row(
                        icon: vm.soundsEnabled ? Icons.volume_up_outlined : Icons.volume_off_outlined,
                        title: 'Sound effects',
                        trailing: AppToggle(value: vm.soundsEnabled, onChanged: vm.setSounds, semanticLabel: 'Sound effects'),
                        onTap: () => vm.setSounds(!vm.soundsEnabled),
                      ),
                      _Row(
                        icon: Icons.dark_mode_outlined,
                        title: 'Dark theme',
                        trailing: _value(c, themeName),
                        onTap: () async {
                          final v = await showChoiceSheet<ThemeMode>(
                            context,
                            title: 'Dark theme',
                            selected: vm.themeMode,
                            options: const [(ThemeMode.system, 'System'), (ThemeMode.light, 'Light'), (ThemeMode.dark, 'Dark')],
                          );
                          if (v != null) vm.setThemeMode(v);
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 22),
                  const SectionLabel('Privacy'),
                  _Section(
                    rows: [
                      _Row(
                        icon: Icons.delete_outline_rounded,
                        title: 'Delete local data',
                        subtitle: 'Removes the list from this phone',
                        trailing: _chevron(c),
                        onTap: () => _deleteData(context),
                      ),
                      if (auth.isConnected)
                        _Row(icon: Icons.logout_rounded, title: 'Sign out', danger: true, onTap: () => _signOut(context)),
                    ],
                  ),
                  const SizedBox(height: 28),
                  Center(
                    child: Text(
                      'SubTrack v1.4 · Gmail access: read-only',
                      style: AppText.label(c.text3, w: FontWeight.w400).copyWith(fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _setReminders(BuildContext context, SettingsViewModel vm, bool v) async {
    final ok = await vm.setReminders(v);
    if (!ok && context.mounted) {
      showSnack(context, 'Notifications are blocked. Allow them in Android Settings → Apps → SubTrack.');
    }
  }

  Widget _chevron(AppColors c) => Icon(Icons.chevron_right_rounded, color: c.text3, size: 20);

  Widget _value(AppColors c, String text) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(text, style: AppText.small(c.text2, w: FontWeight.w500)),
      const SizedBox(width: 2),
      Icon(Icons.chevron_right_rounded, color: c.text3, size: 20),
    ],
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.rows});
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            rows[i],
            if (i < rows.length - 1) Divider(height: 1, indent: 52, endIndent: 16, color: c.border),
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, this.subtitle, this.trailing, this.onTap, this.danger = false});

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = danger ? c.red : c.text;
    return InkWell(
      enableFeedback: false,
      onTap: onTap == null
          ? null
          : () {
              Sfx.tap();
              onTap!();
            },
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
          child: Row(
            children: [
              Icon(icon, size: 22, color: danger ? c.red : c.text2),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppText.body(fg, w: FontWeight.w600)),
                    if (subtitle != null) Text(subtitle!, style: AppText.label(c.text2, w: FontWeight.w400)),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}
