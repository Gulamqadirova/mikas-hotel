import 'package:flutter/material.dart';

/// Brend: Mikas Hotel, qizil va qora. Ikkala rejimda bir xil bo'lgan ranglar.
abstract final class Brand {
  static const name = 'Mikas Hotel';
  static const deepRed = Color(0xFF4A0612);
  static const red = Color(0xFFD7193F);
  static const brightRed = Color(0xFFFF3B5C);
  static const gold = Color(0xFFF5B301);
  static const success = Color(0xFF1FA463);
  static const info = Color(0xFF3B82F6);

  static const accent = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFFB0102F), brightRed],
  );

  static const heroOverlay = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xF20A0507), Color(0xCC4A0612), Color(0x66D7193F)],
    stops: [0.0, 0.6, 1.0],
  );

  static const imageFade = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x000A0507), Color(0xE60A0507)],
  );
}

/// Rejimga qarab o'zgaradigan ranglar: `context.colors.surface`.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  final Color background;
  final Color surface;
  final Color surfaceHigh;
  final Color line;
  final Color text;
  final Color muted;
  final Color accentText;
  final Gradient page;
  final Gradient footer;

  const AppColors({
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.line,
    required this.text,
    required this.muted,
    required this.accentText,
    required this.page,
    required this.footer,
  });

  static const dark = AppColors(
    background: Color(0xFF0A0507),
    surface: Color(0xFF160A0E),
    surfaceHigh: Color(0xFF221016),
    line: Color(0xFF3A1A22),
    text: Colors.white,
    muted: Color(0xFFB9A6AB),
    accentText: Brand.brightRed,
    page: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF0A0507), Color(0xFF12070A), Color(0xFF0A0507)],
    ),
    footer: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF0A0507), Brand.deepRed],
    ),
  );

  static const light = AppColors(
    background: Color(0xFFF8F4F5),
    surface: Colors.white,
    surfaceHigh: Color(0xFFF3EBED),
    line: Color(0xFFE6D6DA),
    text: Color(0xFF1C0F13),
    muted: Color(0xFF6E5A61),
    accentText: Color(0xFFC0102F),
    page: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFFFFFFF), Color(0xFFF8F4F5), Color(0xFFFBEFF1)],
    ),
    footer: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFF1C0F13), Brand.deepRed],
    ),
  );

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) =>
      other is AppColors && t >= 0.5 ? other : this;
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).extension<AppColors>() ?? AppColors.dark;
}

ThemeData buildTheme(Brightness brightness) {
  final dark = brightness == Brightness.dark;
  final c = dark ? AppColors.dark : AppColors.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: Brand.red,
    brightness: brightness,
    primary: dark ? Brand.brightRed : Brand.red,
    onPrimary: Colors.white,
    secondary: Brand.gold,
    surface: c.surface,
    onSurface: c.text,
    error: dark ? const Color(0xFFFF6B6B) : const Color(0xFFC62828),
  );
  final base = ThemeData(useMaterial3: true, colorScheme: scheme, brightness: brightness);
  final text = base.textTheme.apply(bodyColor: c.text, displayColor: c.text);
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );
  return base.copyWith(
    extensions: [c],
    scaffoldBackgroundColor: c.background,
    textTheme: text.copyWith(
      displayMedium: text.displayMedium?.copyWith(fontWeight: FontWeight.w800, height: 1.1),
      headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
      headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    ),
    dividerColor: c.line,
    dividerTheme: DividerThemeData(color: c.line, space: 32),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: dark ? 0 : 1.5,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.line),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surfaceHigh,
      labelStyle: TextStyle(color: c.muted),
      hintStyle: TextStyle(color: c.muted.withValues(alpha: 0.7)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: border(c.line),
      enabledBorder: border(c.line),
      focusedBorder: border(scheme.primary, 2),
      errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error, 2),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        side: BorderSide(color: c.line),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(foregroundColor: c.accentText)),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: c.surfaceHigh,
      selectedColor: Brand.red,
      side: BorderSide(color: c.line),
      labelStyle: TextStyle(color: c.text),
      secondaryLabelStyle: const TextStyle(color: Colors.white),
      checkmarkColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ),
    dialogTheme: DialogThemeData(backgroundColor: c.surface),
    popupMenuTheme: PopupMenuThemeData(color: c.surface),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: c.surface, modalBackgroundColor: c.surface),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? c.surfaceHigh : const Color(0xFF2A1A1F),
      contentTextStyle: const TextStyle(color: Colors.white),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? Brand.red : null),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: scheme.primary,
      thumbColor: scheme.primary,
      inactiveTrackColor: c.line,
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: c.surface,
      rangePickerBackgroundColor: c.surface,
      headerBackgroundColor: Brand.deepRed,
      headerForegroundColor: Colors.white,
      rangeSelectionBackgroundColor: Brand.red.withValues(alpha: 0.25),
    ),
  );
}
