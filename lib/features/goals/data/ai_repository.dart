import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../coaching/domain/focus_coaching_engine.dart';
import '../../state/domain/app_state_model.dart';

/// Calls FocusPath's Vercel-hosted Gemini AI endpoints so `GEMINI_API_KEY`
/// stays strictly server-side:
/// - `POST /api/ai/roadmap`
/// - `POST /api/ai/milestone-actions`
class AiRepository {
  const AiRepository({required this.apiClient});

  final ApiClient apiClient;

  Future<GoalRoadmapData> generateRoadmap({
    required String title,
    String why = '',
  }) async {
    final response = await apiClient.post(
      AppConfig.aiRoadmap,
      data: {
        'title': title.trim(),
        'why': why.trim(),
      },
    );

    if (response is! Map<String, dynamic>) {
      throw const ApiException('AI roadmap service returned an invalid response.');
    }

    final roadmap = GoalRoadmapData.fromJson(response);
    if (!roadmap.hasGeneratedContent) {
      throw const ApiException(
        'AI roadmap response was missing milestone details.',
      );
    }
    return roadmap;
  }

  Future<MilestoneSuggestionSet> generateMilestoneActions({
    required String goalTitle,
    String goalWhy = '',
    required String milestoneType,
    required String milestoneTitle,
    required String milestoneDescription,
    required double progress,
  }) async {
    final response = await apiClient.post(
      AppConfig.aiMilestoneActions,
      data: {
        'goalTitle': goalTitle.trim(),
        'goalWhy': goalWhy.trim(),
        'milestoneType': milestoneType,
        'milestoneTitle': milestoneTitle.trim(),
        'milestoneDescription': milestoneDescription.trim(),
        'progress': progress.clamp(0, 100).round(),
      },
    );

    if (response is! Map<String, dynamic>) {
      throw const ApiException('AI suggestions returned an invalid format.');
    }

    List<MilestoneActionSuggestion> normalize(dynamic raw, String kind) {
      if (raw is! List) return const [];
      const allowedDurations = [10, 15, 25, 40, 50, 60, 90];
      final results = <MilestoneActionSuggestion>[];
      for (final item in raw) {
        if (item is! Map<String, dynamic>) continue;
        final title = (item['title'] ?? '').toString().trim();
        final rawDesc = kind == 'task'
            ? (item['details'] ?? item['description'] ?? item['plan'] ?? '')
            : (item['plan'] ?? item['description'] ?? item['details'] ?? '');
        final description = rawDesc.toString().trim();
        if (title.isEmpty || description.isEmpty) continue;

        final rawPriority = (item['priority'] ?? 'medium').toString().toLowerCase();
        final priority = const ['high', 'medium', 'low'].contains(rawPriority)
            ? rawPriority
            : 'medium';

        final rawDuration = (item['duration'] as num?)?.toInt() ?? 25;
        final duration =
            allowedDurations.contains(rawDuration) ? rawDuration : 25;

        results.add(
          MilestoneActionSuggestion(
            title: title,
            description: description,
            priority: priority,
            duration: duration,
          ),
        );
        if (results.length == 2) break;
      }
      return results;
    }

    final tasks = normalize(response['tasks'], 'task');
    final practices = normalize(response['practices'], 'practice');
    if (tasks.isEmpty && practices.isEmpty) {
      throw const ApiException(
        'AI response did not include actionable suggestions. Try again.',
      );
    }

    return MilestoneSuggestionSet(tasks: tasks, practices: practices);
  }

  /// Generates a personalized AI Break Rule using Stage 4 reflection,
  /// focus/abandonment history, and saved refresh activity.
  /// Uses our existing Vercel `/api/ai/milestone-actions` endpoint when online
  /// and falls back cleanly to a smart deterministic rule offline or in Guest Mode.
  Future<String> generateBreakRule({
    required FocusPathAppState appState,
    required bool allowNetwork,
  }) async {
    final peak = FocusCoachingEngine.analyzePeakFocusWindow(appState);
    final fallback = FocusCoachingEngine.buildDeterministicBreakRule(
      appState: appState,
      peakReport: peak,
    );
    if (!allowNetwork) return fallback;

    final goalTitle = appState.activeGoal?.title.trim().isNotEmpty == true
        ? appState.activeGoal!.title.trim()
        : 'Deep Focus Routine';
    final reflection = appState.stage4Reflection.trim();
    final refresh = appState.refreshActivity.trim();
    final abandonedCount = appState.history
        .where((h) => h['type'] == 'focus_abandoned' || h['abandoned'] == true)
        .length;

    final contextDesc = [
      'Design a sustainable break rule for studying/working.',
      if (reflection.isNotEmpty) 'Stage 4 reflection: $reflection.',
      if (refresh.isNotEmpty) 'Preferred recharge activity: $refresh.',
      'Completed focus sessions: ${appState.focusSessions}, early exits: $abandonedCount.',
      if (peak.peakWindow != null)
        'Peak focus window: ${peak.peakWindow!.label} (${peak.peakWindow!.highPrioritySlot}).',
    ].join(' ');

    try {
      final result = await generateMilestoneActions(
        goalTitle: goalTitle,
        goalWhy: 'Protect energy and recover cleanly between time blocks',
        milestoneType: 'short',
        milestoneTitle: 'Personalized Break & Energy Rule',
        milestoneDescription: contextDesc,
        progress: 50,
      );
      final combined = [
        if (result.practices.isNotEmpty) result.practices.first.description,
        if (result.tasks.isNotEmpty) result.tasks.first.description,
      ].where((s) => s.trim().isNotEmpty).join(' ');
      if (combined.length >= 24) {
        final suffix = refresh.isNotEmpty &&
                !combined.toLowerCase().contains(refresh.toLowerCase())
            ? ' Recharge with "$refresh" during breaks.'
            : '';
        return '$combined$suffix';
      }
    } catch (_) {
      // Offline or transient API error -> use smart local coaching rule.
    }
    return fallback;
  }

  /// Generates goal-specific actionable adjustments for the Automated Weekend Review,
  /// backed by `/api/ai/milestone-actions` online with a deterministic offline fallback.
  Future<List<String>> generateWeekendGoalAdjustments({
    required FocusPathAppState appState,
    required WeeklyFocusStats stats,
    required bool allowNetwork,
  }) async {
    final fallback = FocusCoachingEngine.buildDeterministicGoalAdjustments(
      appState: appState,
      stats: stats,
    );
    if (!allowNetwork) return fallback;

    final goal = appState.activeGoal;
    final goalTitle = goal?.title.trim().isNotEmpty == true
        ? goal!.title.trim()
        : 'Primary Learning Goal';
    final reflection = appState.stage4Reflection.trim();
    final peak = stats.peakReport.peakWindow;

    final contextDesc = [
      'Weekly focus minutes: ${stats.totalFocusMinutes}, completed Focus Shield sessions: ${stats.completedFocusSessions}, abandoned: ${stats.abandonedFocusSessions}, active days: ${stats.activeDaysThisWeek}/7.',
      if (peak != null)
        'Best focus window: ${peak.label} (${peak.highPrioritySlot}).',
      if (reflection.isNotEmpty) 'Stage 4 reflection: $reflection.',
      'Give concrete next-week goal adjustments for "$goalTitle".',
    ].join(' ');

    try {
      final result = await generateMilestoneActions(
        goalTitle: goalTitle,
        goalWhy: goal?.why ?? '',
        milestoneType: (goal?.isMidUnlocked ?? false) ? 'mid' : 'short',
        milestoneTitle: 'Weekly Review Adjustments for $goalTitle',
        milestoneDescription: contextDesc,
        progress: goal?.shortProgress ?? 50,
      );
      final aiLines = <String>[
        for (final t in result.tasks) '${t.title}: ${t.description}',
        for (final p in result.practices) '${p.title}: ${p.description}',
      ];
      if (aiLines.length >= 2) {
        return aiLines.take(3).toList();
      }
    } catch (_) {
      // Fall back cleanly to deterministic goal-specific adjustments.
    }
    return fallback;
  }
}
