import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/services/app_settings_controller.dart';
import 'core/theme/focuspath_colors.dart';
import 'core/theme/focuspath_theme.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/shell/presentation/main_shell_screen.dart';
import 'features/splash/presentation/splash_screen.dart';

class FocusPathApp extends ConsumerWidget {
  const FocusPathApp({
    super.key,
    this.useGoogleFonts = true,
    this.showSplash = true,
  });

  final bool useGoogleFonts;
  final bool showSplash;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(
      appSettingsProvider.select((s) => s.themeMode),
    );

    // SplashScreen is the actual initial `home` widget in MaterialApp.
    // No auth listener or router can redirect away until SplashScreen finishes
    // BOTH its animation AND app/Supabase initialization via Future.wait.
    return MaterialApp(
      title: 'FocusPath',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: FocusPathTheme.light(useGoogleFonts: useGoogleFonts),
      darkTheme: FocusPathTheme.dark(useGoogleFonts: useGoogleFonts),
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final overlayStyle = (isDark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
        );
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlayStyle,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: showSplash
          ? SplashScreen(
              nextScreenBuilder: (_) => const _AuthGate(),
            )
          : const _AuthGate(),
    );
  }
}

class _AuthGate extends ConsumerWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(
      authControllerProvider.select((s) => s.status),
    );

    if (status == AuthStatus.restoring) {
      return Scaffold(
        backgroundColor: context.fp.softCanvas,
        body: const SizedBox.shrink(),
      );
    }

    if (status == AuthStatus.authenticated || status == AuthStatus.guest) {
      return const MainShellScreen();
    }

    return const AuthScreen();
  }
}
