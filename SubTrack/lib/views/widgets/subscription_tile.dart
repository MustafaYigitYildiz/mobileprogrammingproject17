import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../models/subscription.dart';
import '../../viewmodels/subscription_list_vm.dart';
import 'common.dart';

/// The 72 dp subscription card used on Home, Category and Search screens.
class SubscriptionTile extends StatelessWidget {
  const SubscriptionTile({super.key, required this.subscription, required this.onTap});

  final Subscription subscription;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final s = subscription;
    final cat = context.read<SubscriptionListViewModel>().categoryOf(s.categoryId);
    final soon = !s.isFree && s.renewsWithin(SubscriptionListViewModel.soonDays);
    return Semantics(
      button: true,
      label: '${s.name}, ${cat.name}, ${renewalText(s)}, ${s.isFree ? 'free' : formatMoney(s.price!, s.currency)}',
      child: AppCard(
        onTap: onTap,
        child: SizedBox(
          height: 72,
          child: Row(
            children: [
              const SizedBox(width: 12),
              Hero(
                tag: 'avatar_${s.id}',
                child: ServiceAvatar(name: s.name, color: cat.color, size: 44),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.name, style: AppText.bodyLarge(c.text), maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(color: cat.color, shape: BoxShape.circle),
                        ),
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: cat.name, style: AppText.label(c.text2)),
                                TextSpan(
                                  text: ' · ${renewalText(s)}',
                                  style: AppText.label(soon ? c.amber : c.text3, w: soon ? FontWeight.w600 : FontWeight.w400),
                                ),
                              ],
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (s.isFree)
                StatusPill(label: 'Free', fg: c.teal, bg: c.tealLight)
              else
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(formatMoney(s.price!, s.currency), style: AppText.price(c.text)),
                    const SizedBox(height: 4),
                    Text(s.cycle.perLabel, style: AppText.label(c.text3, w: FontWeight.w400)),
                  ],
                ),
              const SizedBox(width: 12),
            ],
          ),
        ),
      ),
    );
  }
}
