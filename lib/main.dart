import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/astralith_theme.dart';
import 'core/widgets/telegram_theme_switcher.dart';
import 'features/shell/astralith_shell.dart';
import 'services/brand_logo_service.dart';
import 'services/card_skin_catalog_service.dart';
import 'services/telemetry_service.dart';
import 'state/astralith_providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Prevent unhandled async platform/font errors from force-closing the app
  // and report anonymous error diagnostics to developer console when online.
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    TelemetryService.instance.reportError(
      details.exception,
      details.stack,
      context: details.context?.toDescription() ?? 'flutter_error',
    );
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    TelemetryService.instance.reportError(
      error,
      stack,
      context: 'platform_dispatcher',
    );
    return true;
  };

  try {
    await SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
    ]);

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Color(0xFF000000),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  } catch (_) {
    // Continue launching even if system UI chrome calls fail on custom ROMs
  }

  runApp(const ProviderScope(child: AstralithApp()));

  // Non-blocking Hybrid CDN catalog refresh (picks up newly published cards & brand logos).
  unawaited(CardSkinCatalogService.refreshFromCdn());
  unawaited(BrandLogoService.refreshFromCdn());
}

class AstralithApp extends ConsumerWidget {
  const AstralithApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp(
      title: 'Astralith',
      debugShowCheckedModeBanner: false,
      theme: AstralithTheme.buildLightTheme(),
      darkTheme: AstralithTheme.buildDarkTheme(),
      themeMode: themeMode,
      // Zero implicit AnimatedTheme lerp so Telegram's circular reveal composites
      // two 100% crisp, static layers at a locked 60/120 FPS without mid-fade stutter!
      themeAnimationDuration: Duration.zero,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final overlayStyle = isDark
            ? const SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: Brightness.light,
                systemNavigationBarColor: Color(0xFF000000),
                systemNavigationBarIconBrightness: Brightness.light,
              )
            : const SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                statusBarIconBrightness: Brightness.dark,
                systemNavigationBarColor: Color(0xFFF4F5F7),
                systemNavigationBarIconBrightness: Brightness.dark,
              );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: TelegramThemeSwitcherScope(
            child: child ?? const SizedBox.shrink(),
          ),
        );
      },
      home: const AstralithShell(),
    );
  }
}
