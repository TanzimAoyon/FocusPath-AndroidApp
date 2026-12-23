import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/services/app_settings_controller.dart';
import 'core/theme/focuspath_colors.dart';
import 'core/theme/focuspath_theme.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/shell/presentation/main_shell_screen.dart';
import 'features/shell/presentation/widgets/focuspath_brand_mark.dart';

class FocusPathApp extends ConsumerWidget {
  const FocusPathApp({
    super.key,
    this.useGoogleFonts = true,
  });

  final bool useGoogleFonts;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final settings = ref.watch(appSettingsProvider);

    return MaterialApp(
      title: 'FocusPath',
      debugShowCheckedModeBanner: false,
      themeMode: settings.themeMode,
      theme: FocusPathTheme.light(useGoogleFonts: useGoogleFonts),
      darkTheme: FocusPathTheme.dark(useGoogleFonts: useGoogleFonts),
      home: switch (authState.status) {
        AuthStatus.restoring => const _SplashRestoreScreen(),
        AuthStatus.unauthenticated => const AuthScreen(),
        AuthStatus.authenticated || AuthStatus.guest => const MainShellScreen(),
      },
    );
  }
}

class _SplashRestoreScreen extends StatelessWidget {
  const _SplashRestoreScreen();

  @override
  Widget build(BuildContext context) {
    final fp = context.fp;
    return Scaffold(
      backgroundColor: fp.softCanvas,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FocusPathBrandMark(size: 52),
            const SizedBox(height: 20),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: fp.accentGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
