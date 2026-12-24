import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/services/app_settings_controller.dart';
import 'core/theme/focuspath_theme.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/shell/presentation/main_shell_screen.dart';
import 'features/splash/presentation/splash_screen.dart';

class FocusPathApp extends ConsumerStatefulWidget {
  const FocusPathApp({
    super.key,
    this.useGoogleFonts = true,
    this.showSplash = true,
  });

  final bool useGoogleFonts;
  final bool showSplash;

  @override
  ConsumerState<FocusPathApp> createState() => _FocusPathAppState();
}

class _FocusPathAppState extends ConsumerState<FocusPathApp> {
  late bool _splashComplete;

  @override
  void initState() {
    super.initState();
    _splashComplete = !widget.showSplash;
  }

  void _onSplashComplete() {
    if (!mounted || _splashComplete) return;
    setState(() => _splashComplete = true);
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final settings = ref.watch(appSettingsProvider);

    final Widget home;
    if (!_splashComplete || authState.status == AuthStatus.restoring) {
      home = SplashScreen(
        key: const ValueKey<String>('focuspath_splash'),
        onAnimationComplete: _onSplashComplete,
      );
    } else if (authState.status == AuthStatus.authenticated ||
        authState.status == AuthStatus.guest) {
      home = const MainShellScreen(
        key: ValueKey<String>('focuspath_main_shell'),
      );
    } else {
      home = const AuthScreen(
        key: ValueKey<String>('focuspath_auth'),
      );
    }

    return MaterialApp(
      title: 'FocusPath',
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      theme: FocusPathTheme.light(useGoogleFonts: widget.useGoogleFonts),
      darkTheme: FocusPathTheme.dark(useGoogleFonts: widget.useGoogleFonts),
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 280),
        child: home,
      ),
    );
  }
}
