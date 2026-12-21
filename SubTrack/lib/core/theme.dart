import 'package:flutter/material.dart';

/// Colour tokens from the SubTrack style guide (Figma MU_11), plus dark mode.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color bg, surface, border, track;
  final Color text, text2, text3;
  final Color primary, primaryDark, primaryLight, onPrimary, link;
  final Color hero, onHero;
  final Color teal, tealLight, amber, amberLight, red, redLight;
  final Color shadow;

  const AppColors({
    required this.bg,
    required this.surface,
    required this.border,
    required this.track,
    required this.text,
    required this.text2,
    required this.text3,
    required this.primary,
    required this.primaryDark,
    required this.primaryLight,
    required this.onPrimary,
    required this.link,
    required this.hero,
    required this.onHero,
    required this.teal,
    required this.tealLight,
    required this.amber,
    required this.amberLight,
    required this.red,
    required this.redLight,
    required this.shadow,
  });

  static const light = AppColors(
    bg: Color(0xFFF8FAFC),
    surface: Color(0xFFFFFFFF),
    border: Color(0xFFE2E8F0),
    track: Color(0xFFE2E8F0),
    text: Color(0xFF0F172A),
    text2: Color(0xFF475569),
    text3: Color(0xFF64748B),
    primary: Color(0xFF4F46E5),
    primaryDark: Color(0xFF3730A3),
    primaryLight: Color(0xFFEEF2FF),
    onPrimary: Color(0xFFFFFFFF),
    link: Color(0xFF4F46E5),
    hero: Color(0xFF4F46E5),
    onHero: Color(0xFFFFFFFF),
    teal: Color(0xFF0F766E),
    tealLight: Color(0xFFCCFBF1),
    amber: Color(0xFFB45309),
    amberLight: Color(0xFFFEF3C7),
    red: Color(0xFFDC2626),
    redLight: Color(0xFFFEE2E2),
    shadow: Color(0x1A312E81),
  );

  static const dark = AppColors(
    bg: Color(0xFF0B1220),
    surface: Color(0xFF141C2B),
    border: Color(0xFF263247),
    track: Color(0xFF263247),
    text: Color(0xFFE2E8F0),
    text2: Color(0xFFA3B1C6),
    text3: Color(0xFF8394AB),
    primary: Color(0xFF5B54EA),
    primaryDark: Color(0xFFC7D2FE),
    primaryLight: Color(0xFF242A57),
    onPrimary: Color(0xFFFFFFFF),
    link: Color(0xFFA5B4FC),
    hero: Color(0xFF4F46E5),
    onHero: Color(0xFFFFFFFF),
    teal: Color(0xFF2DD4BF),
    tealLight: Color(0xFF0F2E2B),
    amber: Color(0xFFFBBF24),
    amberLight: Color(0xFF3A2A0A),
    red: Color(0xFFF87171),
    redLight: Color(0xFF3B1414),
    shadow: Color(0x40000000),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return t < 0.5 ? this : other;
  }
}

extension AppColorsX on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>()!;
}

/// Type scale (Inter): Display 32/700, Headline 24/700, Title 20/600,
/// Body large 15-16/600, Body 14/400, Label 12/500.
class AppText {
  static const _tabular = [FontFeature.tabularFigures()];

  static TextStyle display(Color c) =>
      TextStyle(fontSize: 32, fontWeight: FontWeight.w700, color: c, height: 1.15, letterSpacing: -0.5, fontFeatures: _tabular);
  static TextStyle headline(Color c) => TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: c, height: 1.25, letterSpacing: -0.3);
  static TextStyle title(Color c) => TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: c, height: 1.3);
  static TextStyle bodyLarge(Color c, {FontWeight w = FontWeight.w600}) => TextStyle(fontSize: 15, fontWeight: w, color: c, height: 1.35);
  static TextStyle body(Color c, {FontWeight w = FontWeight.w400}) => TextStyle(fontSize: 14, fontWeight: w, color: c, height: 1.4);
  static TextStyle small(Color c, {FontWeight w = FontWeight.w400}) => TextStyle(fontSize: 13, fontWeight: w, color: c, height: 1.4);
  static TextStyle label(Color c, {FontWeight w = FontWeight.w500}) => TextStyle(fontSize: 12, fontWeight: w, color: c, height: 1.35);
  static TextStyle overline(Color c) => TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c, letterSpacing: 0.8);
  static TextStyle price(Color c, {double size = 15}) =>
      TextStyle(fontSize: size, fontWeight: FontWeight.w700, color: c, fontFeatures: _tabular);
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.light ? AppColors.light : AppColors.dark;
  final scheme = ColorScheme.fromSeed(
    seedColor: const Color(0xFF4F46E5),
    brightness: brightness,
  ).copyWith(primary: c.primary, onPrimary: c.onPrimary, surface: c.surface, onSurface: c.text, error: c.red, outline: c.border);
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    fontFamily: 'Inter',
    scaffoldBackgroundColor: c.bg,
    extensions: [c],
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(24));
  return base.copyWith(
    splashFactory: InkSparkle.splashFactory,
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: shape,
      titleTextStyle: AppText.title(c.text),
      contentTextStyle: AppText.body(c.text2),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: c.border,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: brightness == Brightness.light ? const Color(0xFF0F172A) : const Color(0xFFE2E8F0),
      contentTextStyle: AppText.body(brightness == Brightness.light ? Colors.white : const Color(0xFF0F172A), w: FontWeight.w500),
      actionTextColor: brightness == Brightness.light ? const Color(0xFFA5B4FC) : const Color(0xFF4F46E5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.primary, selectionHandleColor: c.primary),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
      shape: shape,
      headerBackgroundColor: c.primary,
      headerForegroundColor: Colors.white,
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.link,
        enableFeedback: false,
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
      ),
    ),
    // SubTrack plays its own sounds (Settings → Sound effects), so the
    // Android system click is disabled for all built-in buttons.
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(enableFeedback: false)),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(enableFeedback: false)),
    elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(enableFeedback: false)),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(enableFeedback: false)),
    listTileTheme: const ListTileThemeData(enableFeedback: false),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.primary),
  );
}
