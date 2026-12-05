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

  static ThemeData buildDarkTheme() {
    final baseText = GoogleFonts.plusJakartaSansTextTheme(
      ThemeData.dark().textTheme,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      scaffoldBackgroundColor: AstralithColors.obsidianBg,
      colorScheme: const ColorScheme.dark(
        primary: AstralithColors.vibrantGreen,
        secondary: AstralithColors.solarYellow,
        surface: AstralithColors.charcoalBg,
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
