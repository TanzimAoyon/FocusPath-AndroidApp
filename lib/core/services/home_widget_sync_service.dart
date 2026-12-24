import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

import '../../features/state/domain/app_state_model.dart';

/// Dynamic mood states for FocusPath's chibi dragonfly home-screen widgets.
enum FocusWidgetMood {
  happy,
  hopeful,
  stern,
  urgent,
  sad,
}

/// Parsed payload for `focuspath://focus?...` widget deep links.
class FocusDeepLinkPayload {
  const FocusDeepLinkPayload({
    required this.title,
    required this.durationMinutes,
    this.linkedItemId,
    this.linkedItemType,
  });

  final String title;
  final int durationMinutes;
  final String? linkedItemId;
  final String? linkedItemType;

  static FocusDeepLinkPayload? tryParse(Uri? uri) {
    if (uri == null) return null;
    if (uri.scheme.toLowerCase() != 'focuspath') return null;
    final host = uri.host.toLowerCase();
    final path = uri.path.toLowerCase();
    if (host != 'focus' && path != '/focus') return null;

    final rawTitle = (uri.queryParameters['title'] ?? '').trim();
    final rawMinutes = int.tryParse(uri.queryParameters['minutes'] ?? '');
    final rawTaskId = (uri.queryParameters['taskId'] ?? '').trim();
    final rawTaskType = (uri.queryParameters['taskType'] ?? '').trim();

    return FocusDeepLinkPayload(
      title: rawTitle.isNotEmpty ? rawTitle : 'Deep Focus Sprint',
      durationMinutes: (rawMinutes ?? 25).clamp(5, 180),
      linkedItemId: rawTaskId.isNotEmpty ? rawTaskId : null,
      linkedItemType: rawTaskType.isNotEmpty ? rawTaskType : null,
    );
  }
}

/// Immutable snapshot pushed to Android `SharedPreferences` for all 3 home-screen widgets.
class FocusWidgetSnapshot {
  const FocusWidgetSnapshot({
    required this.streak,
    required this.xp,
    required this.completedToday,
    required this.snapshotDate,
    required this.dailyProgressPct,
    required this.weekDotsMask,
    required this.partnerName,
    required this.sharedGoalTitle,
    required this.suggestedTitle,
    required this.suggestedMinutes,
    required this.suggestedTaskId,
    required this.suggestedTaskType,
    required this.mood,
    required this.caption,
    required this.shortStatus,
  });

  final int streak;
  final int xp;
  final bool completedToday;
  final String snapshotDate;
  final int dailyProgressPct;
  final int weekDotsMask;
  final String partnerName;
  final String sharedGoalTitle;
  final String suggestedTitle;
  final int suggestedMinutes;
  final String suggestedTaskId;
  final String suggestedTaskType;
  final FocusWidgetMood mood;
  final String caption;
  final String shortStatus;

  /// Evaluates the 5 Duolingo-style chibi dragonfly moods cleanly from state + local hour.
  static FocusWidgetMood resolveMood({
    required bool completedToday,
    required int streak,
    required int hourOfDay,
  }) {
    if (completedToday) return FocusWidgetMood.happy;
    if (streak <= 0) return FocusWidgetMood.sad;
    if (hourOfDay >= 22) return FocusWidgetMood.urgent;
    if (hourOfDay >= 18) return FocusWidgetMood.stern;
    return FocusWidgetMood.hopeful;
  }

  /// Dynamic encouraging/urgent copy, prioritizing active Shared Goal partner nudges
  /// when the user has not completed today's streak action yet.
  static String resolveCaption({
    required FocusWidgetMood mood,
    required int streak,
    String? partnerName,
  }) {
    final trimmedPartner = (partnerName ?? '').trim();
    if (mood == FocusWidgetMood.happy) {
      return streak > 0 ? 'Focus locked in! Streak safe!' : 'Focus locked in!';
    }
    if (trimmedPartner.isNotEmpty) {
      if (mood == FocusWidgetMood.urgent) {
        return "Last chance! Don't let $trimmedPartner down!";
      }
      return "Don't let $trimmedPartner down!";
    }
    return switch (mood) {
      FocusWidgetMood.happy => 'Streak safe!',
      FocusWidgetMood.hopeful => 'Ready to focus?',
      FocusWidgetMood.stern => "Don't lose your $streak-day streak!",
      FocusWidgetMood.urgent => "Last chance! Save your $streak-day streak!",
      FocusWidgetMood.sad => 'Tap to spark your streak!',
    };
  }

  static String resolveShortStatus({
    required FocusWidgetMood mood,
    required int streak,
    String? partnerName,
  }) {
    final trimmedPartner = (partnerName ?? '').trim();
    if (mood == FocusWidgetMood.happy) return 'Streak safe!';
    if (mood == FocusWidgetMood.urgent) return 'Last chance!';
    if (trimmedPartner.isNotEmpty) return 'Team $trimmedPartner';
    return switch (mood) {
      FocusWidgetMood.happy => 'Streak safe!',
      FocusWidgetMood.hopeful => 'Ready to focus?',
      FocusWidgetMood.stern => 'Save ${streak}d!',
      FocusWidgetMood.urgent => 'Last chance!',
      FocusWidgetMood.sad => 'Spark streak!',
    };
  }

  /// Builds a 7-bit mask for the current Mon–Sun week (bit 0 = Monday .. bit 6 = Sunday).
  static int computeWeekDotsMask(
    List<String> activeDays, {
    DateTime? now,
  }) {
    final today = now ?? DateTime.now();
    final dayStart = DateTime(today.year, today.month, today.day);
    final monday = dayStart.subtract(Duration(days: dayStart.weekday - 1));
    final activeSet = activeDays.toSet();

    var mask = 0;
    for (var i = 0; i < 7; i++) {
      final date = monday.add(Duration(days: i));
      final key =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      if (activeSet.contains(key)) {
        mask |= (1 << i);
      }
    }
    return mask;
  }

  static FocusWidgetSnapshot fromAppState(
    FocusPathAppState appState, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final todayKey =
        '${current.year}-${current.month.toString().padLeft(2, '0')}-${current.day.toString().padLeft(2, '0')}';
    final completedToday = appState.lastRewardDate == todayKey ||
        appState.activeDays.contains(todayKey);

    // Resolve active Shared Goal buddy (preferring the currently active goal if shared).
    GoalSummary? sharedGoal;
    final activeGoal = appState.activeGoal;
    if (activeGoal != null &&
        activeGoal.isSharedGoal &&
        activeGoal.status != 'done') {
      sharedGoal = activeGoal;
    } else {
      for (final g in appState.goals) {
        if (g.isSharedGoal && g.status != 'done') {
          sharedGoal = g;
          break;
        }
      }
    }
    var partnerName = sharedGoal?.sharedWith?.name.trim() ?? '';
    if (partnerName.isEmpty) {
      final handle = sharedGoal?.sharedWith?.username.trim() ?? '';
      if (handle.isNotEmpty) partnerName = '@$handle';
    }
    final sharedGoalTitle = sharedGoal?.title.trim() ?? '';

    // Compute daily progress % from Daily Plan top 3 + today's tasks/practices.
    var totalDailyItems = appState.daily.tasks.length;
    var doneDailyItems = appState.daily.completedCount;
    for (final todo in appState.todos) {
      if (todo['date']?.toString() == todayKey) {
        totalDailyItems++;
        if (todo['done'] == true) doneDailyItems++;
      }
    }
    for (final practice in appState.practices) {
      if (practice['date']?.toString() == todayKey) {
        totalDailyItems++;
        if (practice['done'] == true) doneDailyItems++;
      }
    }
    final int dailyProgressPct;
    if (totalDailyItems > 0) {
      dailyProgressPct =
          ((doneDailyItems / totalDailyItems) * 100).round().clamp(0, 100);
    } else {
      dailyProgressPct = completedToday ? 100 : 0;
    }

    // Pick top suggested task/practice for Large widget's "Start Focus" CTA.
    var suggestedTitle = 'Deep Focus Sprint';
    var suggestedMinutes = appState.minutesTarget.clamp(5, 180);
    var suggestedTaskId = '';
    var suggestedTaskType = '';

    final pendingPractice = appState.practices.cast<Map<String, dynamic>?>().firstWhere(
          (p) => p != null && p['done'] != true,
          orElse: () => null,
        );
    final pendingTodo = appState.todos.cast<Map<String, dynamic>?>().firstWhere(
          (t) => t != null && t['done'] != true,
          orElse: () => null,
        );
    final pendingDaily = appState.daily.tasks.cast<DailyTaskItem?>().firstWhere(
          (d) => d != null && !d.done && d.text.trim().isNotEmpty,
          orElse: () => null,
        );

    if (pendingPractice != null) {
      suggestedTitle =
          (pendingPractice['title'] ?? 'Practice Session').toString().trim();
      suggestedMinutes =
          ((pendingPractice['duration'] as num?)?.toInt() ?? 25).clamp(5, 180);
      suggestedTaskId = (pendingPractice['id'] ?? '').toString();
      suggestedTaskType = 'practice';
    } else if (pendingTodo != null) {
      suggestedTitle =
          (pendingTodo['title'] ?? 'Focus Task').toString().trim();
      suggestedMinutes =
          ((pendingTodo['duration'] as num?)?.toInt() ?? 25).clamp(5, 180);
      suggestedTaskId = (pendingTodo['id'] ?? '').toString();
      suggestedTaskType = 'task';
    } else if (pendingDaily != null) {
      suggestedTitle = pendingDaily.text.trim();
      suggestedMinutes = appState.daily.blockTime.clamp(5, 180);
      suggestedTaskType = 'daily';
    } else if (activeGoal != null && activeGoal.title.trim().isNotEmpty) {
      suggestedTitle = activeGoal.title.trim();
    }

    final mood = resolveMood(
      completedToday: completedToday,
      streak: appState.streak,
      hourOfDay: current.hour,
    );
    final caption = resolveCaption(
      mood: mood,
      streak: appState.streak,
      partnerName: partnerName,
    );
    final shortStatus = resolveShortStatus(
      mood: mood,
      streak: appState.streak,
      partnerName: partnerName,
    );

    return FocusWidgetSnapshot(
      streak: appState.streak < 0 ? 0 : appState.streak,
      xp: appState.xp < 0 ? 0 : appState.xp,
      completedToday: completedToday,
      snapshotDate: todayKey,
      dailyProgressPct: dailyProgressPct,
      weekDotsMask: computeWeekDotsMask(appState.activeDays, now: current),
      partnerName: partnerName,
      sharedGoalTitle: sharedGoalTitle,
      suggestedTitle:
          suggestedTitle.isEmpty ? 'Deep Focus Sprint' : suggestedTitle,
      suggestedMinutes: suggestedMinutes,
      suggestedTaskId: suggestedTaskId,
      suggestedTaskType: suggestedTaskType,
      mood: mood,
      caption: caption,
      shortStatus: shortStatus,
    );
  }

  /// Key-value payload matching Kotlin `FocusWidgetRenderer`.
  Map<String, Object?> toWidgetData() => <String, Object?>{
        'fp_streak': streak,
        'fp_xp': xp,
        'fp_completed_today': completedToday,
        'fp_snapshot_date': snapshotDate,
        'fp_daily_progress_pct': dailyProgressPct,
        'fp_week_dots_mask': weekDotsMask,
        'fp_partner_name': partnerName,
        'fp_shared_goal_title': sharedGoalTitle,
        'fp_suggested_title': suggestedTitle,
        'fp_suggested_minutes': suggestedMinutes,
        'fp_suggested_task_id': suggestedTaskId,
        'fp_suggested_task_type': suggestedTaskType,
      };
}

typedef WidgetSaveFn = Future<bool?> Function(String key, Object? value);
typedef WidgetUpdateFn = Future<bool?> Function(String qualifiedAndroidName);
typedef WidgetInitialUriFn = Future<Uri?> Function();

/// Bridges FocusPath state with the 3 native Android `AppWidgetProvider`s
/// (Small, Medium, Large) and deep-link launches into Focus Shield.
class HomeWidgetSyncService {
  HomeWidgetSyncService({
    WidgetSaveFn? saveData,
    WidgetUpdateFn? updateProvider,
    WidgetInitialUriFn? getInitialUri,
    Stream<Uri?>? widgetClickStream,
  })  : _saveData = saveData ?? _defaultSaveData,
        _updateProvider = updateProvider ?? _defaultUpdateProvider,
        _getInitialUri = getInitialUri ?? _defaultGetInitialUri,
        _customWidgetClickStream = widgetClickStream;

  static const List<String> androidWidgetProviders = <String>[
    'com.example.focuspath_android_app.widget.FocusStreakSmallWidgetProvider',
    'com.example.focuspath_android_app.widget.DailyCompanionMediumWidgetProvider',
    'com.example.focuspath_android_app.widget.FocusDashboardLargeWidgetProvider',
  ];

  final WidgetSaveFn _saveData;
  final WidgetUpdateFn _updateProvider;
  final WidgetInitialUriFn _getInitialUri;
  final Stream<Uri?>? _customWidgetClickStream;

  static Future<bool?> _defaultSaveData(String key, Object? value) {
    return HomeWidget.saveWidgetData<Object?>(key, value);
  }

  static Future<bool?> _defaultUpdateProvider(String qualifiedAndroidName) {
    return HomeWidget.updateWidget(qualifiedAndroidName: qualifiedAndroidName);
  }

  static Future<Uri?> _defaultGetInitialUri() {
    return HomeWidget.initiallyLaunchedFromHomeWidget();
  }

  bool get _isAndroidRuntime =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Pushes the latest snapshot to SharedPreferences and refreshes all 3 providers.
  Future<FocusWidgetSnapshot> syncFromAppState(
    FocusPathAppState appState, {
    DateTime? now,
    bool forceRun = false,
  }) async {
    final snapshot = FocusWidgetSnapshot.fromAppState(appState, now: now);
    if (!forceRun && !_isAndroidRuntime) {
      return snapshot;
    }

    try {
      final data = snapshot.toWidgetData();
      for (final entry in data.entries) {
        await _saveData(entry.key, entry.value);
      }
      for (final provider in androidWidgetProviders) {
        await _updateProvider(provider);
      }
    } on MissingPluginException {
      // Safe no-op inside widget/unit tests without native channel registration.
    } on PlatformException {
      // Never crash state persistence if launcher widget manager is temporarily busy.
    }
    return snapshot;
  }

  /// Checks if the app was cold-launched via a FocusPath home-screen widget tap.
  Future<FocusDeepLinkPayload?> checkInitialFocusDeepLink() async {
    try {
      final uri = await _getInitialUri();
      return FocusDeepLinkPayload.tryParse(uri);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Emits parsed `FocusDeepLinkPayload` events when the user taps "Start Focus"
  /// on the Large Focus Dashboard widget while the app is warm or resumed.
  Stream<FocusDeepLinkPayload> get focusDeepLinks {
    final source = _customWidgetClickStream ??
        (_isAndroidRuntime
            ? HomeWidget.widgetClicked
            : const Stream<Uri?>.empty());
    return source
        .map(FocusDeepLinkPayload.tryParse)
        .where((payload) => payload != null)
        .cast<FocusDeepLinkPayload>();
  }
}
