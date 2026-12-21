import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'astralith_colors.dart';

abstract final class AstralithTheme {
  static const double sheetRadius = 30.0;
  static const List<FontFeature> tabularFeatures = [FontFeature.tabularFigures()];

  /// Gen-Z Neo-Fintech Font Pairing (bundled locally for instant offline rendering):
  /// - [displayFontFamily] (`SpaceGrotesk`): bold geometric display font for
  ///   hero titles, editorial headers, card labels, and all monetary figures.
  /// - [bodyFontFamily] (`DMSans`): clean, crisp sans-serif for transaction lists,
  ///   categories, labels, buttons, and form inputs.
  static const String displayFontFamily = 'SpaceGrotesk';
  static const String bodyFontFamily = 'DMSans';

  static TextTheme _buildTextTheme(TextTheme base, Color inkColor) {
    final bodyApplied = base.apply(
      fontFamily: bodyFontFamily,
      bodyColor: inkColor,
      displayColor: inkColor,
    );

    return bodyApplied.copyWith(
      displayLarge: bodyApplied.displayLarge?.copyWith(
        fontFamily: displayFontFamily,
        fontWeight: FontWeight.w700,
        letterSpacing: -1.0,
      ),
      displayMedium: bodyApplied.displayMedium?.copyWith(
        fontFamily: displayFontFamily,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.8,
      ),
      displaySmall: bodyApplied.displaySmall?.copyWith(
        fontFamily: displayFontFamily,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      headlineLarge: bodyApplied.headlineLarge?.copyWith(
        fontFamily: displayFontFamily,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.7,
      ),
      headlineMedium: bodyApplied.headlineMedium?.copyWith(
        fontFamily: displayFontFamily,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.6,
      ),
      headlineSmall: bodyApplied.headlineSmall?.copyWith(
        fontFamily: displayFontFamily,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
      titleLarge: bodyApplied.titleLarge?.copyWith(
        fontFamily: displayFontFamily,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.4,
      ),
    );
  }

  /// True OLED Dark Theme (#000000 canvas + #141416 crisp surfaces)
  static ThemeData buildDarkTheme() {
    final textTheme = _buildTextTheme(
      ThemeData.dark().textTheme,
      AstralithColors.pureWhite,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      fontFamily: bodyFontFamily,
      scaffoldBackgroundColor: AstralithColors.oledBlack,
      colorScheme: const ColorScheme.dark(
        primary: AstralithColors.vibrantGreen,
        secondary: AstralithColors.solarYellow,
        surface: AstralithColors.oledSurface,
        error: AstralithColors.errorRed,
      ),
      textTheme: textTheme,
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
    final textTheme = _buildTextTheme(
      ThemeData.light().textTheme,
      const Color(0xFF111114),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      fontFamily: bodyFontFamily,
      scaffoldBackgroundColor: AstralithColors.lightCanvas,
      colorScheme: const ColorScheme.light(
        primary: Color(0xFF13B363),
        secondary: AstralithColors.solarYellowDeep,
        surface: AstralithColors.lightSurface,
        error: AstralithColors.errorRed,
      ),
      textTheme: textTheme,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        systemOverlayStyle: SystemUiOverlayStyle.dark,
      ),
      splashFactory: InkSparkle.splashFactory,
    );
  }

  /// Display typography helper (`SpaceGrotesk`) for editorial screen headers,
  /// greetings, and physical card titles.
  static TextStyle displayStyle({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color? color,
    double? letterSpacing,
    double? height,
    List<Shadow>? shadows,
  }) {
    return TextStyle(
      fontFamily: displayFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing ?? -0.6,
      height: height,
      shadows: shadows,
    );
  }

  /// Monetary & numeric typography helper (`SpaceGrotesk` with tabular figures)
  /// so digits align cleanly and carry a bold Gen-Z neo-bank presence.
  static TextStyle numericStyle({
    required double fontSize,
    FontWeight fontWeight = FontWeight.w700,
    Color color = AstralithColors.pureWhite,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: displayFontFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: letterSpacing ?? -0.6,
      height: height,
      fontFeatures: tabularFeatures,
    );
  }
}
