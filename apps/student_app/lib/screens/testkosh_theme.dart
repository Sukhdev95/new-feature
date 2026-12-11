import 'package:material_ui/material_ui.dart';

/// Student App ki brand palette. Admin Web ki theme alag CSS tokens se manage hoti hai.
class TestKoshPalette {
  TestKoshPalette._();

  // Brand: Rajasthani Maroon + Saffron
  static const Color primary = Color(0xFF8B1E3F);
  static const Color primaryHover = Color(0xFF741833);
  static const Color accent = Color(0xFFD97706);

  // Light mode surfaces
  static const Color background = Color(0xFFFBF7F3);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceSoft = Color(0xFFF5EEE7);
  static const Color border = Color(0xFFEADFD6);

  // Light mode text
  static const Color textPrimary = Color(0xFF2B1B1F);
  static const Color textSecondary = Color(0xFF7A6A6A);
  static const Color textMuted = Color(0xFFA39595);

  // Dark mode surfaces and text
  static const Color darkPrimary = Color(0xFFF08CA8);
  static const Color darkAccent = Color(0xFFFBBF24);
  static const Color darkBackground = Color(0xFF170F12);
  static const Color darkSurface = Color(0xFF22171B);
  static const Color darkSurfaceSoft = Color(0xFF2C2025);
  static const Color darkBorder = Color(0xFF3A2A30);
  static const Color darkTextPrimary = Color(0xFFF6ECEE);
  static const Color darkTextSecondary = Color(0xFFB7A3A8);

  // Status colors (light)
  static const Color success = Color(0xFF15803D);
  static const Color error = Color(0xFFDC2626);
  static const Color warning = Color(0xFFD97706);
  static const Color info = Color(0xFF0284C7);

  // Status colors (dark)
  static const Color darkSuccess = Color(0xFF4ADE80);
  static const Color darkError = Color(0xFFF87171);
  static const Color darkWarning = Color(0xFFFBBF24);
  static const Color darkInfo = Color(0xFF38BDF8);

  // Soft status / selection surfaces
  static const Color primarySoft = Color(0xFFF6E7EC);
  static const Color accentSoft = Color(0xFFFEF3C7);
  static const Color successSoft = Color(0xFFE8F5EC);
  static const Color errorSoft = Color(0xFFFEECEC);
  static const Color warningSoft = Color(0xFFFFF4DF);
  static const Color infoSoft = Color(0xFFE8F4FA);

  // Legacy aliases used by existing screens.
  static const Color navy = primary;
  static const Color orange = accent;
  static const Color goldSoft = accentSoft;
}

/// Theme-aware colors. Screens read these through `context.tk`, so every
/// color automatically switches between Light and Dark.
///
/// Light values mirror [TestKoshPalette]; Dark values are the dark palette
/// plus matching "soft" tints that did not exist before.
class TestKoshColors {
  const TestKoshColors({
    required this.primary,
    required this.accent,
    required this.background,
    required this.surface,
    required this.surfaceSoft,
    required this.border,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.success,
    required this.error,
    required this.warning,
    required this.info,
    required this.primarySoft,
    required this.accentSoft,
    required this.successSoft,
    required this.errorSoft,
    required this.warningSoft,
    required this.infoSoft,
    required this.onPrimary,
    required this.header,
    required this.onHeader,
  });

  final Color primary;
  final Color accent;
  final Color background;
  final Color surface;
  final Color surfaceSoft;
  final Color border;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color success;
  final Color error;
  final Color warning;
  final Color info;
  final Color primarySoft;
  final Color accentSoft;
  final Color successSoft;
  final Color errorSoft;
  final Color warningSoft;
  final Color infoSoft;

  /// Text / icon color to use on top of a [primary], [accent] or status fill.
  /// White in Light mode, deep maroon in Dark mode (where fills are bright).
  final Color onPrimary;

  /// AppBar fill and the text/icon color on it. Light: brand maroon + white.
  /// Dark: dark surface + pink, so the top bar does not glare at night.
  final Color header;
  final Color onHeader;

  // Legacy aliases used by existing screens.
  Color get navy => primary;
  Color get orange => accent;
  Color get goldSoft => accentSoft;

  static const TestKoshColors light = TestKoshColors(
    primary: TestKoshPalette.primary,
    accent: TestKoshPalette.accent,
    background: TestKoshPalette.background,
    surface: TestKoshPalette.surface,
    surfaceSoft: TestKoshPalette.surfaceSoft,
    border: TestKoshPalette.border,
    textPrimary: TestKoshPalette.textPrimary,
    textSecondary: TestKoshPalette.textSecondary,
    textMuted: TestKoshPalette.textMuted,
    success: TestKoshPalette.success,
    error: TestKoshPalette.error,
    warning: TestKoshPalette.warning,
    info: TestKoshPalette.info,
    primarySoft: TestKoshPalette.primarySoft,
    accentSoft: TestKoshPalette.accentSoft,
    successSoft: TestKoshPalette.successSoft,
    errorSoft: TestKoshPalette.errorSoft,
    warningSoft: TestKoshPalette.warningSoft,
    infoSoft: TestKoshPalette.infoSoft,
    onPrimary: Color(0xFFFFFFFF),
    header: TestKoshPalette.primary,
    onHeader: Color(0xFFFFFFFF),
  );

  static const TestKoshColors dark = TestKoshColors(
    primary: TestKoshPalette.darkPrimary,
    accent: TestKoshPalette.darkAccent,
    background: TestKoshPalette.darkBackground,
    surface: TestKoshPalette.darkSurface,
    surfaceSoft: TestKoshPalette.darkSurfaceSoft,
    border: TestKoshPalette.darkBorder,
    textPrimary: TestKoshPalette.darkTextPrimary,
    textSecondary: TestKoshPalette.darkTextSecondary,
    textMuted: Color(0xFF8C7A80),
    success: TestKoshPalette.darkSuccess,
    error: TestKoshPalette.darkError,
    warning: TestKoshPalette.darkWarning,
    info: TestKoshPalette.darkInfo,
    primarySoft: Color(0xFF3A2029),
    accentSoft: Color(0xFF3A2E12),
    successSoft: Color(0xFF14301F),
    errorSoft: Color(0xFF3A1A1A),
    warningSoft: Color(0xFF3A2C12),
    infoSoft: Color(0xFF12303F),
    onPrimary: Color(0xFF3A0A1B),
    header: TestKoshPalette.darkSurface,
    onHeader: TestKoshPalette.darkPrimary,
  );

  static TestKoshColors of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// `context.tk.primary`, `context.tk.surface`, ...
extension TestKoshContext on BuildContext {
  TestKoshColors get tk => TestKoshColors.of(Theme.of(this).brightness);
}

/// Builds the app ThemeData for one brightness from [TestKoshColors].
ThemeData buildTestKoshTheme(Brightness brightness) {
  final c = TestKoshColors.of(brightness);
  final isDark = brightness == Brightness.dark;
  final base = ThemeData(brightness: brightness, fontFamily: 'Poppins');

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: 'Poppins',
    scaffoldBackgroundColor: c.background,
    canvasColor: c.surface,
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.primary,
      brightness: brightness,
      primary: c.primary,
      onPrimary: c.onPrimary,
      secondary: c.accent,
      surface: c.surface,
      onSurface: c.textPrimary,
      error: c.error,
      outline: c.border,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: c.textPrimary,
      displayColor: c.textPrimary,
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.surface,
      foregroundColor: isDark ? c.textPrimary : c.primary,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: c.border),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      surfaceTintColor: Colors.transparent,
    ),
    dividerColor: c.border,
    iconTheme: IconThemeData(color: c.textSecondary),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: c.primary),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: c.primary,
        foregroundColor: c.onPrimary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.primary,
        side: BorderSide(color: c.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.accent,
      linearTrackColor: isDark ? c.surfaceSoft : c.accentSoft,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      labelStyle: TextStyle(color: c.textSecondary),
      hintStyle: TextStyle(color: c.textMuted),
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
  );
}