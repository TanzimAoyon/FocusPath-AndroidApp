import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'core/config/app_config.dart';
import 'core/services/app_settings_controller.dart';
import 'core/services/notification_service.dart';
import 'features/auth/presentation/auth_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Optional direct Supabase SDK initialization when keys are passed via --dart-define.
  // Primary Auth & State sync flows run through FocusPath's existing Vercel API.
  if (AppConfig.hasDirectSupabaseConfig) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      publishableKey: AppConfig.supabaseAnonKey,
    );
  }

  final initialSettings = await AppSettingsState.loadFromPrefs();
  final notificationService = NotificationService();
  await notificationService.initialize();

  runApp(
    ProviderScope(
      overrides: [
        initialAppSettingsProvider.overrideWithValue(initialSettings),
        notificationServiceProvider.overrideWithValue(notificationService),
      ],
      child: const FocusPathApp(),
    ),
  );
}
