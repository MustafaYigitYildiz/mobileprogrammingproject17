import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/feedback.dart';
import '../../core/formatters.dart';
import '../../core/routes.dart';
import '../../core/theme.dart';
import '../../viewmodels/subscription_list_vm.dart';
import '../widgets/common.dart';
import '../widgets/subscription_tile.dart';
import 'home_screen.dart';
import 'overlap_screen.dart';

/// 06 · Category detail (e.g. Films).
class CategoryDetailScreen extends StatelessWidget {
  const CategoryDetailScreen({super.key, required this.categoryId});

  final String categoryId;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final vm = context.watch<SubscriptionListViewModel>();
    final cat = vm.categoryOf(categoryId);
    final subs = vm.inCategory(categoryId);
    final monthly = subs.fold(0.0, (t, s) => t + vm.monthlyInDisplay(s));
    final timeline = subs.where((s) => s.nextRenewal != null && !s.isFree).take(3).toList();
    final streaming = subs.where((s) => s.tmdbProviderId != null).length;
    final top = MediaQuery.of(context).padding.top;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        body: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Container(
                height: 172 + top,
                color: cat.color,
                child: Stack(
                  children: [
                    Positioned(right: -50, top: -50, child: _bubble(180, 0.08)),
                    Positioned(right: 10, bottom: -30, child: _bubble(100, 0.06)),
                    Padding(
                      padding: EdgeInsets.only(top: top),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const ScreenHeader(color: Colors.white),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Hero(
                                  tag: 'cat_${cat.id}',
                                  child: Icon(cat.icon, color: Colors.white, size: 28),
                                ),
                                const SizedBox(height: 8),
                                Text(cat.name, style: AppText.display(Colors.white).copyWith(fontSize: 28)),
                                const SizedBox(height: 2),
                                Text(
                                  '${plural(subs.length, 'subscription')} · ${formatMoney(monthly, vm.displayCurrency)} / month',
                                  style: AppText.body(Colors.white.withValues(alpha: 0.9), w: FontWeight.w500),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(16, 16, 16, 24 + MediaQuery.of(context).padding.bottom),
              sliver: SliverList.list(
                children: [
                  if (subs.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Center(child: Text('No subscriptions in this category', style: AppText.body(c.text3))),
                    ),
                  for (final s in subs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: SubscriptionTile(subscription: s, onTap: () => HomeScreen.openDetail(context, s)),
                    ),
                  if (timeline.isNotEmpty) ...[
                    const SizedBox(height: 18),
                    const SectionLabel('Upcoming renewals'),
                    AppCard(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                      child: Column(
                        children: [
                          for (var i = 0; i < timeline.length; i++) ...[
                            RenewalRow(subscription: timeline[i], boxed: false, onTap: () => HomeScreen.openDetail(context, timeline[i])),
                            if (i < timeline.length - 1) Divider(height: 1, indent: 60, color: c.border),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (streaming >= 2) ...[
                    const SizedBox(height: 24),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: OutlineButtonX(
                        label: 'Compare content overlap',
                        iconWidget: OverlapIcon(color: c.link),
                        onPressed: () {
                          Sfx.pop();
                          Navigator.of(context).push(AppRoutes.slide(OverlapScreen(categoryId: categoryId)));
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bubble(double size, double alpha) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: alpha),
      shape: BoxShape.circle,
    ),
  );
}
