import 'package:flutter/material.dart';

/// Transitions that match the Figma prototype:
/// "Slide in ←" for detail screens, "Move in ↑" for Add / edit, "Dissolve".
class AppRoutes {
  static const _duration = Duration(milliseconds: 300);

  static Route<T> slide<T>(Widget page) => PageRouteBuilder<T>(
    transitionDuration: _duration,
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, anim, secondary, child) {
      final inCurve = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
      final outCurve = CurvedAnimation(parent: secondary, curve: Curves.easeOutCubic);
      // The new screen slides in from the right; the old one drifts left.
      return SlideTransition(
        position: Tween(begin: Offset.zero, end: const Offset(-0.25, 0)).animate(outCurve),
        child: SlideTransition(
          position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(inCurve),
          child: child,
        ),
      );
    },
  );

  static Route<T> modal<T>(Widget page) => PageRouteBuilder<T>(
    fullscreenDialog: true,
    transitionDuration: _duration,
    reverseTransitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, anim, _, child) => SlideTransition(
      position: Tween(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
      child: child,
    ),
  );

  static Route<T> fade<T>(Widget page, {Duration duration = const Duration(milliseconds: 400)}) => PageRouteBuilder<T>(
    transitionDuration: duration,
    pageBuilder: (_, _, _) => page,
    transitionsBuilder: (_, anim, _, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: child,
    ),
  );
}
