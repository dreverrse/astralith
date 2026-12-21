import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'astralith_colors.dart';

abstract final class AstralithTheme {
  static const double sheetRadius = 30.0;
  static const List<FontFeature> tabularFeatures = [FontFeature.tabularFigures()];

  static String? _cachedFontFamily;

  static String? get _fontFamily {
    _cachedFontFamily ??= GoogleFonts.plusJakartaSans().fontFamily;
    return _cachedFontFamily;
  }

  /// True OLED Dark Theme (#000000 canvas + #141416 crisp surfaces)
  static ThemeData buildDarkTheme() {
    final baseText = GoogleFonts.plusJakartaSansTextTheme(
      ThemeData.dark().textTheme,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AstralithColors.oledBlack,
      colorScheme: const ColorScheme.dark(
        primary: AstralithColors.vibrantGreen,
        secondary: AstralithColors.solarYellow,
        surface: AstralithColors.oledSurface,
        error: AstralithColors.errorRed,
      ),
      textTheme: baseText.apply(
        bodyColor: AstralithColors.pureWhite,
        displayColor: AstralithColors.pureWhite,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }

  /// Crisp iOS-inspired Light Mode Theme (#F4F5F7 canvas + #FFFFFF cards)
  static ThemeData buildLightTheme() {
    final baseText = GoogleFonts.plusJakartaSansTextTheme(
      ThemeData.light().textTheme,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: AstralithColors.lightCanvas,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF13B363),
        secondary: AstralithColors.solarYellowDeep,
        surface: AstralithColors.lightSurface,
        error: AstralithColors.errorRed,
      ),
      textTheme: baseText.apply(
        bodyColor: const Color(0xFF111114),
        displayColor: const Color(0xFF111114),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }

  static TextStyle numericStyle({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color color = AstralithColors.pureWhite,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: _fontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing ?? -0.5,
      height: height,
      fontFeatures: tabularFeatures,
    );
  }
}
