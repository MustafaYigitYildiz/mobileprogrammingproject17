import 'package:flutter/material.dart';

import '../../core/feedback.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../viewmodels/subscription_list_vm.dart';
import 'common.dart';

/// Indigo "Monthly spend" card at the top of Home.
class SummaryCard extends StatelessWidget {
  const SummaryCard({super.key, required this.total, required this.subtitle, required this.onBell});

  final String total;
  final String subtitle;
  final VoidCallback onBell;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Container(
      height: 112,
      decoration: BoxDecoration(color: c.hero, borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(right: -40, top: -64, child: _bubble(140, 0.07)),
          Positioned(right: -32, bottom: -38, child: _bubble(92, 0.06)),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 8, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Monthly spend', style: AppText.small(c.onHero.withValues(alpha: 0.85), w: FontWeight.w500)),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.6, end: 1),
                          duration: const Duration(milliseconds: 450),
                          curve: Curves.easeOutBack,
                          builder: (_, v, child) => Opacity(opacity: v.clamp(0, 1), child: child),
                          child: Text(total, style: AppText.display(c.onHero).copyWith(fontSize: 34)),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(subtitle, style: AppText.label(c.onHero.withValues(alpha: 0.85)), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Upcoming renewals',
                  onPressed: () {
                    Sfx.tap();
                    onBell();
                  },
                  icon: Icon(Icons.notifications_none_rounded, color: c.onHero, size: 22),
                ),
              ],
            ),
          ),
        ],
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

/// "List | Categories" switch with a sliding white pill.
class ViewModeToggle extends StatelessWidget {
  const ViewModeToggle({super.key, required this.isList, required this.onChanged});

  final bool isList;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    Widget half(bool list, String label, IconData icon) {
      final sel = list == isList;
      final color = sel ? c.link : c.text2;
      return Expanded(
        child: Semantics(
          selected: sel,
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              if (sel) return;
              Sfx.toggle();
              onChanged(list);
            },
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 20, color: color),
                const SizedBox(width: 6),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 200),
                  style: AppText.body(color, w: sel ? FontWeight.w600 : FontWeight.w500),
                  child: Text(label),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: c.track, borderRadius: BorderRadius.circular(22)),
      child: Stack(
        alignment: Alignment.center,
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeInOutCubic,
            alignment: isList ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              child: Container(
                height: 36,
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [BoxShadow(color: c.shadow, blurRadius: 6, offset: const Offset(0, 1))],
                ),
              ),
            ),
          ),
          // Fill the whole track so the labels are centred on the pill.
          Positioned.fill(
            child: Row(
              children: [half(true, 'List', Icons.format_list_bulleted_rounded), half(false, 'Categories', Icons.grid_view_rounded)],
            ),
          ),
        ],
      ),
    );
  }
}

/// Stacked bar showing each category's share of the monthly spend.
class SpendBar extends StatelessWidget {
  const SpendBar({super.key, required this.stats});

  final List<CategoryStat> stats;

  @override
  Widget build(BuildContext context) {
    final total = stats.fold(0.0, (t, s) => t + s.monthly);
    final items = total == 0 ? stats.map((s) => (s, 1.0)).toList() : stats.where((s) => s.monthly > 0).map((s) => (s, s.monthly)).toList();
    return SizedBox(
      height: 12,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              flex: (items[i].$2 * 100).round().clamp(1, 1 << 30),
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: Duration(milliseconds: 400 + i * 80),
                curve: Curves.easeOutCubic,
                builder: (_, v, _) => Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: v,
                    child: Container(
                      margin: EdgeInsets.only(right: i == items.length - 1 ? 0 : 2),
                      decoration: BoxDecoration(color: items[i].$1.category.color, borderRadius: BorderRadius.circular(4)),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// One tile in the category grid.
class CategoryCard extends StatelessWidget {
  const CategoryCard({super.key, required this.stat, required this.currency, required this.onTap});

  final CategoryStat stat;
  final String currency;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Hero(
                tag: 'cat_${stat.category.id}',
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: stat.category.color, borderRadius: BorderRadius.circular(12)),
                  child: Icon(stat.category.icon, color: Colors.white, size: 20),
                ),
              ),
              const Spacer(),
              Icon(Icons.chevron_right_rounded, color: c.text3, size: 20),
            ],
          ),
          const Spacer(),
          Text(stat.category.name, style: AppText.bodyLarge(c.text), maxLines: 1, overflow: TextOverflow.ellipsis),
          const SizedBox(height: 4),
          Text(
            '${plural(stat.count, 'sub')} · ${formatMoney(stat.monthly, currency)}/mo',
            style: AppText.label(c.text2, w: FontWeight.w400),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
