import 'package:flutter/material.dart';

import '../../core/feedback.dart';
import '../../core/theme.dart';

/// A bottom sheet with a title and a list of choices. Returns the chosen value.
Future<T?> showChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<(T, String)> options,
  T? selected,
  Widget Function(T value)? leading,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final c = ctx.colors;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(title, style: AppText.title(c.text)),
              ),
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final (value, label) in options)
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                        leading: leading?.call(value),
                        title: Text(label, style: AppText.body(c.text, w: FontWeight.w500)),
                        trailing: value == selected ? Icon(Icons.check_rounded, color: c.link) : null,
                        onTap: () {
                          Sfx.tap();
                          Navigator.pop(ctx, value);
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}

/// Confirmation dialog. Returns true if the user confirmed.
Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  bool destructive = false,
}) async {
  final c = context.colors;
  final r = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        TextButton(
          onPressed: () {
            Sfx.tap();
            Navigator.pop(ctx, false);
          },
          child: Text('Not now', style: TextStyle(color: c.text2)),
        ),
        TextButton(
          onPressed: () {
            Sfx.tap();
            Navigator.pop(ctx, true);
          },
          child: Text(
            confirmLabel,
            style: TextStyle(color: destructive ? c.red : c.link, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
  return r ?? false;
}

/// Asks for a short text (e.g. a new category name).
Future<String?> promptText(BuildContext context, {required String title, required String hint, String confirmLabel = 'Add'}) {
  final controller = TextEditingController();
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      final c = ctx.colors;
      void submit() {
        final v = controller.text.trim();
        if (v.isNotEmpty) Navigator.pop(ctx, v);
      }

      return AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          maxLength: 24,
          style: AppText.body(c.text),
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            filled: true,
            fillColor: c.bg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: c.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: c.primary, width: 1.5),
            ),
          ),
          onSubmitted: (_) => submit(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Cancel', style: TextStyle(color: c.text2)),
          ),
          TextButton(onPressed: submit, child: Text(confirmLabel)),
        ],
      );
    },
  );
}
