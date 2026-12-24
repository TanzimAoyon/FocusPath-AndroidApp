import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Persisted local device preferences for FocusPath:
/// - ThemeMode (`light` = Day, `dark` = Dark, `system` = Device)
/// - Smart Daily Streak Reminder toggle & scheduled time (default 8:00 PM)
/// - Locally mirrored pinned progression badge ID
class AppSettingsState {
  const AppSettingsState({
    this.themeMode = ThemeMode.light,
    this.streakReminderEnabled = true,
    this.streakReminderHour = 20,
    this.streakReminderMinute = 0,
    this.soundEffectsEnabled = true,
    this.pinnedBadgeId,
  });

  final ThemeMode themeMode;
  final bool streakReminderEnabled;
  final int streakReminderHour;
  final int streakReminderMinute;
  final bool soundEffectsEnabled;
  final String? pinnedBadgeId;

  TimeOfDay get streakReminderTime => TimeOfDay(
        hour: streakReminderHour.clamp(0, 23),
        minute: streakReminderMinute.clamp(0, 59),
      );

  String get formattedReminderTime {
    final h = streakReminderHour.clamp(0, 23);
    final m = streakReminderMinute.clamp(0, 59).toString().padLeft(2, '0');
    final period = h >= 12 ? 'PM' : 'AM';
    final displayHour = h % 12 == 0 ? 12 : h % 12;
    return '$displayHour:$m $period';
  }

  AppSettingsState copyWith({
    ThemeMode? themeMode,
    bool? streakReminderEnabled,
    int? streakReminderHour,
    int? streakReminderMinute,
    bool? soundEffectsEnabled,
    String? pinnedBadgeId,
    bool clearPinnedBadge = false,
  }) {
    return AppSettingsState(
      themeMode: themeMode ?? this.themeMode,
      streakReminderEnabled:
          streakReminderEnabled ?? this.streakReminderEnabled,
      streakReminderHour: streakReminderHour ?? this.streakReminderHour,
      streakReminderMinute: streakReminderMinute ?? this.streakReminderMinute,
      soundEffectsEnabled: soundEffectsEnabled ?? this.soundEffectsEnabled,
      pinnedBadgeId:
          clearPinnedBadge ? null : (pinnedBadgeId ?? this.pinnedBadgeId),
    );
  }

  static const _themeKey = 'focuspath_theme_mode_v1';
  static const _streakEnabledKey = 'focuspath_streak_reminder_enabled_v1';
  static const _streakHourKey = 'focuspath_streak_reminder_hour_v1';
  static const _streakMinuteKey = 'focuspath_streak_reminder_minute_v1';
  static const _soundEffectsKey = 'focuspath_sound_effects_enabled_v1';
  static const _pinnedBadgeKey = 'focuspath_pinned_badge_id_v1';

  static ThemeMode parseThemeMode(String? raw) {
    return switch (raw) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }

  static String serializeThemeMode(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
  }

  /// Pre-loads persisted settings before `runApp()` so the chosen theme
  /// applies immediately on cold start without a light/dark flash.
  static Future<AppSettingsState> loadFromPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return AppSettingsState(
        themeMode: parseThemeMode(prefs.getString(_themeKey)),
        streakReminderEnabled: prefs.getBool(_streakEnabledKey) ?? true,
        streakReminderHour: (prefs.getInt(_streakHourKey) ?? 20).clamp(0, 23),
        streakReminderMinute:
            (prefs.getInt(_streakMinuteKey) ?? 0).clamp(0, 59),
        soundEffectsEnabled: prefs.getBool(_soundEffectsKey) ?? true,
        pinnedBadgeId: prefs.getString(_pinnedBadgeKey),
      );
    } catch (_) {
      return const AppSettingsState();
    }
  }
}

/// Optional initial state override populated in `main.dart` before `runApp`.
final initialAppSettingsProvider = Provider<AppSettingsState>(
  (ref) => const AppSettingsState(),
);

final appSettingsProvider =
    NotifierProvider<AppSettingsController, AppSettingsState>(
  AppSettingsController.new,
);

class AppSettingsController extends Notifier<AppSettingsState> {
  @override
  AppSettingsState build() {
    final initial = ref.watch(initialAppSettingsProvider);
    Future.microtask(_hydrateIfNeeded);
    return initial;
  }

  bool _hydrated = false;
  Future<void>? _hydrationFuture;

  Future<void> ensureHydrated() => _hydrateIfNeeded();

  Future<void> _hydrateIfNeeded() {
    if (_hydrated) return Future<void>.value();
    return _hydrationFuture ??= _runHydration();
  }

  Future<void> _runHydration() async {
    final loaded = await AppSettingsState.loadFromPrefs();
    _hydrated = true;
    // Preserve any mutation made before async hydration finished.
    if (state.themeMode == const AppSettingsState().themeMode &&
        loaded.themeMode != state.themeMode) {
      state = loaded;
    } else {
      state = state.copyWith(
        streakReminderEnabled: loaded.streakReminderEnabled,
        streakReminderHour: loaded.streakReminderHour,
        streakReminderMinute: loaded.streakReminderMinute,
        soundEffectsEnabled: loaded.soundEffectsEnabled,
        pinnedBadgeId: state.pinnedBadgeId ?? loaded.pinnedBadgeId,
      );
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _hydrated = true;
    state = state.copyWith(themeMode: mode);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        AppSettingsState._themeKey,
        AppSettingsState.serializeThemeMode(mode),
      );
    } catch (_) {}
  }

  Future<void> setStreakReminderEnabled(bool enabled) async {
    _hydrated = true;
    state = state.copyWith(streakReminderEnabled: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppSettingsState._streakEnabledKey, enabled);
    } catch (_) {}
  }

  Future<void> setStreakReminderTime(int hour, int minute) async {
    _hydrated = true;
    final safeHour = hour.clamp(0, 23);
    final safeMinute = minute.clamp(0, 59);
    state = state.copyWith(
      streakReminderHour: safeHour,
      streakReminderMinute: safeMinute,
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(AppSettingsState._streakHourKey, safeHour);
      await prefs.setInt(AppSettingsState._streakMinuteKey, safeMinute);
    } catch (_) {}
  }

  Future<void> setSoundEffectsEnabled(bool enabled) async {
    _hydrated = true;
    state = state.copyWith(soundEffectsEnabled: enabled);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(AppSettingsState._soundEffectsKey, enabled);
    } catch (_) {}
  }

  Future<void> setPinnedBadgeId(String? badgeId) async {
    _hydrated = true;
    state = badgeId == null || badgeId.isEmpty
        ? state.copyWith(clearPinnedBadge: true)
        : state.copyWith(pinnedBadgeId: badgeId);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (badgeId == null || badgeId.isEmpty) {
        await prefs.remove(AppSettingsState._pinnedBadgeKey);
      } else {
        await prefs.setString(AppSettingsState._pinnedBadgeKey, badgeId);
      }
    } catch (_) {}
  }
}
