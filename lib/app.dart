import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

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

    return MaterialApp(
      title: 'FocusPath',
      debugShowCheckedModeBanner: false,
      theme: FocusPathTheme.light(useGoogleFonts: useGoogleFonts),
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
    return const Scaffold(
      backgroundColor: FocusPathColors.softSageBackground,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FocusPathBrandMark(size: 52),
            SizedBox(height: 20),
            SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.6,
                color: FocusPathColors.primaryGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
