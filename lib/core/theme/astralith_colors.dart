import 'package:flutter/material.dart';

/// Astralith Design System Color Palette (PRD Section 3.1)
abstract final class AstralithColors {
  // Hybrid Dark-Light Base
  static const Color obsidianBg = Color(0xFF121212);
  static const Color charcoalBg = Color(0xFF181818);
  static const Color darkSurface = Color(0xFF1F1F22);
  static const Color darkSurfaceElevated = Color(0xFF28282C);
  static const Color glassFill = Color(0x14FFFFFF);
  static const Color glassBorder = Color(0x1AFFFFFF);

  // Pure White Sheet Surface
  static const Color pureWhite = Color(0xFFFFFFFF);
  static const Color softGrayPill = Color(0xFFF2F2F7);
  static const Color softGrayPressed = Color(0xFFE5E5EA);
  static const Color sheetDivider = Color(0xFFECECF0);

  // Wallet Card Signature Themes + Ambient Glows
  static const Color solarYellow = Color(0xFFFFE033);
  static const Color solarYellowDeep = Color(0xFFE5BE00);

  static const Color mintEmerald = Color(0xFF2CE5A7);
  static const Color mintEmeraldDeep = Color(0xFF0FB981);

  static const Color skyCyan = Color(0xFF2AA8FF);
  static const Color skyCyanDeep = Color(0xFF007CE0);

  static const Color astralViolet = Color(0xFF9B6BFF);
  static const Color astralVioletDeep = Color(0xFF7038F8);

  static const Color novaCoral = Color(0xFFFF6B6B);
  static const Color novaCoralDeep = Color(0xFFE63946);

  // Semantic Colors
  static const Color vibrantGreen = Color(0xFF16DB29);
  static const Color expenseInk = Color(0xFF111111);
  static const Color secondaryGray = Color(0xFF8E8E93);
  static const Color mutedDarkText = Color(0xFF9A9AA0);
  static const Color warningAmber = Color(0xFFFFB020);
  static const Color errorRed = Color(0xFFFF3B30);
  static const Color frozenOverlay = Color(0xCC9AD0EC);
}

enum CardColorTheme {
  yellow,
  green,
  blue,
  purple,
  coral;

  Color get primary => switch (this) {
        CardColorTheme.yellow => AstralithColors.solarYellow,
        CardColorTheme.green => AstralithColors.mintEmerald,
        CardColorTheme.blue => AstralithColors.skyCyan,
        CardColorTheme.purple => AstralithColors.astralViolet,
        CardColorTheme.coral => AstralithColors.novaCoral,
      };

  Color get secondary => switch (this) {
        CardColorTheme.yellow => AstralithColors.solarYellowDeep,
        CardColorTheme.green => AstralithColors.mintEmeraldDeep,
        CardColorTheme.blue => AstralithColors.skyCyanDeep,
        CardColorTheme.purple => AstralithColors.astralVioletDeep,
        CardColorTheme.coral => AstralithColors.novaCoralDeep,
      };

  Color get onCard => switch (this) {
        CardColorTheme.yellow => const Color(0xFF151515),
        CardColorTheme.green => const Color(0xFF0A241A),
        CardColorTheme.blue => const Color(0xFF061B2E),
        CardColorTheme.purple => const Color(0xFFFFFFFF),
        CardColorTheme.coral => const Color(0xFFFFFFFF),
      };

  Color get glow => primary.withOpacity(0.45);

  String get dbValue => name.toUpperCase();

  static CardColorTheme fromDb(String? value) {
    final normalized = (value ?? '').toLowerCase();
    return CardColorTheme.values.firstWhere(
      (e) => e.name == normalized,
      orElse: () => CardColorTheme.yellow,
    );
  }
}
