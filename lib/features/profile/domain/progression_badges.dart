import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../state/domain/app_state_model.dart';

/// Multi-tier progression levels inspired by Duolingo's tiered achievements.
enum BadgeTier {
  locked(0, 'Locked'),
  bronze(1, 'Bronze'),
  silver(2, 'Silver'),
  gold(3, 'Gold'),
  diamond(4, 'Diamond'),
  emerald(5, 'Emerald');

  const BadgeTier(this.rank, this.label);

  final int rank;
  final String label;

  bool get isUnlocked => this != BadgeTier.locked;
}

class ProgressionBadge {
  const ProgressionBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.currentValue,
    required this.unitLabel,
    required this.thresholds,
    required this.tier,
    required this.nextThreshold,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final int currentValue;
  final String unitLabel;
  final List<int> thresholds;
  final BadgeTier tier;
  final int? nextThreshold;

  bool get isUnlocked => tier.isUnlocked;
  bool get isMaxTier => nextThreshold == null;

  double get progressToNext {
    if (nextThreshold == null) return 1.0;
    final prevThreshold =
        tier.rank == 0 ? 0 : thresholds[(tier.rank - 1).clamp(0, thresholds.length - 1)];
    final span = math.max(1, nextThreshold! - prevThreshold);
    return ((currentValue - prevThreshold) / span).clamp(0.0, 1.0);
  }

  String get progressLabel {
    if (nextThreshold == null) {
      return '$currentValue $unitLabel · Max tier';
    }
    return '$currentValue / $nextThreshold $unitLabel';
  }
}

class PersonalRecordsSummary {
  const PersonalRecordsSummary({
    required this.bestStreak,
    required this.longestFocusMinutes,
    required this.totalFocusMinutes,
    required this.peakDayActivities,
    required this.verifiedFocusCompletions,
  });

  final int bestStreak;
  final int longestFocusMinutes;
  final int totalFocusMinutes;
  final int peakDayActivities;
  final int verifiedFocusCompletions;
}

class ProgressionTrophyReport {
  const ProgressionTrophyReport({
    required this.badges,
    required this.records,
  });

  final List<ProgressionBadge> badges;
  final PersonalRecordsSummary records;

  int get unlockedCount => badges.where((b) => b.isUnlocked).length;

  ProgressionBadge? badgeById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final badge in badges) {
      if (badge.id == id) return badge;
    }
    return null;
  }
}

/// Computes all tiered progression badges and personal records dynamically from
/// `FocusPathAppState` with zero Supabase schema modifications.
class ProgressionBadgeEvaluator {
  const ProgressionBadgeEvaluator._();

  static const _orderedTiers = [
    BadgeTier.bronze,
    BadgeTier.silver,
    BadgeTier.gold,
    BadgeTier.diamond,
    BadgeTier.emerald,
  ];

  static ProgressionBadge _buildBadge({
    required String id,
    required String title,
    required String description,
    required IconData icon,
    required int currentValue,
    required String unitLabel,
    required List<int> thresholds,
  }) {
    var tier = BadgeTier.locked;
    int? nextThreshold = thresholds.first;

    for (var i = 0; i < thresholds.length; i++) {
      if (currentValue >= thresholds[i]) {
        tier = _orderedTiers[i];
        nextThreshold = (i + 1 < thresholds.length) ? thresholds[i + 1] : null;
      } else {
        nextThreshold = thresholds[i];
        break;
      }
    }

    return ProgressionBadge(
      id: id,
      title: title,
      description: description,
      icon: icon,
      currentValue: currentValue,
      unitLabel: unitLabel,
      thresholds: thresholds,
      tier: tier,
      nextThreshold: nextThreshold,
    );
  }

  static bool _isAbandonedHistoryEntry(Map<String, dynamic> entry) {
    final type = (entry['type'] ?? '').toString().toLowerCase();
    return type == 'focus_abandoned' ||
        entry['abandoned'] == true ||
        entry['completed'] == false;
  }

  static ProgressionTrophyReport evaluate(FocusPathAppState state) {
    // 1. Iron Focus counts ONLY naturally completed 00:00 Focus Shield sessions
    //    (abandoned early exits never increment `focusSessions` and are excluded).
    final verifiedFocusCompletions = math.max(0, state.focusSessions);

    // 2. Task Crusher: completed To-Dos + completed Practice sessions.
    final completedTodos =
        state.todos.where((t) => t['done'] == true).length;
    final completedPractices =
        state.practices.where((p) => p['done'] == true).length;
    final totalCrushedTasks = completedTodos + completedPractices;

    // 3. Roadmap Explorer: completed roadmap stages across goals.
    var totalStagesCompleted = state.activeCompletedStages.length;
    if (state.goals.isNotEmpty) {
      totalStagesCompleted = state.goals.fold<int>(
        0,
        (sum, g) => sum + g.completedStages.length,
      );
    }

    // 4. Habit Awards: logged active days + daily habit check-ins.
    final checkedHabits =
        state.habits.values.where((checked) => checked).length;
    final habitScore = state.activeDays.toSet().length + checkedHabits;

    // 5. Personal Records (strictly excluding abandoned/incomplete entries).
    var longestFocusMinutes = 0;
    var totalFocusMinutes = 0;
    final countByDay = <String, int>{};

    for (final entry in state.history) {
      if (_isAbandonedHistoryEntry(entry)) continue;
      final date = (entry['date'] ?? '').toString();
      if (date.isNotEmpty) {
        countByDay[date] = (countByDay[date] ?? 0) + 1;
      }
      final mins = int.tryParse('${entry['minutes'] ?? 0}') ?? 0;
      if (mins > 0) {
        totalFocusMinutes += mins;
        if (mins > longestFocusMinutes) {
          longestFocusMinutes = mins;
        }
      }
    }

    final peakDayActivities = countByDay.values.isEmpty
        ? 0
        : countByDay.values.reduce(math.max);

    final badges = <ProgressionBadge>[
      _buildBadge(
        id: 'streak_flame',
        title: 'Streak Flame',
        description: 'Build an unbroken daily momentum streak.',
        icon: Icons.local_fire_department_rounded,
        currentValue: state.streak,
        unitLabel: 'days',
        thresholds: const [3, 7, 14, 30, 60],
      ),
      _buildBadge(
        id: 'xp_olympian',
        title: 'XP Olympian',
        description: 'Earn XP from tasks, practice, roadmap stages, and focus blocks.',
        icon: Icons.star_rounded,
        currentValue: state.xp,
        unitLabel: 'XP',
        thresholds: const [100, 350, 1000, 2500, 5000],
      ),
      _buildBadge(
        id: 'iron_focus',
        title: 'Iron Focus',
        description:
            'Complete Focus Shield countdowns all the way to 00:00 without abandoning early.',
        icon: Icons.shield_rounded,
        currentValue: verifiedFocusCompletions,
        unitLabel: 'blocks',
        thresholds: const [1, 5, 15, 35, 75],
      ),
      _buildBadge(
        id: 'task_crusher',
        title: 'Task Crusher',
        description: 'Check off personal tasks, AI steps, and practice drills.',
        icon: Icons.task_alt_rounded,
        currentValue: totalCrushedTasks,
        unitLabel: 'done',
        thresholds: const [3, 10, 25, 60, 120],
      ),
      _buildBadge(
        id: 'roadmap_explorer',
        title: 'Roadmap Explorer',
        description: 'Unlock and finish sequential stages across your goal roadmaps.',
        icon: Icons.explore_rounded,
        currentValue: totalStagesCompleted,
        unitLabel: 'stages',
        thresholds: const [2, 4, 6, 7, 14],
      ),
      _buildBadge(
        id: 'habit_awards',
        title: 'Habit Awards',
        description: 'Show up consistently with daily check-ins and healthy focus habits.',
        icon: Icons.eco_rounded,
        currentValue: habitScore,
        unitLabel: 'check-ins',
        thresholds: const [3, 7, 14, 30, 60],
      ),
    ];

    final records = PersonalRecordsSummary(
      bestStreak: math.max(state.streak, state.activeDays.isNotEmpty ? 1 : 0),
      longestFocusMinutes: longestFocusMinutes,
      totalFocusMinutes: totalFocusMinutes,
      peakDayActivities: peakDayActivities,
      verifiedFocusCompletions: verifiedFocusCompletions,
    );

    return ProgressionTrophyReport(badges: badges, records: records);
  }
}
