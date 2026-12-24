import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

/// Keeps startup non-blocking so Flutter paints the animated `SplashScreen`
/// immediately on frame 1 while app initialization (Supabase, settings,
/// notifications, and session restore) runs in parallel inside `SplashScreen`.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    const ProviderScope(
      child: FocusPathApp(),
    ),
  );
}
