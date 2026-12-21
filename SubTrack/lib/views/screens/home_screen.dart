import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/feedback.dart';
import '../../core/formatters.dart';
import '../../core/routes.dart';
import '../../core/theme.dart';
import '../../data/services/settings_store.dart';
import '../../models/subscription.dart';
import '../../viewmodels/auth_vm.dart';
import '../../viewmodels/scan_vm.dart';
import '../../viewmodels/subscription_list_vm.dart';
import '../widgets/common.dart';
import '../widgets/home_widgets.dart';
import '../widgets/subscription_tile.dart';
import 'category_detail_screen.dart';
import 'edit_subscription_screen.dart';
import 'permission_screen.dart';
import 'scan_screen.dart';
import 'search_screen.dart';
import 'settings_screen.dart';
import 'subscription_detail_screen.dart';

/// 04 · Home (list view) and 05 · Home (category view).
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static void openDetail(BuildContext context, Subscription s) {
    Sfx.pop();
    Navigator.of(context).push(AppRoutes.slide(SubscriptionDetailScreen(subscriptionId: s.id)));
  }

  Future<void> _refresh(BuildContext context) async {
    final auth = context.read<AuthViewModel>();
    final source = auth.emailSource;
    if (source == null) {
      showSnack(context, 'Connect Gmail in Settings to find subscriptions automatically.');
      return;
    }
    final r = await ScanViewModel.quickSync(
      source: source,
      list: context.read<SubscriptionListViewModel>(),
      settings: context.read<SettingsStore>(),
    );
    if (!context.mounted) return;
    if (r == null) {
      showSnack(context, 'Could not check your inbox. Try again later.');
    } else if (r.ended > 0) {
      showSnack(context, '${plural(r.ended, 'cancelled subscription')} removed');
    } else if (r.added > 0) {
      Sfx.success();
      showSnack(context, '${plural(r.added, 'new subscription')} found');
    } else {
      showSnack(context, r.receipts > 0 ? '${plural(r.receipts, 'new receipt')} added' : 'Everything is up to date');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final vm = context.watch<SubscriptionListViewModel>();
    final isList = vm.viewMode == HomeViewMode.list;
    final empty = vm.loaded && vm.active.isEmpty;

    return Scaffold(
      floatingActionButton: _Fab(onPressed: () => Navigator.of(context).push(AppRoutes.modal(const EditSubscriptionScreen()))),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: c.primary,
          backgroundColor: c.surface,
          onRefresh: () => _refresh(context),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 6, 8),
                  child: Row(
                    children: [
                      Expanded(child: Text('Subscriptions', style: AppText.headline(c.text))),
                      HeaderIconButton(
                        icon: Icons.search_rounded,
                        tooltip: 'Search',
                        onPressed: () =>
                            Navigator.of(context).push(AppRoutes.fade(const SearchScreen(), duration: const Duration(milliseconds: 220))),
                      ),
                      HeaderIconButton(
                        icon: Icons.settings_outlined,
                        tooltip: 'Settings',
                        onPressed: () => Navigator.of(context).push(AppRoutes.slide(const SettingsScreen())),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverList.list(
                  children: [
                    SummaryCard(
                      total: formatMoney(vm.monthlyTotal, vm.displayCurrency),
                      subtitle: '${vm.paidCount} paid · ${vm.freeCount} free · ${vm.renewingThisWeek} renew this week',
                      onBell: () => showUpcomingSheet(context),
                    ),
                    const SizedBox(height: 14),
                    ViewModeToggle(isList: isList, onChanged: (list) => vm.setViewMode(list ? HomeViewMode.list : HomeViewMode.categories)),
                    const SizedBox(height: 14),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOut,
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0, 0.02), end: Offset.zero).animate(anim),
                          child: child,
                        ),
                      ),
                      child: empty
                          ? const _EmptyState(key: ValueKey('empty'))
                          : isList
                          ? _ListView(key: const ValueKey('list'), vm: vm)
                          : _CategoryView(key: const ValueKey('cats'), vm: vm),
                    ),
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Fab extends StatelessWidget {
  const _Fab({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      button: true,
      label: 'Add subscription',
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [BoxShadow(color: c.primary.withValues(alpha: 0.35), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Material(
          color: c.primary,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            enableFeedback: false,
            onTap: () {
              Sfx.tap();
              onPressed();
            },
            child: SizedBox(width: 56, height: 56, child: Icon(Icons.add_rounded, color: c.onPrimary, size: 28)),
          ),
        ),
      ),
    );
  }
}

class _ListView extends StatelessWidget {
  const _ListView({super.key, required this.vm});
  final SubscriptionListViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final items = vm.visible;
    final filters = [
      (ListFilter.all, 'All ${vm.active.length}'),
      (ListFilter.paid, 'Paid'),
      (ListFilter.free, 'Free'),
      (ListFilter.renewingSoon, 'Renewing soon'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (final (f, label) in filters) ...[
                AppChip(label: label, selected: vm.filter == f, onTap: () => vm.setFilter(f)),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 6),
        InkWell(
          enableFeedback: false,
          borderRadius: BorderRadius.circular(8),
          onTap: () {
            Sfx.tap();
            vm.cycleSort();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.swap_vert_rounded, size: 18, color: c.text2),
                const SizedBox(width: 6),
                Text(vm.sortLabel, style: AppText.label(c.text2)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 4),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(switch (vm.filter) {
                ListFilter.free => 'No free subscriptions',
                ListFilter.paid => 'No paid subscriptions',
                ListFilter.renewingSoon => 'Nothing renews in the next 7 days',
                ListFilter.all => 'No subscriptions',
              }, style: AppText.body(c.text3)),
            ),
          ),
        for (final s in items)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SubscriptionTile(subscription: s, onTap: () => HomeScreen.openDetail(context, s)),
          ),
      ],
    );
  }
}

class _CategoryView extends StatelessWidget {
  const _CategoryView({super.key, required this.vm});
  final SubscriptionListViewModel vm;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final stats = vm.categoryStats;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: Text('Spend by category', style: AppText.small(c.text2, w: FontWeight.w600)),
            ),
            Text(plural(stats.length, 'category', 'categories'), style: AppText.label(c.text3)),
          ],
        ),
        const SizedBox(height: 12),
        SpendBar(stats: stats),
        const SizedBox(height: 20),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 16,
            mainAxisExtent: 112,
          ),
          itemCount: stats.length,
          itemBuilder: (context, i) => CategoryCard(
            stat: stats[i],
            currency: vm.displayCurrency,
            onTap: () {
              Sfx.pop();
              Navigator.of(context).push(AppRoutes.slide(CategoryDetailScreen(categoryId: stats[i].category.id)));
            },
          ),
        ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final auth = context.watch<AuthViewModel>();
    return Padding(
      padding: const EdgeInsets.only(top: 28),
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(color: c.primaryLight, shape: BoxShape.circle),
            child: Icon(Icons.receipt_long_outlined, size: 40, color: c.link),
          ),
          const SizedBox(height: 18),
          Text('No subscriptions yet', style: AppText.title(c.text)),
          const SizedBox(height: 8),
          Text(
            auth.isConnected
                ? 'We could not find any subscriptions in your inbox.\nAdd one manually or scan again.'
                : 'Connect Gmail to find them automatically,\nor add your first one manually.',
            textAlign: TextAlign.center,
            style: AppText.body(c.text2),
          ),
          const SizedBox(height: 24),
          PrimaryButton(
            label: auth.isConnected ? 'Scan inbox again' : 'Connect Gmail',
            onPressed: () =>
                Navigator.of(context)
                    .push(auth.isConnected ? AppRoutes.fade(const ScanScreen()) : AppRoutes.slide(const PermissionScreen())),
          ),
          const SizedBox(height: 10),
          LinkButton(label: 'Add manually', onPressed: () => Navigator.of(context).push(AppRoutes.modal(const EditSubscriptionScreen()))),
        ],
      ),
    );
  }
}

/// Bell in the summary card: everything that renews in the next 30 days.
void showUpcomingSheet(BuildContext context) {
  final vm = context.read<SubscriptionListViewModel>();
  final items = vm.upcoming(days: 30);
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final c = ctx.colors;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.75),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
                child: Text('Upcoming renewals', style: AppText.title(c.text)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: Text(
                  items.isEmpty
                      ? 'Nothing renews in the next 30 days.'
                      : '${formatMoney(items.fold(0.0, (t, s) => t + vm.toDisplay(s.price!, s.currency)), vm.displayCurrency)} due in the next 30 days',
                  style: AppText.body(c.text2),
                ),
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 8),
                  itemBuilder: (_, i) => RenewalRow(
                    subscription: items[i],
                    onTap: () {
                      Navigator.pop(ctx);
                      HomeScreen.openDetail(context, items[i]);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Date block + name + price, used in the timeline and upcoming sheet.
class RenewalRow extends StatelessWidget {
  const RenewalRow({super.key, required this.subscription, this.onTap, this.boxed = true});

  final Subscription subscription;
  final VoidCallback? onTap;
  final bool boxed;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = subscription;
    final d = s.nextRenewal!;
    final soon = s.renewsWithin(SubscriptionListViewModel.soonDays);
    const months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
    final row = Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: soon ? c.amberLight : c.primaryLight, borderRadius: BorderRadius.circular(12)),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                months[d.month - 1],
                style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: soon ? c.amber : c.primaryDark, height: 1.1),
              ),
              Text(
                '${d.day}',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: soon ? c.amber : c.primaryDark, height: 1.15),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Text(s.name, style: AppText.bodyLarge(c.text), maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        Text(
          s.isFree ? 'Free' : formatMoney(s.price!, s.currency),
          style: AppText.price(c.text2, size: 14).copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
    if (!boxed) {
      return InkWell(
        enableFeedback: false,
        onTap: onTap == null
            ? null
            : () {
                Sfx.tap();
                onTap!();
              },
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: row),
      );
    }
    return AppCard(onTap: onTap, padding: const EdgeInsets.all(12), child: row);
  }
}
