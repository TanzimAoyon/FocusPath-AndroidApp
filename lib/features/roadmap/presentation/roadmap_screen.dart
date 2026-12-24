import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/roadmap_stage.dart';
import 'stage_lesson_screen.dart';
import 'widgets/roadmap_timeline.dart';

/// Full 7-stage Focus Roadmap screen mirroring `#view-roadmap` in `Frontend/index.html`.
class RoadmapScreen extends ConsumerWidget {
  const RoadmapScreen({
    super.key,
    this.onNavigateToTab,
  });

  final ValueChanged<int>? onNavigateToTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider);
    final appState = session.appState;
    final activeGoal = appState.activeGoal;
    final completed = appState.activeCompletedStages;
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: context.fp.canvas,
      appBar: AppBar(
        backgroundColor: context.fp.canvas,
        title: const Text('Focus Roadmap'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (appState.goals.length > 1) ...[
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: appState.goals.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final goal = appState.goals[index];
                  final isSelected = goal.id == activeGoal?.id;
                  return ChoiceChip(
                    selected: isSelected,
                    label: Text(
                      goal.title,
                      overflow: TextOverflow.ellipsis,
                    ),
                    onSelected: (_) => ref
                        .read(authControllerProvider.notifier)
                        .setActiveGoal(goal.id),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
          ],
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: FocusPathColors.paleSage,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.explore_outlined,
                        color: FocusPathColors.webDeepGreen,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            activeGoal != null
                                ? activeGoal.title
                                : 'The focus roadmap',
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Seven stages—from clarity to a routine you can sustain.',
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FocusPathBadge(label: '${completed.length}/7 done'),
                  ],
                ),
                const SizedBox(height: 14),
                FocusPathProgressBar(value: completed.length / 7.0),
                const SizedBox(height: 18),
                RoadmapTimeline(
                  activeGoal: activeGoal,
                  completedStages: completed,
                  onStageTap: (stage) {
                    if (!RoadmapStage.isUnlocked(stage.index, activeGoal)) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(stage.unlockRequirement)),
                      );
                      return;
                    }
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => StageLessonScreen(
                          stageIndex: stage.index,
                          onNavigateToTab: onNavigateToTab,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
