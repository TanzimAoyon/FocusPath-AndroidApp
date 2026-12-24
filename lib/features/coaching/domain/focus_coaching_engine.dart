import 'dart:math' as math;

import '../../state/domain/app_state_model.dart';

/// Strict 3-step sequential action-gated progression for Stage 4 of 7
/// ("Build a focus routine"):
///   1. Complete 2 Practice sessions (auto-tracked `0/2` -> `2/2`)
///   2. Complete 4 To-Dos (unlocks after Step 1; auto-tracked `0/4` -> `4/4`)
///   3. Learn Time Block Method & complete 1 natural Focus Shield session
///      hitting `00:00` (unlocks after Step 2; auto-tracked `0/1` -> `1/1`)
///   4. Quick Reflection unlocks strictly after all 3 steps are complete.
class Stage4AutoProgress {
  const Stage4AutoProgress({
    required this.completedPractices,
    required this.completedTodos,
    required this.completedFocusSessions,
  });

  static const int practiceTarget = 2;
  static const int todoTarget = 4;
  static const int focusTarget = 1;

  final int completedPractices;
  final int completedTodos;
  final int completedFocusSessions;

  int get practiceProgress => completedPractices.clamp(0, practiceTarget);
  int get todoProgress => completedTodos.clamp(0, todoTarget);
  int get focusProgress => completedFocusSessions.clamp(0, focusTarget);

  bool get step1Unlocked => true;
  bool get step1Done => completedPractices >= practiceTarget;

  bool get step2Unlocked => step1Done;
  bool get step2Done => step2Unlocked && completedTodos >= todoTarget;

  bool get step3Unlocked => step2Done;
  bool get step3Done => step3Unlocked && completedFocusSessions >= focusTarget;

  bool get reflectionUnlocked => step1Done && step2Done && step3Done;

  int get completedStepCount =>
      (step1Done ? 1 : 0) + (step2Done ? 1 : 0) + (step3Done ? 1 : 0);

  factory Stage4AutoProgress.fromAppState(FocusPathAppState appState) {
    final activeDonePractices =
        appState.practices.where((p) => p['done'] == true).length;
    final historyPractices = appState.history
        .where((h) => h['type']?.toString() == 'practice')
        .length;
    final practiceCount = math.max(activeDonePractices, historyPractices);

    final activeDoneTodos =
        appState.todos.where((t) => t['done'] == true).length;
    final historyTodos = appState.history
        .where(
          (h) =>
              h['type']?.toString() == 'task' ||
              h['type']?.toString() == 'todo',
        )
        .length;
    final todoCount = math.max(activeDoneTodos, historyTodos);

    // Focus Shield natural 00:00 completions ONLY (abandoned exits never count).
    final historyNaturalFocus = appState.history.where((h) {
      final type = h['type']?.toString() ?? '';
      return type == 'focus' && h['abandoned'] != true && h['completed'] != false;
    }).length;
    final focusCount = math.max(appState.focusSessions, historyNaturalFocus);

    return Stage4AutoProgress(
      completedPractices: practiceCount,
      completedTodos: todoCount,
      completedFocusSessions: focusCount,
    );
  }
}

enum DayPartWindow {
  morning,
  afternoon,
  evening,
  night,
}

extension DayPartWindowMeta on DayPartWindow {
  String get label => switch (this) {
        DayPartWindow.morning => 'Morning',
        DayPartWindow.afternoon => 'Afternoon',
        DayPartWindow.evening => 'Evening',
        DayPartWindow.night => 'Night',
      };

  String get timeRange => switch (this) {
        DayPartWindow.morning => '05:00 – 11:59',
        DayPartWindow.afternoon => '12:00 – 16:59',
        DayPartWindow.evening => '17:00 – 20:59',
        DayPartWindow.night => '21:00 – 04:59',
      };

  String get highPrioritySlot => switch (this) {
        DayPartWindow.morning => '08:00 – 11:30',
        DayPartWindow.afternoon => '13:00 – 16:00',
        DayPartWindow.evening => '18:00 – 20:30',
        DayPartWindow.night => '21:00 – 23:00',
      };

  static DayPartWindow fromHour(int hour) {
    final normalized = hour % 24;
    if (normalized >= 5 && normalized < 12) return DayPartWindow.morning;
    if (normalized >= 12 && normalized < 17) return DayPartWindow.afternoon;
    if (normalized >= 17 && normalized < 21) return DayPartWindow.evening;
    return DayPartWindow.night;
  }
}

class DayPartStats {
  const DayPartStats({
    required this.window,
    required this.completedCount,
    required this.abandonedCount,
    required this.totalMinutes,
  });

  final DayPartWindow window;
  final int completedCount;
  final int abandonedCount;
  final int totalMinutes;

  int get totalAttempts => completedCount + abandonedCount;

  /// Completion rate in `[0.0, 1.0]`.
  double get completionRate =>
      totalAttempts == 0 ? 0.0 : (completedCount / totalAttempts);

  int get completionPercent => (completionRate * 100).round();
}

class PeakFocusWindowReport {
  const PeakFocusWindowReport({
    required this.buckets,
    required this.totalSessionsAnalyzed,
    required this.peakWindow,
    required this.recommendation,
  });

  final List<DayPartStats> buckets;
  final int totalSessionsAnalyzed;
  final DayPartWindow? peakWindow;
  final String recommendation;

  bool get hasEnoughData => peakWindow != null && totalSessionsAnalyzed >= 2;

  DayPartStats? get peakStats {
    if (peakWindow == null) return null;
    for (final b in buckets) {
      if (b.window == peakWindow) return b;
    }
    return null;
  }
}

class DailyFocusPoint {
  const DailyFocusPoint({
    required this.weekdayLabel,
    required this.dateKey,
    required this.minutes,
    required this.completedSessions,
    required this.isToday,
  });

  final String weekdayLabel;
  final String dateKey;
  final int minutes;
  final int completedSessions;
  final bool isToday;
}

class WeeklyFocusStats {
  const WeeklyFocusStats({
    required this.dailyPoints,
    required this.totalFocusMinutes,
    required this.completedFocusSessions,
    required this.abandonedFocusSessions,
    required this.completedTasks,
    required this.completedPractices,
    required this.activeDaysThisWeek,
    required this.currentStreak,
    required this.peakReport,
  });

  final List<DailyFocusPoint> dailyPoints;
  final int totalFocusMinutes;
  final int completedFocusSessions;
  final int abandonedFocusSessions;
  final int completedTasks;
  final int completedPractices;
  final int activeDaysThisWeek;
  final int currentStreak;
  final PeakFocusWindowReport peakReport;

  int get totalTasksAndPractices => completedTasks + completedPractices;

  int get focusCompletionRatePercent {
    final total = completedFocusSessions + abandonedFocusSessions;
    if (total == 0) return 0;
    return ((completedFocusSessions / total) * 100).round();
  }
}

enum RefocusContext {
  pause,
  shortBreak5m,
  longBreak25m,
  abandon,
}

class WeekendReviewReport {
  const WeekendReviewReport({
    required this.weekKey,
    required this.isWeekendNow,
    required this.daysUntilWeekend,
    required this.isUsingCachedSnapshot,
    required this.generatedAtLabel,
    required this.goalTitle,
    required this.weeklyRecap,
    required this.optimalFocusWindow,
    required this.goalAdjustments,
    required this.stats,
  });

  final String weekKey;
  final bool isWeekendNow;
  final int daysUntilWeekend;
  final bool isUsingCachedSnapshot;
  final String generatedAtLabel;
  final String goalTitle;
  final String weeklyRecap;
  final String optimalFocusWindow;
  final List<String> goalAdjustments;
  final WeeklyFocusStats stats;

  String get countdownBadgeLabel {
    if (isWeekendNow) return 'Weekend Review Unlocked';
    if (daysUntilWeekend == 1) return 'Next review unlocks tomorrow';
    return 'Next review unlocks in $daysUntilWeekend days';
  }

  Map<String, dynamic> toSnapshotJson() => {
        'weekKey': weekKey,
        'generatedAt': generatedAtLabel,
        'goalTitle': goalTitle,
        'weeklyRecap': weeklyRecap,
        'optimalFocusWindow': optimalFocusWindow,
        'goalAdjustments': goalAdjustments,
      };
}

/// Pure, low-overhead coaching & analytics engine powering:
/// - Stage 4 auto-unlock tracking
/// - Stage 5 ("Protect your energy") Peak Focus analysis, AI break rules, & personalized refocus coaching
/// - Weekly Review visual focus charts & metrics
/// - Stage 7 ("Review & improve") Automated Weekend Review & goal-specific adjustments
class FocusCoachingEngine {
  const FocusCoachingEngine._();

  static const List<String> refreshActivityStarterChips = <String>[
    '5-min stretch',
    'Cold water splash',
    'Short walk outside',
    'Deep breathing',
    'Favorite calm song',
    'Tea or hydration',
  ];

  static int? _parseHourFromTime(dynamic rawTime) {
    final str = (rawTime ?? '').toString().trim();
    if (str.isEmpty) return null;
    if (str.contains(':')) {
      final h = int.tryParse(str.split(':').first.trim());
      if (h != null && h >= 0 && h <= 23) return h;
    }
    final h = int.tryParse(str);
    if (h != null && h >= 0 && h <= 23) return h;
    return null;
  }

  /// Analyzes completed focus & practice sessions + abandoned/paused events by time-of-day.
  static PeakFocusWindowReport analyzePeakFocusWindow(
    FocusPathAppState appState, {
    Set<String>? onlyDates,
  }) {
    final completedByBucket = <DayPartWindow, int>{
      for (final w in DayPartWindow.values) w: 0,
    };
    final abandonedByBucket = <DayPartWindow, int>{
      for (final w in DayPartWindow.values) w: 0,
    };
    final minutesByBucket = <DayPartWindow, int>{
      for (final w in DayPartWindow.values) w: 0,
    };

    var historyTrackedFocusOrPractice = 0;

    for (final entry in appState.history) {
      final date = (entry['date'] ?? '').toString();
      if (onlyDates != null && date.isNotEmpty && !onlyDates.contains(date)) {
        continue;
      }
      final type = (entry['type'] ?? '').toString();
      final isAbandoned =
          type == 'focus_abandoned' || entry['abandoned'] == true;
      final isFocusOrPractice =
          type == 'focus' || type == 'practice' || type == 'daily';
      if (!isAbandoned && !isFocusOrPractice) continue;

      final hour = _parseHourFromTime(entry['time']);
      if (hour == null) continue;
      final bucket = DayPartWindowMeta.fromHour(hour);
      final mins = (entry['minutes'] as num?)?.toInt() ?? 25;

      historyTrackedFocusOrPractice++;
      if (isAbandoned) {
        abandonedByBucket[bucket] = (abandonedByBucket[bucket] ?? 0) + 1;
      } else {
        completedByBucket[bucket] = (completedByBucket[bucket] ?? 0) + 1;
        minutesByBucket[bucket] = (minutesByBucket[bucket] ?? 0) + mins;
      }
    }

    // Supplement with aggregate hourly maps when analyzing all-time data and history is sparse.
    if (onlyDates == null && historyTrackedFocusOrPractice < 2) {
      for (final entry in appState.focusByHour.entries) {
        final hour = int.tryParse(entry.key);
        if (hour == null || entry.value <= 0) continue;
        final bucket = DayPartWindowMeta.fromHour(hour);
        completedByBucket[bucket] =
            (completedByBucket[bucket] ?? 0) + entry.value;
        minutesByBucket[bucket] =
            (minutesByBucket[bucket] ?? 0) + (entry.value * appState.minutesTarget);
      }
      for (final entry in appState.pauseByHour.entries) {
        final hour = int.tryParse(entry.key);
        if (hour == null || entry.value <= 0) continue;
        final bucket = DayPartWindowMeta.fromHour(hour);
        abandonedByBucket[bucket] =
            (abandonedByBucket[bucket] ?? 0) + entry.value;
      }
    }

    final buckets = DayPartWindow.values
        .map(
          (w) => DayPartStats(
            window: w,
            completedCount: completedByBucket[w] ?? 0,
            abandonedCount: abandonedByBucket[w] ?? 0,
            totalMinutes: minutesByBucket[w] ?? 0,
          ),
        )
        .toList();

    final totalSessions =
        buckets.fold<int>(0, (sum, b) => sum + b.totalAttempts);
    final totalCompleted =
        buckets.fold<int>(0, (sum, b) => sum + b.completedCount);

    if (totalSessions < 2 || totalCompleted == 0) {
      return PeakFocusWindowReport(
        buckets: buckets,
        totalSessionsAnalyzed: totalSessions,
        peakWindow: null,
        recommendation:
            'Complete at least 2 Focus Shield or Practice sessions at different times of day to unlock your personalized Peak Focus Window.',
      );
    }

    // Pick bucket with highest completion rate, breaking ties by completed count & total minutes.
    DayPartStats best = buckets.first;
    var found = false;
    for (final b in buckets) {
      if (b.completedCount == 0) continue;
      if (!found) {
        best = b;
        found = true;
        continue;
      }
      final rateDiff = b.completionRate - best.completionRate;
      if (rateDiff > 0.05 ||
          (rateDiff.abs() <= 0.05 && b.completedCount > best.completedCount) ||
          (rateDiff.abs() <= 0.05 &&
              b.completedCount == best.completedCount &&
              b.totalMinutes > best.totalMinutes)) {
        best = b;
      }
    }

    final recommendation =
        'Your highest focus completion rate is in the ${best.window.label} (${best.completionPercent}% across ${best.completedCount} completed ${best.completedCount == 1 ? 'session' : 'sessions'}). Schedule your hardest, highest-priority goal work between ${best.window.highPrioritySlot}.';

    return PeakFocusWindowReport(
      buckets: buckets,
      totalSessionsAnalyzed: totalSessions,
      peakWindow: best.window,
      recommendation: recommendation,
    );
  }

  /// Computes Mon–Sun weekly performance stats & chart points for Weekly Review and Weekend Review.
  static WeeklyFocusStats computeWeeklyStats(
    FocusPathAppState appState, {
    DateTime? now,
  }) {
    final current = now ?? DateTime.now();
    final todayDate = DateTime(current.year, current.month, current.day);
    final monday = todayDate.subtract(Duration(days: todayDate.weekday - 1));
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    final weekKeys = <String>[];
    for (var i = 0; i < 7; i++) {
      weekKeys.add(FocusPathAppState.formatDateKey(monday.add(Duration(days: i))));
    }
    final weekKeySet = weekKeys.toSet();
    final todayKey = FocusPathAppState.formatDateKey(todayDate);

    final minutesByDate = <String, int>{for (final k in weekKeys) k: 0};
    final sessionsByDate = <String, int>{for (final k in weekKeys) k: 0};

    var completedFocus = 0;
    var abandonedFocus = 0;
    var completedTasks = 0;
    var completedPractices = 0;

    for (final entry in appState.history) {
      final date = (entry['date'] ?? '').toString();
      if (!weekKeySet.contains(date)) continue;
      final type = (entry['type'] ?? '').toString();
      final mins = (entry['minutes'] as num?)?.toInt() ?? 0;

      if (type == 'focus_abandoned' || entry['abandoned'] == true) {
        abandonedFocus++;
      } else if (type == 'focus') {
        completedFocus++;
        minutesByDate[date] = (minutesByDate[date] ?? 0) + (mins > 0 ? mins : 25);
        sessionsByDate[date] = (sessionsByDate[date] ?? 0) + 1;
      } else if (type == 'practice') {
        completedPractices++;
        minutesByDate[date] = (minutesByDate[date] ?? 0) + (mins > 0 ? mins : 25);
        sessionsByDate[date] = (sessionsByDate[date] ?? 0) + 1;
      } else if (type == 'task' || type == 'todo') {
        completedTasks++;
        if (mins > 0) {
          minutesByDate[date] = (minutesByDate[date] ?? 0) + mins;
        }
      }
    }

    final points = <DailyFocusPoint>[];
    var totalMinutes = 0;
    for (var i = 0; i < 7; i++) {
      final key = weekKeys[i];
      final mins = minutesByDate[key] ?? 0;
      totalMinutes += mins;
      points.add(
        DailyFocusPoint(
          weekdayLabel: labels[i],
          dateKey: key,
          minutes: mins,
          completedSessions: sessionsByDate[key] ?? 0,
          isToday: key == todayKey,
        ),
      );
    }

    final activeDaysThisWeek =
        appState.activeDays.where(weekKeySet.contains).toSet().length;

    var peakReport = analyzePeakFocusWindow(appState, onlyDates: weekKeySet);
    if (!peakReport.hasEnoughData) {
      // Fall back to all-time peak window if the current week just started.
      peakReport = analyzePeakFocusWindow(appState);
    }

    return WeeklyFocusStats(
      dailyPoints: points,
      totalFocusMinutes: totalMinutes,
      completedFocusSessions: completedFocus,
      abandonedFocusSessions: abandonedFocus,
      completedTasks: completedTasks,
      completedPractices: completedPractices,
      activeDaysThisWeek: activeDaysThisWeek,
      currentStreak: appState.streak,
      peakReport: peakReport,
    );
  }

  /// Generates warm, contextual Focus Shield coaching referencing the user's saved `refreshActivity`.
  static String buildRefocusMessage({
    required RefocusContext context,
    required String refreshActivity,
  }) {
    final activity = refreshActivity.trim();
    if (activity.isEmpty) {
      return switch (context) {
        RefocusContext.pause =>
          'Paused — take two slow breaths, relax your shoulders, and step back in when ready. (Tip: save your favorite refresh activity in Protect Your Energy!)',
        RefocusContext.shortBreak5m =>
          '5-minute reset — step away from the screen, stretch, or sip some water so your mind returns crisp.',
        RefocusContext.longBreak25m =>
          '25-minute deep recharge — unplug completely, move your body, hydrate, and let your brain absorb what you learned.',
        RefocusContext.abandon =>
          'No guilt — stopping early is feedback, not failure. Take a quick breath, reset your space, and come back for a shorter focus block.',
      };
    }

    return switch (context) {
      RefocusContext.pause =>
        'Quick pause reset: try a moment of $activity, take two calm breaths, and jump right back into your block.',
      RefocusContext.shortBreak5m =>
        '5-minute break: step away from the screen for $activity so your attention resets cleanly before the next sprint.',
      RefocusContext.longBreak25m =>
        '25-minute deep recharge: unplug fully, enjoy $activity, hydrate, and give your brain space to consolidate what you just learned.',
      RefocusContext.abandon =>
        'Reset without guilt: step away for $activity to clear your head, then return for a lighter, calmer focus block when you feel ready.',
    };
  }

  /// Deterministic smart fallback break rule combining Stage 4 reflection,
  /// focus/abandonment pattern, peak window, and saved refresh activity.
  static String buildDeterministicBreakRule({
    required FocusPathAppState appState,
    PeakFocusWindowReport? peakReport,
  }) {
    final reflection = appState.stage4Reflection.trim();
    final lowerReflection = reflection.toLowerCase();
    final refresh = appState.refreshActivity.trim();
    final peak = peakReport ?? analyzePeakFocusWindow(appState);

    final abandonedCount = appState.history
        .where((h) => h['type'] == 'focus_abandoned' || h['abandoned'] == true)
        .length;
    final completedCount = math.max(
      appState.focusSessions,
      appState.history.where((h) => h['type'] == 'focus').length,
    );

    final highFriction = abandonedCount >= 2 ||
        (completedCount > 0 && abandonedCount > completedCount) ||
        lowerReflection.contains('tired') ||
        lowerReflection.contains('drain') ||
        lowerReflection.contains('hard') ||
        lowerReflection.contains('distract') ||
        lowerReflection.contains('phone') ||
        lowerReflection.contains('long');

    final workMins = highFriction ? 20 : appState.minutesTarget.clamp(25, 45);
    final shortBreak = 5;
    final longBreak = 25;

    final buffer = StringBuffer();
    if (highFriction) {
      buffer.write(
        'Use shorter $workMins-minute focus sprints followed by a strict $shortBreak-minute screen-free reset, and take a $longBreak-minute recovery break after 3 sprints.',
      );
    } else {
      buffer.write(
        'Run $workMins-minute focused time blocks with a $shortBreak-minute reset between blocks, then reward yourself with a $longBreak-minute recharge after 3 completed blocks.',
      );
    }

    if (reflection.isNotEmpty) {
      if (lowerReflection.contains('phone') ||
          lowerReflection.contains('notif') ||
          lowerReflection.contains('distract')) {
        buffer.write(
          ' Based on your Stage 4 reflection, keep your phone out of reach and turn on Strict Lock before starting.',
        );
      } else if (lowerReflection.contains('tired') ||
          lowerReflection.contains('sleep') ||
          lowerReflection.contains('energy')) {
        buffer.write(
          ' Since your Stage 4 reflection noted energy dips, end blocks before mental fatigue sets in rather than pushing through exhaustion.',
        );
      } else {
        buffer.write(
          ' Tailored to your Stage 4 reflection so your routine stays calm and repeatable.',
        );
      }
    }

    if (refresh.isNotEmpty) {
      buffer.write(' Use "$refresh" as your go-to break ritual.');
    }

    if (peak.peakWindow != null) {
      buffer.write(
        ' Protect your ${peak.peakWindow!.label} window (${peak.peakWindow!.highPrioritySlot}) for your hardest work.',
      );
    }

    return buffer.toString();
  }

  /// Deterministic goal-specific adjustments for Review & Improve when offline or in Guest Mode.
  static List<String> buildDeterministicGoalAdjustments({
    required FocusPathAppState appState,
    required WeeklyFocusStats stats,
  }) {
    final goal = appState.activeGoal;
    final goalTitle = goal?.title.trim().isNotEmpty == true
        ? goal!.title.trim()
        : 'your primary learning goal';
    final reflection = appState.stage4Reflection.trim();
    final refresh = appState.refreshActivity.trim();
    final peak = stats.peakReport.peakWindow;

    final adjustments = <String>[];

    if (peak != null) {
      adjustments.add(
        'Anchor one high-priority "$goalTitle" block during your ${peak.label} peak (${peak.highPrioritySlot}) before opening lower-value tasks.',
      );
    } else {
      adjustments.add(
        'Schedule two timed Focus Shield blocks for "$goalTitle" at different hours this week so FocusPath can pinpoint your Peak Focus Window.',
      );
    }

    if (stats.abandonedFocusSessions > 0) {
      final refreshSuffix = refresh.isNotEmpty
          ? ' and reset with $refresh on breaks'
          : ' and take a deliberate 5-minute screen-free break';
      adjustments.add(
        'You had ${stats.abandonedFocusSessions} early exit${stats.abandonedFocusSessions == 1 ? '' : 's'} this week — trim "$goalTitle" blocks to 20–25 minutes$refreshSuffix to boost your 00:00 completion rate.',
      );
    } else if (goal != null && goal.shortProgress < 100) {
      adjustments.add(
        'Push your short-term milestone for "$goalTitle" (${goal.shortProgress.round()}% done) over 100% by pairing 1 Practice session with 1 To-Do each active day.',
      );
    } else if (goal != null && goal.midProgress < 100) {
      adjustments.add(
        'Your short-term foundation is complete — channel next week\'s Practice sessions directly into your mid-term "$goalTitle" milestone (${goal.midProgress.round()}%).',
      );
    } else {
      adjustments.add(
        'Keep momentum steady on "$goalTitle" with at least one 25-minute Practice block on 4+ days next week.',
      );
    }

    if (reflection.isNotEmpty) {
      final snippet = reflection.length > 72
          ? '${reflection.substring(0, 69)}...'
          : reflection;
      adjustments.add(
        'Build directly on your Stage 4 note ("$snippet"): prep your workspace 2 minutes before pressing Start so friction stays near zero.',
      );
    } else if (stats.activeDaysThisWeek < 4) {
      adjustments.add(
        'Aim for ${math.min(stats.activeDaysThisWeek + 2, 5)} active days next week using a lightweight 15-minute minimum session on busy days to protect your streak.',
      );
    } else {
      adjustments.add(
        'Protect one lighter recovery day next week so your ${stats.activeDaysThisWeek}-day rhythm stays sustainable without burnout.',
      );
    }

    return adjustments;
  }

  /// Evaluates the Automated Weekend Review (unlocks/refreshes every Saturday & Sunday,
  /// shows latest completed snapshot + countdown badge during Mon–Fri).
  static WeekendReviewReport evaluateWeekendReview(
    FocusPathAppState appState, {
    DateTime? now,
    List<String>? aiAdjustmentsOverride,
  }) {
    final current = now ?? DateTime.now();
    final isWeekend = current.weekday == DateTime.saturday ||
        current.weekday == DateTime.sunday;
    final daysUntilWeekend =
        isWeekend ? 0 : (DateTime.saturday - current.weekday);

    final monday = DateTime(current.year, current.month, current.day)
        .subtract(Duration(days: current.weekday - 1));
    final weekKey = FocusPathAppState.formatDateKey(monday);
    final stats = computeWeeklyStats(appState, now: current);
    final goalTitle = appState.activeGoal?.title.trim().isNotEmpty == true
        ? appState.activeGoal!.title.trim()
        : 'Your FocusPath Goal';

    final cached = appState.weekendReviewSnapshot;
    if (!isWeekend &&
        cached != null &&
        (cached['weeklyRecap'] ?? '').toString().trim().isNotEmpty &&
        cached['goalAdjustments'] is List &&
        (cached['goalAdjustments'] as List).isNotEmpty) {
      return WeekendReviewReport(
        weekKey: (cached['weekKey'] ?? weekKey).toString(),
        isWeekendNow: false,
        daysUntilWeekend: daysUntilWeekend,
        isUsingCachedSnapshot: true,
        generatedAtLabel: (cached['generatedAt'] ?? 'Last weekend').toString(),
        goalTitle: (cached['goalTitle'] ?? goalTitle).toString(),
        weeklyRecap: cached['weeklyRecap'].toString(),
        optimalFocusWindow: (cached['optimalFocusWindow'] ??
                stats.peakReport.recommendation)
            .toString(),
        goalAdjustments: (cached['goalAdjustments'] as List)
            .map((e) => e.toString())
            .where((e) => e.trim().isNotEmpty)
            .toList(),
        stats: stats,
      );
    }

    final totalHours = (stats.totalFocusMinutes / 60.0);
    final timeSummary = stats.totalFocusMinutes >= 60
        ? '${totalHours.toStringAsFixed(1)} hrs (${stats.totalFocusMinutes} min)'
        : '${stats.totalFocusMinutes} min';

    final recap = stats.totalFocusMinutes == 0 &&
            stats.totalTasksAndPractices == 0
        ? 'You are at the start of a fresh week on "$goalTitle". Log your first Practice session or Focus Shield block to populate next weekend\'s automatic recap.'
        : 'This week you logged $timeSummary of focused work across ${stats.activeDaysThisWeek}/7 active days, completed ${stats.completedFocusSessions} Focus Shield session${stats.completedFocusSessions == 1 ? '' : 's'}'
            '${stats.abandonedFocusSessions > 0 ? ' (${stats.abandonedFocusSessions} ended early)' : ''}, and checked off ${stats.totalTasksAndPractices} task${stats.totalTasksAndPractices == 1 ? '' : 's'} & practice${stats.totalTasksAndPractices == 1 ? '' : 's'} toward "$goalTitle".';

    final adjustments = (aiAdjustmentsOverride != null &&
            aiAdjustmentsOverride.isNotEmpty)
        ? aiAdjustmentsOverride
        : buildDeterministicGoalAdjustments(appState: appState, stats: stats);

    return WeekendReviewReport(
      weekKey: weekKey,
      isWeekendNow: isWeekend,
      daysUntilWeekend: daysUntilWeekend,
      isUsingCachedSnapshot: false,
      generatedAtLabel: FocusPathAppState.formatDateKey(current),
      goalTitle: goalTitle,
      weeklyRecap: recap,
      optimalFocusWindow: stats.peakReport.recommendation,
      goalAdjustments: adjustments,
      stats: stats,
    );
  }
}
