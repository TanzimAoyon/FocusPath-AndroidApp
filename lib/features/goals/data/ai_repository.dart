import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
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
}
