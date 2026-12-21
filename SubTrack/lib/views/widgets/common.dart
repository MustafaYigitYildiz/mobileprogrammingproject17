import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/feedback.dart';
import '../../core/theme.dart';

/// White rounded card with a 1px border (16 dp radius by default).
class AppCard extends StatelessWidget {
  const AppCard({super.key, required this.child, this.padding = EdgeInsets.zero, this.radius = 16, this.onTap, this.color});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radius),
      side: BorderSide(color: c.border),
    );
    return Material(
      color: color ?? c.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              enableFeedback: false,
              onTap: () {
                Sfx.tap();
                onTap!();
              },
              child: Padding(padding: padding, child: child),
            ),
    );
  }
}

/// Rounded-square logo with the service's first letter.
class ServiceAvatar extends StatelessWidget {
  const ServiceAvatar({super.key, required this.name, required this.color, this.size = 44});

  final String name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final letter = name.trim().isEmpty ? '?' : name.trim().characters.first.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(size * 0.28)),
      child: Text(
        letter,
        style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * 0.42, height: 1),
      ),
    );
  }
}

/// Full-width indigo pill button (54 dp).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({super.key, required this.label, required this.onPressed, this.loading = false, this.leading, this.height = 54});

  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final Widget? leading;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final enabled = onPressed != null && !loading;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Material(
        color: enabled ? c.primary : c.primary.withValues(alpha: 0.5),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          enableFeedback: false,
          onTap: enabled
              ? () {
                  Sfx.tap();
                  onPressed!();
                }
              : null,
          child: Center(
            child: loading
                ? SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: c.onPrimary))
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (leading != null) ...[leading!, const SizedBox(width: 12)],
                      Text(label, style: AppText.bodyLarge(c.onPrimary).copyWith(fontSize: 16)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Outlined pill button (48 dp), optionally with an icon.
class OutlineButtonX extends StatelessWidget {
  const OutlineButtonX({super.key, required this.label, required this.onPressed, this.icon, this.color, this.iconWidget});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Widget? iconWidget;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final fg = color ?? c.link;
    return SizedBox(
      height: 48,
      width: double.infinity,
      child: Material(
        color: c.surface,
        shape: StadiumBorder(side: BorderSide(color: c.border, width: 1.2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          enableFeedback: false,
          onTap: onPressed == null
              ? null
              : () {
                  Sfx.tap();
                  onPressed!();
                },
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (iconWidget != null) ...[iconWidget!, const SizedBox(width: 10)],
              if (icon != null) ...[Icon(icon, size: 21, color: fg), const SizedBox(width: 10)],
              Text(label, style: AppText.bodyLarge(fg)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Text-only link button used for secondary actions.
class LinkButton extends StatelessWidget {
  const LinkButton({super.key, required this.label, required this.onPressed, this.color, this.size = 15});

  final String label;
  final VoidCallback? onPressed;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return InkWell(
      enableFeedback: false,
      borderRadius: BorderRadius.circular(10),
      onTap: onPressed == null
          ? null
          : () {
              Sfx.tap();
              onPressed!();
            },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(label, style: AppText.bodyLarge(color ?? c.link).copyWith(fontSize: size)),
      ),
    );
  }
}

/// The 44×24 switch from the mockups.
class AppToggle extends StatelessWidget {
  const AppToggle({super.key, required this.value, required this.onChanged, this.semanticLabel});

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Semantics(
      toggled: value,
      label: semanticLabel,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null
            ? null
            : () {
                Sfx.toggle();
                onChanged!(!value);
              },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 2),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            width: 44,
            height: 24,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: value ? c.primary : c.track, borderRadius: BorderRadius.circular(12)),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  boxShadow: [BoxShadow(color: Color(0x33000000), blurRadius: 2, offset: Offset(0, 1))],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Filter / category chip (32 dp).
class AppChip extends StatelessWidget {
  const AppChip({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return Material(
      color: selected ? c.primaryLight : c.surface,
      shape: StadiumBorder(
        side: BorderSide(color: selected ? c.primary : c.border, width: selected ? 1.2 : 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        enableFeedback: false,
        onTap: () {
          Sfx.tap();
          onTap();
        },
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Center(
            widthFactor: 1,
            child: Text(label, style: AppText.small(selected ? c.primaryDark : c.text2, w: selected ? FontWeight.w600 : FontWeight.w500)),
          ),
        ),
      ),
    );
  }
}

/// Small coloured pill like "Free" or "Renews in 2 days".
class StatusPill extends StatelessWidget {
  const StatusPill({super.key, required this.label, required this.fg, required this.bg});

  final String label;
  final Color fg, bg;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(label, style: AppText.label(fg, w: FontWeight.w600)),
    );
  }
}

/// "INBOX SCAN" style section heading.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Row(
        children: [
          Expanded(child: Text(text.toUpperCase(), style: AppText.overline(context.colors.text2))),
          ?trailing,
        ],
      ),
    );
  }
}

/// 48 dp circular icon button used in headers.
class HeaderIconButton extends StatelessWidget {
  const HeaderIconButton({super.key, required this.icon, required this.onPressed, required this.tooltip, this.color});

  final IconData icon;
  final VoidCallback onPressed;
  final String tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: () {
        Sfx.tap();
        onPressed();
      },
      icon: Icon(icon, size: 24, color: color ?? context.colors.text),
    );
  }
}

/// Back arrow + optional title + actions (top bar of most screens).
class ScreenHeader extends StatelessWidget {
  const ScreenHeader({super.key, this.title, this.leadingIcon = Icons.arrow_back, this.onLeading, this.actions = const [], this.color});

  final String? title;
  final IconData leadingIcon;
  final VoidCallback? onLeading;
  final List<Widget> actions;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      height: 64,
      child: Row(
        children: [
          const SizedBox(width: 4),
          HeaderIconButton(
            icon: leadingIcon,
            tooltip: (leadingIcon == Icons.close || leadingIcon == Icons.close_rounded) ? 'Close' : 'Back',
            color: color,
            onPressed: onLeading ?? () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 4),
          if (title != null)
            Expanded(
              child: Text(title!, style: AppText.title(color ?? c.text), overflow: TextOverflow.ellipsis),
            ),
          if (title == null) const Spacer(),
          ...actions,
          const SizedBox(width: 6),
        ],
      ),
    );
  }
}

/// Two overlapping circles (Compare content overlap).
class OverlapIcon extends StatelessWidget {
  const OverlapIcon({super.key, required this.color, this.size = 22});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(size, size), painter: _OverlapPainter(color));
}

class _OverlapPainter extends CustomPainter {
  _OverlapPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * s;
    canvas.drawCircle(Offset(9 * s, 12 * s), 6.5 * s, p);
    canvas.drawCircle(Offset(15 * s, 12 * s), 6.5 * s, p);
  }

  @override
  bool shouldRepaint(_OverlapPainter old) => old.color != color;
}

/// Pulsing grey placeholder while data loads.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, required this.width, required this.height, this.radius = 6});

  final double width, height, radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.colors.track;
    return AnimatedBuilder(
      animation: _c,
      builder: (_, _) => Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: Color.lerp(base, base.withValues(alpha: 0.45), _c.value),
          borderRadius: BorderRadius.circular(widget.radius),
        ),
      ),
    );
  }
}

/// Circular progress ring for the scanning screen.
class ProgressRing extends StatelessWidget {
  const ProgressRing({super.key, required this.progress, required this.size, required this.child, this.indeterminate = false});

  final double progress;
  final double size;
  final Widget child;
  final bool indeterminate;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: progress),
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOut,
            builder: (_, v, _) => CustomPaint(size: Size.square(size), painter: _RingPainter(v, c.primaryLight, c.primary)),
          ),
          if (indeterminate)
            SizedBox(
              width: size,
              height: size,
              child: CircularProgressIndicator(strokeWidth: 16, color: c.primary, strokeCap: StrokeCap.round),
            ),
          child,
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.track, this.color);
  final double value;
  final Color track, color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 16.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(stroke / 2);
    canvas.drawArc(
      r,
      0,
      math.pi * 2,
      false,
      Paint()
        ..color = track
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );
    if (value > 0) {
      canvas.drawArc(
        r,
        -math.pi / 2,
        math.pi * 2 * value.clamp(0, 1),
        false,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = stroke,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color;
}

void showSnack(BuildContext context, String message, {String? actionLabel, VoidCallback? onAction}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(
    SnackBar(
      content: Text(message),
      duration: Duration(seconds: actionLabel == null ? 3 : 5),
      action: actionLabel == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
    ),
  );
}
