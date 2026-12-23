import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../domain/roadmap_stage.dart';

/// Interactive FocusPath Stage Mission screen mirroring `#view-lesson`
/// in `Frontend/index.html` and `renderLesson()` in `Frontend/app.js`.
class StageLessonScreen extends ConsumerStatefulWidget {
  const StageLessonScreen({
    super.key,
    required this.stageIndex,
  });

  final int stageIndex;

  @override
  ConsumerState<StageLessonScreen> createState() => _StageLessonScreenState();
}

class _StageLessonScreenState extends ConsumerState<StageLessonScreen> {
  late final TextEditingController _reflectionController;
  final _quickGoalTitleController = TextEditingController();
  final _quickGoalWhyController = TextEditingController();
  bool _savingQuickGoal = false;

  RoadmapStage get _stage => RoadmapStage.all[widget.stageIndex];

  @override
  void initState() {
    super.initState();
    final initialNote =
        ref.read(authControllerProvider).appState.stageNotes['${widget.stageIndex}'] ??
            '';
    _reflectionController = TextEditingController(text: initialNote);
  }

  @override
  void dispose() {
    _reflectionController.dispose();
    _quickGoalTitleController.dispose();
    _quickGoalWhyController.dispose();
    super.dispose();
  }

  Future<void> _saveQuickGoal() async {
    final title = _quickGoalTitleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Write a goal name first.')),
      );
      return;
    }
    setState(() => _savingQuickGoal = true);
    await ref.read(authControllerProvider.notifier).createGoal(
          title: title,
          why: _quickGoalWhyController.text.trim(),
        );
    if (!mounted) return;
    _quickGoalTitleController.clear();
    _quickGoalWhyController.clear();
    setState(() => _savingQuickGoal = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Goal saved to your Goals tracker. Generating AI roadmap…'),
      ),
    );
  }

  Future<void> _completeStage() async {
    final nextStage = await ref
        .read(authControllerProvider.notifier)
        .completeRoadmapStage(widget.stageIndex);

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Stage complete! +20 XP earned.')),
    );

    if (nextStage != null) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final theme = Theme.of(dialogContext);
          return Dialog(
            backgroundColor: FocusPathColors.cardSurface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: const BorderSide(color: FocusPathColors.borderLine),
            ),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'ACHIEVEMENT UNLOCKED',
                    style: theme.textTheme.labelSmall?.copyWith(
                      letterSpacing: 1.5,
                      color: FocusPathColors.webDeepGreen,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: FocusPathColors.streakBackground,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: FocusPathColors.streakBorder,
                        width: 2,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.emoji_events_rounded,
                      size: 34,
                      color: FocusPathColors.streakForeground,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Next stage ready',
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    nextStage.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: FocusPathColors.webDeepGreen,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    nextStage.description,
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  FocusPathButton(
                    label: 'OK, let’s go',
                    icon: Icons.arrow_forward_rounded,
                    expand: true,
                    onPressed: () => Navigator.of(dialogContext).pop(),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider);
    final appState = session.appState;
    final activeGoal = appState.activeGoal;
    final completed = appState.activeCompletedStages;
    final isCompleted = completed.contains(widget.stageIndex);
    final isUnlocked = RoadmapStage.isUnlocked(widget.stageIndex, activeGoal);
    final theme = Theme.of(context);

    final checkedStepsCount = [
      for (var i = 0; i < _stage.steps.length; i++)
        if (appState.stepChecks['${widget.stageIndex}-$i'] == true) i,
    ].length;

    return Scaffold(
      backgroundColor: FocusPathColors.creamBackground,
      appBar: AppBar(
        backgroundColor: FocusPathColors.creamBackground,
        title: Text('Stage ${widget.stageIndex + 1} of 7'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          FocusPathHeroBanner(
            eyebrow:
                'STAGE ${widget.stageIndex + 1} OF 7 · ${_stage.durationLabel}',
            title: _stage.title,
            description: _stage.intro,
            icon: _stage.icon,
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Your mini-mission',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    FocusPathBadge(
                      label: '$checkedStepsCount/${_stage.steps.length} checked',
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < _stage.steps.length; i++) ...[
                  _MissionStepTile(
                    title: _stage.steps[i].title,
                    description: _stage.steps[i].description,
                    checked:
                        appState.stepChecks['${widget.stageIndex}-$i'] == true,
                    onChanged: (value) => ref
                        .read(authControllerProvider.notifier)
                        .toggleStageStepCheck(widget.stageIndex, i, value),
                  ),
                  if (i < _stage.steps.length - 1) const SizedBox(height: 10),
                ],
              ],
            ),
          ),
          if (widget.stageIndex == 0) ...[
            const SizedBox(height: 16),
            FocusPathCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.explore_outlined,
                        color: FocusPathColors.webDeepGreen,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Define your goal',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Save a real goal and why it matters. FocusPath will build an AI 3-horizon roadmap for it.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _quickGoalTitleController,
                    maxLength: 120,
                    decoration: const InputDecoration(
                      labelText: 'My goal',
                      hintText: 'What do I genuinely want to achieve?',
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _quickGoalWhyController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Why it matters',
                      hintText:
                          'Connect it to your values, strengths, and real desire.',
                    ),
                  ),
                  const SizedBox(height: 14),
                  FocusPathButton(
                    label: 'Save to Goals tracker',
                    icon: Icons.add_task_rounded,
                    isLoading: _savingQuickGoal,
                    onPressed: _saveQuickGoal,
                  ),
                ],
              ),
            ),
          ] else if (widget.stageIndex == 1 && activeGoal != null) ...[
            const SizedBox(height: 16),
            FocusPathCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.track_changes_rounded,
                        color: FocusPathColors.webDeepGreen,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Three horizons for "${activeGoal.title}"',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _CompactHorizonRow(
                    label: 'Short-term',
                    text: activeGoal.shortMilestone,
                    progress: activeGoal.shortProgress,
                    locked: false,
                  ),
                  const SizedBox(height: 10),
                  _CompactHorizonRow(
                    label: 'Mid-term',
                    text: activeGoal.midMilestone,
                    progress: activeGoal.midProgress,
                    locked: !activeGoal.isMidUnlocked,
                  ),
                  const SizedBox(height: 10),
                  _CompactHorizonRow(
                    label: 'Long-term',
                    text: activeGoal.longMilestone,
                    progress: activeGoal.longProgress,
                    locked: !activeGoal.isLongUnlocked,
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Quick reflection (optional)',
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _reflectionController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: _stage.reflectionPrompt,
                  ),
                  onChanged: (value) => ref
                      .read(authControllerProvider.notifier)
                      .saveStageNote(widget.stageIndex, value),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    FocusPathButton(
                      label: 'Back to path',
                      icon: Icons.arrow_back_rounded,
                      variant: FocusPathButtonVariant.ghost,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FocusPathButton(
                        label: isCompleted
                            ? 'Stage completed'
                            : 'Complete stage (+20 XP)',
                        icon: isCompleted
                            ? Icons.check_circle_rounded
                            : Icons.check_rounded,
                        expand: true,
                        onPressed:
                            (isCompleted || !isUnlocked) ? null : _completeStage,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SideTipCard(
            icon: Icons.lightbulb_outline_rounded,
            title: 'Keep it small',
            body:
                'You don’t need to solve everything today. Take the next clear action, then adjust.',
          ),
          const SizedBox(height: 10),
          _SideTipCard(
            icon: Icons.eco_outlined,
            title: 'A flexible streak',
            body:
                'Rest days are allowed. Consistency is about returning calmly, not being perfect.',
          ),
        ],
      ),
    );
  }
}

class _MissionStepTile extends StatelessWidget {
  const _MissionStepTile({
    required this.title,
    required this.description,
    required this.checked,
    required this.onChanged,
  });

  final String title;
  final String description;
  final bool checked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => onChanged(!checked),
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: checked
              ? FocusPathColors.readonlySurface
              : FocusPathColors.cardSurface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: checked
                ? FocusPathColors.freshLeafGreen
                : FocusPathColors.borderLine,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 24,
              height: 24,
              margin: const EdgeInsets.only(top: 1),
              decoration: BoxDecoration(
                color: checked
                    ? FocusPathColors.freshLeafGreen
                    : FocusPathColors.cardSurface,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: checked
                      ? FocusPathColors.freshLeafGreen
                      : const Color(0xFFC7D7C3),
                  width: 2,
                ),
              ),
              alignment: Alignment.center,
              child: checked
                  ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: FocusPathColors.ink,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: FocusPathColors.mutedInk,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CompactHorizonRow extends StatelessWidget {
  const _CompactHorizonRow({
    required this.label,
    required this.text,
    required this.progress,
    required this.locked,
  });

  final String label;
  final String text;
  final double progress;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: locked ? 0.68 : 1.0,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: FocusPathColors.horizonSurface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: FocusPathColors.borderLine),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  label,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                ),
                const Spacer(),
                if (locked)
                  const Icon(
                    Icons.lock_outline_rounded,
                    size: 14,
                    color: FocusPathColors.mutedInk,
                  )
                else
                  Text(
                    '${progress.round()}%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: FocusPathColors.webDeepGreen,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: FocusPathColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            FocusPathProgressBar(value: progress / 100, height: 8),
          ],
        ),
      ),
    );
  }
}

class _SideTipCard extends StatelessWidget {
  const _SideTipCard({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: FocusPathColors.subtleSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FocusPathColors.borderLine),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: FocusPathColors.webDeepGreen),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: FocusPathColors.mutedInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
