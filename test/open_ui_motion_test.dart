import 'package:astralith/core/widgets/astralith_money_text.dart';
import 'package:astralith/core/widgets/open_ui_motion.dart';
import 'package:astralith/core/widgets/telegram_theme_switcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Open UI Motion Toolkit (v2.33.0)', () {
    testWidgets('OpenUiShake animates smoothly when trigger increments', (tester) async {
      int trigger = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (ctx, setState) => Scaffold(
              body: Column(
                children: [
                  OpenUiShake(
                    trigger: trigger,
                    child: const Text('PIN DOTS'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => trigger++),
                    child: const Text('SHAKE'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      expect(find.text('PIN DOTS'), findsOneWidget);
      await tester.tap(find.text('SHAKE'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pumpAndSettle();
      expect(find.text('PIN DOTS'), findsOneWidget);
    });

    testWidgets('OpenUiRollingText & AstralithMoneyText update digits cleanly', (tester) async {
      double balance = 150000;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (ctx, setState) => Scaffold(
              body: Column(
                children: [
                  AstralithMoneyText(
                    amount: balance,
                    currency: 'IDR',
                    languageCode: 'id',
                  ),
                  TextButton(
                    onPressed: () => setState(() => balance = 275000),
                    child: const Text('UP'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('UP'));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.byType(OpenUiRollingText), findsOneWidget);
    });

    testWidgets('OpenUiFlipCard3D flips between front and back on tap', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OpenUiFlipCard3D(
              front: Text('QR FRONT'),
              back: Text('NMID BACK'),
            ),
          ),
        ),
      );

      expect(find.text('QR FRONT'), findsOneWidget);
      await tester.tap(find.text('QR FRONT'));
      await tester.pumpAndSettle();
      expect(find.text('NMID BACK'), findsOneWidget);
    });

    testWidgets('OpenUiAnimatedCheckmark & OpenUiCelebrationBurst render cleanly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: OpenUiCelebrationBurst(
              trigger: 1,
              child: OpenUiAnimatedCheckmark(size: 28),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(find.byType(OpenUiAnimatedCheckmark), findsOneWidget);
    });

    testWidgets('TelegramThemeToggleButton toggles theme inside TelegramThemeSwitcherScope', (tester) async {
      ThemeMode mode = ThemeMode.dark;
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (ctx, setState) => MaterialApp(
            themeMode: mode,
            theme: ThemeData.light(),
            darkTheme: ThemeData.dark(),
            builder: (_, child) => TelegramThemeSwitcherScope(
              child: child ?? const SizedBox.shrink(),
            ),
            home: Scaffold(
              body: Center(
                child: TelegramThemeToggleButton(
                  isDark: mode == ThemeMode.dark,
                  onToggleTheme: (next) async => setState(() => mode = next),
                ),
              ),
            ),
          ),
        ),
      );

      expect(mode, ThemeMode.dark);
      // Verify repeated toggling works indefinitely (not just 1x!)
      await tester.tap(find.byType(TelegramThemeToggleButton));
      await tester.pumpAndSettle();
      expect(mode, ThemeMode.light);

      await tester.tap(find.byType(TelegramThemeToggleButton));
      await tester.pumpAndSettle();
      expect(mode, ThemeMode.dark);

      await tester.tap(find.byType(TelegramThemeToggleButton));
      await tester.pumpAndSettle();
      expect(mode, ThemeMode.light);

      await tester.tap(find.byType(TelegramThemeToggleButton));
      await tester.pumpAndSettle();
      expect(mode, ThemeMode.dark);
    });
  });
}
