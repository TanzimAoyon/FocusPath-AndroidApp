import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

/// Keeps startup non-blocking so Flutter paints the animated `SplashScreen`
/// immediately on frame 1 while app initialization (Supabase, settings,
/// notifications, and session restore) runs in parallel inside `SplashScreen`.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
  runApp(
    const ProviderScope(
      child: FocusPathApp(),
    ),
  );
}
