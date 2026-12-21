import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/feedback.dart';
import '../../core/formatters.dart';
import '../../core/theme.dart';
import '../../data/services/currency_service.dart';
import '../../data/services/known_services.dart';
import '../../data/services/receipt_parser.dart';
import '../../models/billing_cycle.dart';
import '../../models/category.dart';
import '../../models/subscription.dart';
import '../../viewmodels/subscription_list_vm.dart';
import '../widgets/common.dart';
import '../widgets/sheets.dart';

/// 08 · Add / edit subscription. Pops with `true` after saving.
class EditSubscriptionScreen extends StatefulWidget {
  const EditSubscriptionScreen({super.key, this.existing});

  final Subscription? existing;

  @override
  State<EditSubscriptionScreen> createState() => _EditSubscriptionScreenState();
}

class _EditSubscriptionScreenState extends State<EditSubscriptionScreen> {
  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _notes;
  late String _currency;
  late BillingCycle _cycle;
  String? _categoryId;
  DateTime? _renewal;
  late bool _free;
  late bool _remind;
  late int _remindDays;
  bool _dirty = false;
  bool _saving = false;
  String? _nameError, _priceError, _dateError;

  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final s = widget.existing;
    final list = context.read<SubscriptionListViewModel>();
    _name = TextEditingController(text: s?.name ?? '');
    _price = TextEditingController(text: s?.price == null || s!.isFree ? '' : s.price!.toStringAsFixed(2));
    _notes = TextEditingController(text: s?.notes ?? '');
    _currency = s?.currency ?? list.displayCurrency;
    _cycle = s?.cycle ?? BillingCycle.monthly;
    _categoryId = s?.categoryId;
    _renewal = s?.nextRenewal;
    _free = s?.isFree ?? false;
    _remind = s?.remindEnabled ?? true;
    _remindDays = s?.remindDaysBefore ?? 1;
    for (final c in [_name, _price, _notes]) {
      c.addListener(() {
        // setState so the back button knows to ask "Discard changes?"
        if (!_dirty && mounted) setState(() => _dirty = true);
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _set(VoidCallback fn) => setState(() {
    fn();
    _dirty = true;
  });

  /// Typing a known name ("netflix") pre-selects its category.
  void _onNameChanged(String v) {
    if (_categoryId != null || v.trim().length < 3) return;
    final known = knownServiceByName(v);
    if (known != null) setState(() => _categoryId = known.categoryId);
  }

  Future<void> _pickCycle() async {
    final v = await showChoiceSheet<BillingCycle>(
      context,
      title: 'Billing cycle',
      selected: _cycle,
      options: [for (final c in BillingCycle.values) (c, c.label)],
    );
    if (v != null) _set(() => _cycle = v);
  }

  Future<void> _pickCurrency() async {
    final v = await showChoiceSheet<String>(
      context,
      title: 'Currency',
      selected: _currency,
      options: [for (final c in CurrencyService.supported) (c, currencyNames[c]!)],
    );
    if (v != null) _set(() => _currency = v);
  }

  Future<void> _pickDate() async {
    Sfx.tap();
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _renewal ?? _cycle.addTo(DateTime(now.year, now.month, now.day)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      helpText: 'Next renewal date',
    );
    if (d != null) _set(() => _renewal = d);
  }

  Future<void> _pickDays() async {
    final d = await showChoiceSheet<int>(
      context,
      title: 'Remind me',
      selected: _remindDays,
      options: [
        for (final d in const [1, 2, 3, 7]) (d, '${daysBeforeText(d)} renewal'),
      ],
    );
    if (d != null) _set(() => _remindDays = d);
  }

  Future<void> _newCategory() async {
    final name = await promptText(context, title: 'New category', hint: 'e.g. News');
    if (name == null || !mounted) return;
    final c = await context.read<SubscriptionListViewModel>().addCategory(name);
    _set(() => _categoryId = c.id);
  }

  bool _validate() {
    final name = _name.text.trim();
    final price = RuleBasedReceiptParser.parseNumber(_price.text.trim());
    setState(() {
      _nameError = name.isEmpty ? 'Enter the service name' : null;
      _priceError = !_free && (price == null || price <= 0) ? 'Enter a price, or mark it as a free plan' : null;
      _dateError = !_free && _renewal == null ? 'Pick the next renewal date' : null;
    });
    return _nameError == null && _priceError == null && _dateError == null;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_validate()) {
      HapticFeedback.heavyImpact();
      return;
    }
    setState(() => _saving = true);
    final list = context.read<SubscriptionListViewModel>();
    final name = _name.text.trim();
    final price = _free ? null : RuleBasedReceiptParser.parseNumber(_price.text.trim());
    final notes = _notes.text.trim().isEmpty ? null : _notes.text.trim();
    final category = _categoryId ?? knownServiceByName(name)?.categoryId ?? Category.other;
    final known = knownServiceByName(name);

    final Subscription s;
    if (_isEdit) {
      s = widget.existing!.copyWith(
        name: name,
        price: price,
        currency: _currency,
        cycle: _cycle,
        categoryId: category,
        categoryLocked: true,
        nextRenewal: _renewal,
        remindEnabled: _remind,
        remindDaysBefore: _remindDays,
        notes: notes,
        userEdited: true,
        status: SubscriptionStatus.active,
      );
    } else {
      s = list
          .newManual(
            name: name,
            price: price,
            currency: _currency,
            cycle: _cycle,
            categoryId: category,
            nextRenewal: _renewal,
            remindEnabled: _remind,
            remindDaysBefore: _remindDays,
            notes: notes,
          )
          .copyWith(accountUrl: known?.accountUrl, tmdbProviderId: known?.tmdbProviderId);
    }
    await list.save(s);
    if (!mounted) return;
    Sfx.success();
    Navigator.of(context).pop(true);
  }

  Future<void> _close() async {
    if (_dirty) {
      final discard = await confirmDialog(
        context,
        title: 'Discard changes?',
        message: 'Your changes to this subscription will not be saved.',
        confirmLabel: 'Discard',
        destructive: true,
      );
      if (!discard || !mounted) return;
    }
    Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final cats = context.watch<SubscriptionListViewModel>().categories;
    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              ScreenHeader(
                title: _isEdit ? 'Edit subscription' : 'Add subscription',
                leadingIcon: Icons.close_rounded,
                onLeading: _close,
                actions: [LinkButton(label: 'Save', onPressed: _saving ? null : _save)],
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: [
                    _Field(
                      label: 'Service name',
                      error: _nameError,
                      child: _input(_name, hint: 'e.g. Spotify Premium', caps: TextCapitalization.words, onChanged: _onNameChanged),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _Field(
                            label: 'Price',
                            error: _priceError,
                            child: _input(
                              _price,
                              hint: _free ? 'Free' : '0.00',
                              enabled: !_free,
                              keyboard: const TextInputType.numberWithOptions(decimal: true),
                              formatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                              prefix: GestureDetector(
                                onTap: _free ? null : _pickCurrency,
                                child: Padding(
                                  padding: const EdgeInsets.only(left: 16, right: 6),
                                  child: Text(currencySymbols[_currency] ?? _currency, style: AppText.bodyLarge(_free ? c.text3 : c.link)),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: _Field(
                            label: 'Billing cycle',
                            child: _Tappable(text: _cycle.label, icon: Icons.keyboard_arrow_down_rounded, onTap: _pickCycle),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.only(left: 2, bottom: 8),
                      child: Text('Category', style: AppText.label(c.text2, w: FontWeight.w600)),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final cat in cats.where((x) => x.id != Category.other || _categoryId == Category.other))
                          AppChip(label: cat.name, selected: _categoryId == cat.id, onTap: () => _set(() => _categoryId = cat.id)),
                        AppChip(label: '+ New', selected: false, onTap: _newCategory),
                      ],
                    ),
                    const SizedBox(height: 18),
                    _Field(
                      label: 'Next renewal date',
                      error: _dateError,
                      child: _Tappable(
                        text: _renewal == null ? (_free ? 'Optional for free plans' : 'Pick a date') : formatDate(_renewal!),
                        placeholder: _renewal == null,
                        icon: Icons.calendar_today_outlined,
                        onTap: _pickDate,
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      padding: const EdgeInsets.fromLTRB(16, 4, 12, 4),
                      child: Column(
                        children: [
                          _ToggleRow(
                            title: 'This is a free plan',
                            subtitle: Text('Hide price, keep it in your list', style: AppText.label(c.text2, w: FontWeight.w400)),
                            value: _free,
                            onChanged: (v) => _set(() {
                              _free = v;
                              if (v) _priceError = null;
                            }),
                          ),
                          Divider(height: 1, color: c.border),
                          _ToggleRow(
                            title: 'Renewal reminder',
                            subtitle: GestureDetector(
                              onTap: _free ? null : _pickDays,
                              child: Text(daysBeforeText(_remindDays), style: AppText.label(_free ? c.text3 : c.link, w: FontWeight.w600)),
                            ),
                            value: _remind && !_free,
                            onChanged: _free ? null : (v) => _set(() => _remind = v),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    _Field(
                      label: 'Notes (optional)',
                      child: _input(_notes, hint: 'e.g. Family plan shared with 3 people', maxLines: 3, caps: TextCapitalization.sentences),
                    ),
                    const SizedBox(height: 28),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: PrimaryButton(label: 'Save subscription', loading: _saving, onPressed: _save),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _input(
    TextEditingController controller, {
    required String hint,
    bool enabled = true,
    int maxLines = 1,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    TextCapitalization caps = TextCapitalization.none,
    Widget? prefix,
    ValueChanged<String>? onChanged,
  }) {
    final c = context.colors;
    OutlineInputBorder border(Color color, [double w = 1.2]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: color, width: w),
    );
    return TextField(
      controller: controller,
      enabled: enabled,
      maxLines: maxLines,
      minLines: 1,
      keyboardType: keyboard,
      inputFormatters: formatters,
      textCapitalization: caps,
      onChanged: onChanged,
      style: AppText.bodyLarge(c.text, w: FontWeight.w500),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: AppText.bodyLarge(c.text3, w: FontWeight.w400),
        filled: true,
        fillColor: c.surface,
        isDense: true,
        prefixIcon: prefix,
        prefixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: border(c.border),
        enabledBorder: border(c.border),
        disabledBorder: border(c.border),
        focusedBorder: border(c.primary, 1.6),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child, this.error});

  final String label;
  final Widget child;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 8),
          child: Text(label, style: AppText.label(c.text2, w: FontWeight.w600)),
        ),
        child,
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          child: error == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(left: 4, top: 6),
                  child: Text(error!, style: AppText.label(c.red)),
                ),
        ),
      ],
    );
  }
}

class _Tappable extends StatelessWidget {
  const _Tappable({required this.text, required this.icon, required this.onTap, this.placeholder = false});

  final String text;
  final IconData icon;
  final VoidCallback onTap;
  final bool placeholder;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: c.border, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        enableFeedback: false,
        onTap: () {
          Sfx.tap();
          onTap();
        },
        child: Container(
          height: 52,
          padding: const EdgeInsets.only(left: 16, right: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  style: AppText.bodyLarge(placeholder ? c.text3 : c.text, w: placeholder ? FontWeight.w400 : FontWeight.w500),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(icon, color: c.text2, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({required this.title, required this.subtitle, required this.value, required this.onChanged});

  final String title;
  final Widget subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Row(
      children: [
        Expanded(
          // Tapping the text also flips the switch (the subtitle keeps its own tap).
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onChanged == null
                ? null
                : () {
                    Sfx.toggle();
                    onChanged!(!value);
                  },
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppText.body(c.text, w: FontWeight.w600)),
                  const SizedBox(height: 2),
                  subtitle,
                ],
              ),
            ),
          ),
        ),
        AppToggle(value: value, onChanged: onChanged, semanticLabel: title),
      ],
    );
  }
}
