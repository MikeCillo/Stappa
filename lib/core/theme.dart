import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

/// Palette "Editorial Wine Bar", chiara e scura. Nei widget: `context.colors`.
class AppColors {
  final Color background, surface, surfaceHigh, border;
  final Color wine, wineContainer, onWine, beer, beerContainer, green;
  final Color text, textSecondary;

  const AppColors._({
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.border,
    required this.wine,
    required this.wineContainer,
    required this.onWine,
    required this.beer,
    required this.beerContainer,
    required this.green,
    required this.text,
    required this.textSecondary,
  });

  static const light = AppColors._(
    background: Color(0xFFFAF8F5),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFF4EFE9),
    border: Color(0xFFE6DED4),
    wine: Color(0xFF6B1D2A),
    wineContainer: Color(0xFFF4E6E8),
    onWine: Color(0xFFFFFFFF),
    beer: Color(0xFFC97A16),
    beerContainer: Color(0xFFFBEFDD),
    green: Color(0xFF2F6B4F),
    text: Color(0xFF1C1917),
    textSecondary: Color(0xFF6E655E),
  );

  static const dark = AppColors._(
    background: Color(0xFF141112),
    surface: Color(0xFF1E191B),
    surfaceHigh: Color(0xFF272023),
    border: Color(0xFF382E32),
    wine: Color(0xFFD46074),
    wineContainer: Color(0xFF3D1821),
    onWine: Color(0xFF22070D),
    beer: Color(0xFFE59B38),
    beerContainer: Color(0xFF382610),
    green: Color(0xFF6FBF97),
    text: Color(0xFFF5EFEA),
    textSecondary: Color(0xFFB7ACA5),
  );
}

extension AppColorsContext on BuildContext {
  AppColors get colors => Theme.of(this).brightness == Brightness.dark
      ? AppColors.dark
      : AppColors.light;
}

TextStyle serif(
        {double size = 18,
        FontWeight weight = FontWeight.w600,
        Color? color,
        double? height}) =>
    GoogleFonts.playfairDisplay(
        fontSize: size, fontWeight: weight, color: color, height: height);

TextStyle sans(
        {double size = 14,
        FontWeight weight = FontWeight.w400,
        Color? color,
        double? height}) =>
    GoogleFonts.plusJakartaSans(
        fontSize: size, fontWeight: weight, color: color, height: height);

ThemeData buildAppTheme([Brightness brightness = Brightness.light]) {
  final dark = brightness == Brightness.dark;
  final c = dark ? AppColors.dark : AppColors.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.light.wine,
    brightness: brightness,
  ).copyWith(
    primary: c.wine,
    onPrimary: c.onWine,
    primaryContainer: c.wineContainer,
    onPrimaryContainer: c.text,
    secondaryContainer: c.wineContainer,
    onSecondaryContainer: c.text,
    onSurfaceVariant: c.textSecondary,
    surfaceContainerLow: c.surface,
    surfaceContainer: c.surfaceHigh,
    surfaceContainerHigh: c.surfaceHigh,
    surfaceContainerHighest: c.surfaceHigh,
    secondary: c.beer,
    tertiary: c.green,
    surface: c.surface,
    onSurface: c.text,
    outline: c.border,
  );
  final base = ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.background,
  );
  final textTheme = GoogleFonts.plusJakartaSansTextTheme(base.textTheme)
      .apply(bodyColor: c.text, displayColor: c.text);
  return base.copyWith(
    textTheme: textTheme,
    appBarTheme: AppBarTheme(
      backgroundColor: c.background,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: c.text,
      systemOverlayStyle: (dark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark)
          .copyWith(statusBarColor: Colors.transparent),
      titleTextStyle: serif(size: 22, weight: FontWeight.w700, color: c.text),
    ),
    cardTheme: CardThemeData(
      color: c.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: c.border),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      shape: StadiumBorder(side: BorderSide(color: c.border)),
      backgroundColor: c.surface,
      selectedColor: c.wine.withValues(alpha: 0.12),
      labelStyle: sans(size: 13, weight: FontWeight.w500, color: c.text),
      side: BorderSide(color: c.border),
      showCheckmark: false,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.surface,
      indicatorColor: c.wine.withValues(alpha: 0.12),
      elevation: 0,
      labelTextStyle: WidgetStatePropertyAll(sans(size: 12, weight: FontWeight.w600, color: c.text)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.wine,
        foregroundColor: c.onWine,
        minimumSize: const Size.fromHeight(54),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: sans(size: 16, weight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.text,
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: c.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: sans(size: 14, weight: FontWeight.w600),
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: c.wine,
      foregroundColor: c.onWine,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      hintStyle: sans(color: c.textSecondary),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: c.wine, width: 1.4),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(backgroundColor: c.surface),
    dialogTheme: DialogThemeData(backgroundColor: c.surfaceHigh),
    dividerTheme: DividerThemeData(color: c.border, thickness: 1),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
  );
}
