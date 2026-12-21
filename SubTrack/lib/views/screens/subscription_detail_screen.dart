import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/feedback.dart';
import '../../core/formatters.dart';
import '../../core/routes.dart';
import '../../core/theme.dart';
import '../../models/receipt.dart';
import '../../models/subscription.dart';
import '../../viewmodels/subscription_list_vm.dart';
import '../widgets/common.dart';
import '../widgets/sheets.dart';
import 'edit_subscription_screen.dart';

/// 07 · Subscription detail.
class SubscriptionDetailScreen extends StatelessWidget {
  const SubscriptionDetailScreen({super.key, required this.subscriptionId});

  final String subscriptionId;

  Future<void> _changeCategory(BuildContext context, Subscription s) async {
    final vm = context.read<SubscriptionListViewModel>();
    const newId = '__new__';
    final chosen = await showChoiceSheet<String>(
      context,
      title: 'Category',
      selected: s.categoryId,
      options: [for (final cat in vm.categories) (cat.id, cat.name), (newId, '+ New category')],
      leading: (id) => id == newId
          ? Icon(Icons.add_rounded, color: context.colors.link)
          : Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(color: vm.categoryOf(id).color, shape: BoxShape.circle),
            ),
    );
    if (chosen == null || !context.mounted) return;
    var id = chosen;
    if (chosen == newId) {
      final name = await promptText(context, title: 'New category', hint: 'e.g. News');
      if (name == null) return;
      id = (await vm.addCategory(name)).id;
    }
    await vm.changeCategory(s.id, id);
    Sfx.success();
  }

  Future<void> _pickReminderDays(BuildContext context, Subscription s) async {
    final days = await showChoiceSheet<int>(
      context,
      title: 'Remind me',
      selected: s.remindDaysBefore,
      options: [
        for (final d in const [1, 2, 3, 7]) (d, '${daysBeforeText(d)} renewal'),
      ],
    );
    if (days != null && context.mounted) {
      await context.read<SubscriptionListViewModel>().setReminder(s.id, enabled: true, daysBefore: days);
    }
  }

  Future<void> _pickRenewal(BuildContext context, Subscription s) async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: s.nextRenewal ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      helpText: 'Next renewal',
    );
    if (d != null && context.mounted) {
      await context.read<SubscriptionListViewModel>().save(s.copyWith(nextRenewal: d, userEdited: true));
      Sfx.success();
    }
  }

  Future<void> _openAccount(BuildContext context, Subscription s) async {
    final url = s.accountUrl ?? 'https://www.google.com/search?q=${Uri.encodeComponent('manage ${s.name} subscription')}';
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) showSnack(context, 'Could not open the browser.');
  }

  Future<void> _cancel(BuildContext context, Subscription s) async {
    final yes = await confirmDialog(
      context,
      title: 'Mark ${s.name} as cancelled?',
      message:
          'It will be removed from your list and you will not get renewal reminders for it. '
          'This does not cancel the subscription with ${s.name} itself; use "Open account page" for that.',
      confirmLabel: 'Mark as cancelled',
      destructive: true,
    );
    if (!yes || !context.mounted) return;
    final vm = context.read<SubscriptionListViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    Sfx.destructive();
    final previous = await vm.markCancelled(s.id);
    if (!context.mounted) return;
    Navigator.of(context).pop();
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text('${s.name} marked as cancelled'),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(label: 'Undo', onPressed: () => previous == null ? null : vm.restore(previous)),
      ),
    );
  }

  void _showHistory(BuildContext context, Subscription s) {
    final vm = context.read<SubscriptionListViewModel>();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        final c = ctx.colors;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
            child: FutureBuilder<List<Receipt>>(
              future: vm.receiptsFor(s.id),
              builder: (_, snap) {
                final list = snap.data ?? const <Receipt>[];
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                      child: Text('Billing history', style: AppText.title(c.text)),
                    ),
                    if (snap.connectionState != ConnectionState.done)
                      const Padding(
                        padding: EdgeInsets.all(32),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (list.isEmpty)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                        child: Text('No receipts yet. Receipts appear here after a Gmail scan.', style: AppText.body(c.text2)),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                          itemCount: list.length,
                          separatorBuilder: (_, _) => Divider(height: 1, color: c.border),
                          itemBuilder: (_, i) {
                            final r = list[i];
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Row(
                                children: [
                                  Icon(Icons.receipt_long_outlined, size: 20, color: c.text2),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(formatDate(r.date), style: AppText.body(c.text, w: FontWeight.w600)),
                                        Text(
                                          r.subject,
                                          style: AppText.label(c.text2, w: FontWeight.w400),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    r.amount == null ? 'Free' : formatMoney(r.amount!, r.currency ?? s.currency),
                                    style: AppText.price(c.text, size: 14),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final vm = context.watch<SubscriptionListViewModel>();
    final s = vm.byId(subscriptionId);
    if (s == null) {
      return const Scaffold(body: SafeArea(child: ScreenHeader()));
    }
    final cat = vm.categoryOf(s.categoryId);
    final days = s.daysUntilRenewal();
    final soon = days != null && days <= SubscriptionListViewModel.soonDays;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenHeader(
              actions: [
                HeaderIconButton(
                  icon: Icons.edit_outlined,
                  tooltip: 'Edit',
                  onPressed: () => Navigator.of(context).push(AppRoutes.modal(EditSubscriptionScreen(existing: s))),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                children: [
                  Center(
                    child: Hero(
                      tag: 'avatar_${s.id}',
                      child: ServiceAvatar(name: s.name, color: cat.color, size: 72),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(s.name, textAlign: TextAlign.center, style: AppText.headline(c.text)),
                  const SizedBox(height: 2),
                  Text(s.plan ?? '${s.cycle.label} plan', textAlign: TextAlign.center, style: AppText.body(c.text2)),
                  const SizedBox(height: 18),
                  // ---- price card ----
                  AppCard(
                    radius: 20,
                    padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(s.isFree ? 'Free' : formatMoney(s.price!, s.currency), style: AppText.display(c.text)),
                              const SizedBox(height: 4),
                              Text(
                                s.isFree ? 'No charges detected' : '${s.cycle.perWord} · ${formatMoney(s.yearlyCost, s.currency)} per year',
                                style: AppText.small(c.text2),
                              ),
                              if (s.priceNote != null && !s.isFree) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Icon(Icons.verified_outlined, size: 14, color: c.teal),
                                    const SizedBox(width: 4),
                                    Flexible(child: Text(s.priceNote!, style: AppText.label(c.teal))),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        StatusPill(
                          label: renewalPill(s),
                          fg: s.isFree ? c.teal : (soon ? c.amber : c.primaryDark),
                          bg: s.isFree ? c.tealLight : (soon ? c.amberLight : c.primaryLight),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // ---- info rows ----
                  AppCard(
                    child: Column(
                      children: [
                        _InfoRow(
                          icon: Icons.calendar_today_outlined,
                          label: 'Next renewal',
                          value: Text(
                            s.nextRenewal == null ? 'Not set' : formatDate(s.nextRenewal!),
                            style: AppText.body(c.text, w: FontWeight.w600),
                          ),
                          onTap: () => _pickRenewal(context, s),
                        ),
                        _divider(c),
                        _InfoRow(
                          icon: Icons.sell_outlined,
                          label: 'Category',
                          value: Row(
                            children: [
                              Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(color: cat.color, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 6),
                              Text(cat.name, style: AppText.body(c.text, w: FontWeight.w600)),
                            ],
                          ),
                          trailing: Text('Change', style: AppText.small(c.link, w: FontWeight.w600)),
                          onTap: () => _changeCategory(context, s),
                        ),
                        _divider(c),
                        _InfoRow(
                          icon: Icons.mail_outline_rounded,
                          label: s.senderEmail == null ? 'Source' : 'Detected from',
                          value: Text(
                            s.senderEmail ?? 'Added manually',
                            style: AppText.body(c.text, w: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        _divider(c),
                        _InfoRow(
                          icon: Icons.receipt_long_outlined,
                          label: 'Billing history',
                          value: Text(
                            s.receiptCount == 0
                                ? 'No receipts yet'
                                : '${plural(s.receiptCount, 'receipt')}${s.firstDetected == null ? '' : ' since ${_monthYear(s.firstDetected!)}'}',
                            style: AppText.body(c.text, w: FontWeight.w600),
                          ),
                          trailing: Icon(Icons.chevron_right_rounded, color: c.text3, size: 20),
                          onTap: () => _showHistory(context, s),
                        ),
                      ],
                    ),
                  ),
                  if (s.notes != null && s.notes!.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    AppCard(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.sticky_note_2_outlined, size: 22, color: c.text2),
                          const SizedBox(width: 14),
                          Expanded(child: Text(s.notes!, style: AppText.body(c.text))),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  // ---- reminder ----
                  AppCard(
                    padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
                    child: Row(
                      children: [
                        Icon(Icons.notifications_none_rounded, size: 22, color: c.text2),
                        const SizedBox(width: 14),
                        Expanded(
                          child: InkWell(
                            enableFeedback: false,
                            onTap: s.isFree ? null : () => _pickReminderDays(context, s),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Remind me', style: AppText.body(c.text, w: FontWeight.w600)),
                                  Text(
                                    s.isFree ? 'Free plans are never charged' : '${daysBeforeText(s.remindDaysBefore)} renewal',
                                    style: AppText.label(c.text2, w: FontWeight.w400),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        AppToggle(
                          value: s.remindEnabled && !s.isFree,
                          semanticLabel: 'Renewal reminder',
                          onChanged: s.isFree ? null : (v) => vm.setReminder(s.id, enabled: v),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: OutlineButtonX(
                      label: 'Open account page',
                      icon: Icons.open_in_new_rounded,
                      onPressed: () => _openAccount(context, s),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: LinkButton(label: 'Mark as cancelled', color: c.red, onPressed: () => _cancel(context, s)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _monthYear(DateTime d) {
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${m[d.month - 1]} ${d.year}';
  }

  Widget _divider(AppColors c) => Divider(height: 1, indent: 52, endIndent: 16, color: c.border);
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value, this.trailing, this.onTap});

  final IconData icon;
  final String label;
  final Widget value;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      enableFeedback: false,
      onTap: onTap == null
          ? null
          : () {
              Sfx.tap();
              onTap!();
            },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Row(
          children: [
            Icon(icon, size: 22, color: c.text2),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: AppText.label(c.text3)),
                  const SizedBox(height: 2),
                  value,
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}
