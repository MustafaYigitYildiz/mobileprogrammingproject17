import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/feedback.dart';
import '../../core/formatters.dart';
import '../../core/routes.dart';
import '../../core/theme.dart';
import '../../data/services/settings_store.dart';
import '../../models/email_models.dart';
import '../../viewmodels/auth_vm.dart';
import '../../viewmodels/scan_vm.dart';
import '../../viewmodels/subscription_list_vm.dart';
import '../widgets/common.dart';
import 'edit_subscription_screen.dart';
import 'home_screen.dart';

/// 03 · Scanning inbox, with a live list of what was found.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  late final ScanViewModel _vm;
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    final source = context.read<AuthViewModel>().emailSource;
    _vm = ScanViewModel(source: source!, list: context.read<SubscriptionListViewModel>(), settings: context.read<SettingsStore>())
      ..addListener(_onChange);
    _vm.start();
  }

  void _onChange() {
    if (_vm.state == ScanState.done && !_leaving) {
      _leaving = true;
      Sfx.success();
      Future.delayed(const Duration(milliseconds: 1100), _goHome);
    }
  }

  void _goHome() {
    if (!mounted) return;
    final r = _vm.result;
    Navigator.of(context).pushAndRemoveUntil(AppRoutes.fade(const HomeScreen()), (_) => false);
    if (r != null && (r.added > 0 || r.updated > 0 || r.ended > 0)) {
      final parts = [
        if (r.added > 0) '${plural(r.added, 'subscription')} found',
        if (r.ended > 0) '${plural(r.ended, 'cancelled subscription')} removed',
      ];
      showSnack(context, parts.isEmpty ? 'Your subscriptions are up to date' : parts.join(' · '));
    }
  }

  Future<void> _cancel() async {
    _leaving = true;
    await _vm.cancel();
    _goHome();
  }

  @override
  void dispose() {
    _vm.removeListener(_onChange);
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return PopScope(
      canPop: !_vm.running,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: _vm,
            builder: (context, _) {
              final pct = (_vm.progress * 100).round();
              final failed = _vm.state == ScanState.failed;
              final done = _vm.state == ScanState.done || _vm.state == ScanState.cancelled;
              final title = switch (_vm.state) {
                ScanState.done => 'Scan complete',
                ScanState.cancelled => 'Scan stopped',
                ScanState.failed => 'Scan interrupted',
                _ => 'Scanning your inbox',
              };
              final subtitle = switch (_vm.state) {
                ScanState.searching =>
                  _vm.searchesTotal > 1
                      ? 'Searching Gmail · ${_vm.searchesDone}/${_vm.searchesTotal} searches'
                      : 'Looking for receipts and invoices…',
                ScanState.saving => 'Saving your subscriptions…',
                ScanState.done => 'Taking you to your subscriptions',
                ScanState.failed => _vm.error ?? '',
                _ => 'This usually takes less than a minute',
              };
              return Column(
                children: [
                  const SizedBox(height: 36),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: Text(title, key: ValueKey(title), style: AppText.headline(c.text)),
                  ),
                  const SizedBox(height: 6),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(subtitle, textAlign: TextAlign.center, style: AppText.body(failed ? c.red : c.text2)),
                  ),
                  const SizedBox(height: 28),
                  ProgressRing(
                    size: 192,
                    progress: done ? 1 : _vm.progress,
                    indeterminate: _vm.state == ScanState.searching,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        done
                            ? Icon(Icons.check_rounded, size: 52, color: c.teal)
                            : Text(_vm.state == ScanState.searching ? '…' : '$pct%', style: AppText.display(c.text).copyWith(fontSize: 40)),
                        const SizedBox(height: 4),
                        Text('${formatCount(_vm.checked)} emails checked', style: AppText.small(c.text2)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  Padding(padding: const EdgeInsets.symmetric(horizontal: 20), child: SectionLabel('Found so far · ${_vm.found.length}')),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: [
                        for (final f in _vm.found.take(5)) _FoundRow(key: ValueKey(f.serviceKey), candidate: f),
                        if (_vm.running) const _SkeletonRow(),
                        if (!_vm.running && _vm.found.isEmpty && !failed)
                          Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(
                              'No subscriptions found yet. You can add them manually.',
                              textAlign: TextAlign.center,
                              style: AppText.body(c.text3),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                    child: failed
                        ? Column(
                            children: [
                              PrimaryButton(label: 'Try again', onPressed: () => _vm.start()),
                              const SizedBox(height: 8),
                              LinkButton(
                                label: 'Add manually instead',
                                onPressed: () => Navigator.of(context).pushReplacement(AppRoutes.modal(const EditSubscriptionScreen())),
                              ),
                            ],
                          )
                        : OutlineButtonX(
                            label: done ? 'Continue' : 'Cancel scan',
                            color: done ? c.link : c.text2,
                            onPressed: done ? _goHome : _cancel,
                          ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _FoundRow extends StatelessWidget {
  const _FoundRow({super.key, required this.candidate});

  final SubscriptionCandidate candidate;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cat = context.read<SubscriptionListViewModel>().categoryOf(candidate.categoryId);
    final price = candidate.price == null
        ? 'Free'
        : '${formatMoney(candidate.price!, candidate.currency)}/${candidate.cycle.name == 'yearly'
              ? 'yr'
              : candidate.cycle.name == 'weekly'
              ? 'wk'
              : 'mo'}';
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOut,
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 12), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(
          radius: 14,
          child: SizedBox(
            height: 52,
            child: Row(
              children: [
                const SizedBox(width: 12),
                ServiceAvatar(name: candidate.name, color: cat.color, size: 32),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        candidate.name,
                        style: AppText.body(c.text, w: FontWeight.w600),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text('${cat.name} · $price', style: AppText.label(c.text2, w: FontWeight.w400)),
                    ],
                  ),
                ),
                Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(color: c.tealLight, shape: BoxShape.circle),
                  child: Icon(Icons.check_rounded, size: 16, color: c.teal),
                ),
                const SizedBox(width: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      radius: 14,
      child: SizedBox(
        height: 52,
        child: Row(
          children: [
            SizedBox(width: 12),
            Skeleton(width: 32, height: 32, radius: 9),
            SizedBox(width: 12),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [Skeleton(width: 120, height: 9), SizedBox(height: 8), Skeleton(width: 80, height: 8)],
            ),
          ],
        ),
      ),
    );
  }
}
