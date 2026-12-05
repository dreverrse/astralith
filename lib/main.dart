import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/astralith_theme.dart';
import 'features/shell/astralith_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Prevent unhandled async platform/font errors from force-closing the app
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
  };
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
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
        systemNavigationBarColor: Color(0xFF121212),
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
  } catch (_) {
    // Continue launching even if system UI chrome calls fail on custom ROMs
  }

  runApp(const ProviderScope(child: AstralithApp()));
}

class AstralithApp extends StatelessWidget {
  const AstralithApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Astralith',
      debugShowCheckedModeBanner: false,
      theme: AstralithTheme.buildDarkTheme(),
      home: const AstralithShell(),
    );
  }
}
