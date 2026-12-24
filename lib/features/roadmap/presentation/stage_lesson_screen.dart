import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../coaching/domain/focus_coaching_engine.dart';
import '../../daily/presentation/daily_plan_screen.dart';
import '../../focus_shield/presentation/focus_shield_screen.dart';
import '../../practice/presentation/practice_screen.dart';
import '../../state/domain/app_state_model.dart';
import '../../todos/presentation/todos_screen.dart';
import '../domain/roadmap_stage.dart';

/// Action-driven FocusPath Stage screen for all 7 Roadmap stages.
///
/// Key UX principles:
/// - ZERO manual checkboxes anywhere on Stages 1–7.
/// - Stage 4 (index 3): strict 3-step sequential auto-unlock progression
///   (2 Practices -> 4 To-Dos -> Time Block Method + 1 natural Focus Shield 00:00)
///   followed by unlocked Quick Reflection feeding Stage 5 AI coaching.
/// - Protect Your Energy (index 5): AI Break Rule, Peak Focus Window analysis,
///   and "What refreshes you & helps you refocus?" (`refreshActivity`) prompt.
/// - Review & Improve (index 6): automated Weekend Review with Weekly Recap,
///   Optimal High-Priority Focus Window, and Goal-Specific Adjustments
///   (zero checkboxes and zero manual typing boxes).
class StageLessonScreen extends ConsumerStatefulWidget {
  const StageLessonScreen({
    super.key,
    required this.stageIndex,
    this.onNavigateToTab,
    this.nowOverride,
  });

  final int stageIndex;
  final ValueChanged<int>? onNavigateToTab;
  final DateTime? nowOverride;

  @override
  ConsumerState<StageLessonScreen> createState() => _StageLessonScreenState();
}

class _StageLessonScreenState extends ConsumerState<StageLessonScreen> {
  late final TextEditingController _reflectionController;
  late final TextEditingController _refreshActivityController;
  final _quickGoalTitleController = TextEditingController();
  final _quickGoalWhyController = TextEditingController();

  bool _savingQuickGoal = false;
  bool _generatingBreakRule = false;
  bool _refreshingWeekendReview = false;
  WeekendReviewReport? _weekendReviewOverride;

  RoadmapStage get _stage => RoadmapStage.all[widget.stageIndex];
  DateTime _now() => widget.nowOverride ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    final appState = ref.read(authControllerProvider).appState;
    final initialNote = widget.stageIndex == 3
        ? appState.stage4Reflection
        : (appState.stageNotes['${widget.stageIndex}'] ?? '');
    _reflectionController = TextEditingController(text: initialNote);
    _refreshActivityController =
        TextEditingController(text: appState.refreshActivity);

    if (widget.stageIndex == 6) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final report = FocusCoachingEngine.evaluateWeekendReview(
          ref.read(authControllerProvider).appState,
          now: _now(),
        );
        final cachedWeek = ref
            .read(authControllerProvider)
            .appState
            .weekendReviewSnapshot?['weekKey']
            ?.toString();
        if (report.isWeekendNow && cachedWeek != report.weekKey) {
          unawaited(_refreshWeekendReview(force: true));
        }
      });
    }
  }

  @override
  void dispose() {
    _reflectionController.dispose();
    _refreshActivityController.dispose();
    _quickGoalTitleController.dispose();
    _quickGoalWhyController.dispose();
    super.dispose();
  }

  void _jumpToPractice() {
    if (widget.onNavigateToTab != null) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      widget.onNavigateToTab!(3);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('Practice')),
          body: const SafeArea(top: false, child: PracticeScreen()),
        ),
      ),
    );
  }

  void _jumpToTodos() {
    if (widget.onNavigateToTab != null) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      widget.onNavigateToTab!(2);
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('To-Do')),
          body: const SafeArea(top: false, child: TodosScreen()),
        ),
      ),
    );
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

  Future<void> _saveStage4Reflection() async {
    final text = _reflectionController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Write a brief reflection first.')),
      );
      return;
    }
    await ref
        .read(authControllerProvider.notifier)
        .saveStage4Reflection(text);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Reflection saved! Protect Your Energy AI coaching will adapt to it.',
        ),
      ),
    );
  }

  Future<void> _saveRefreshActivity(String value) async {
    final trimmed = value.trim();
    if (_refreshActivityController.text != trimmed) {
      _refreshActivityController.text = trimmed;
    }
    await ref
        .read(authControllerProvider.notifier)
        .saveRefreshActivity(trimmed);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          trimmed.isNotEmpty
              ? 'Saved "$trimmed" for Focus Shield break & refocus coaching.'
              : 'Refresh activity cleared.',
        ),
      ),
    );
  }

  Future<void> _generateBreakRule() async {
    if (_generatingBreakRule) return;
    setState(() => _generatingBreakRule = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .generateAndSaveAiBreakRule();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Personalized AI break rule updated.')),
      );
    } finally {
      if (mounted) {
        setState(() => _generatingBreakRule = false);
      }
    }
  }

  Future<void> _refreshWeekendReview({bool force = false}) async {
    if (_refreshingWeekendReview) return;
    setState(() => _refreshingWeekendReview = true);
    try {
      final report = await ref
          .read(authControllerProvider.notifier)
          .refreshWeekendReview(now: _now(), forceRefresh: force);
      if (!mounted) return;
      setState(() => _weekendReviewOverride = report);
    } finally {
      if (mounted) {
        setState(() => _refreshingWeekendReview = false);
      }
    }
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
      final fp = context.fp;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          final theme = Theme.of(dialogContext);
          return Dialog(
            backgroundColor: fp.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
              side: BorderSide(color: fp.border),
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
                      color: fp.accentGreen,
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
                      color: fp.accentGreen,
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
                    label: 'Continue',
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
    final fp = context.fp;

    final stage4Progress = widget.stageIndex == 3
        ? Stage4AutoProgress.fromAppState(appState)
        : null;
    final canCompleteStage = !isCompleted &&
        isUnlocked &&
        (stage4Progress == null || stage4Progress.reflectionUnlocked);

    return Scaffold(
      backgroundColor: fp.canvas,
      appBar: AppBar(
        backgroundColor: fp.canvas,
        title: Text('Stage ${widget.stageIndex + 1} of 7'),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16,
          8,
          16,
          32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          FocusPathHeroBanner(
            eyebrow:
                'STAGE ${widget.stageIndex + 1} OF 7 · ${_stage.durationLabel}',
            title: _stage.title,
            description: _stage.intro,
            icon: _stage.icon,
          ),
          const SizedBox(height: 16),

          // Stage-specific body (Zero manual checkboxes across all 7 stages)
          if (widget.stageIndex == 3)
            _buildStage4AutoProgression(context, appState, stage4Progress!)
          else if (widget.stageIndex == 5)
            _buildProtectYourEnergyModules(context, appState)
          else if (widget.stageIndex == 6)
            _buildWeekendReviewAndImprove(context, appState)
          else
            _buildActionGuideSteps(context, appState, activeGoal),

          // Stage 1 quick goal creator
          if (widget.stageIndex == 0) ...[
            const SizedBox(height: 16),
            _buildStage1GoalCreator(context, activeGoal),
          ],

          // Stage 2 highlighted 3 horizons
          if (widget.stageIndex == 1 && activeGoal != null) ...[
            const SizedBox(height: 16),
            _buildStage2Horizons(context, activeGoal),
          ],

          // Stage 3 / Stage 5 quick action shortcuts
          if (widget.stageIndex == 2 || widget.stageIndex == 4) ...[
            const SizedBox(height: 16),
            _buildStageShortcutCard(context, appState),
          ],

          const SizedBox(height: 16),
          _buildStageFooterCard(
            context,
            isCompleted: isCompleted,
            canComplete: canCompleteStage,
            stage4Progress: stage4Progress,
          ),

          if (widget.stageIndex != 6) ...[
            const SizedBox(height: 16),
            const _SideTipCard(
              icon: Icons.lightbulb_outline_rounded,
              title: 'Action builds clarity',
              body:
                  'Progress updates automatically as you complete real practice sessions, tasks, and focus blocks.',
            ),
            const SizedBox(height: 10),
            const _SideTipCard(
              icon: Icons.eco_outlined,
              title: 'A flexible streak',
              body:
                  'Rest days are allowed. Consistency is about returning calmly, not being perfect.',
            ),
          ],
        ],
      ),
    );
  }

  /// Guided action cards for general stages (0, 1, 2, 4) — ZERO checkboxes.
  Widget _buildActionGuideSteps(
    BuildContext context,
    FocusPathAppState appState,
    GoalSummary? activeGoal,
  ) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return FocusPathCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Guided focus blueprint',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              FocusPathBadge(
                label: '${_stage.steps.length} focus principles',
                icon: Icons.auto_awesome_outlined,
              ),
            ],
          ),
          const SizedBox(height: 14),
          for (var i = 0; i < _stage.steps.length; i++) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: fp.subtleSurface,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(color: fp.border),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: FocusPathColors.paleSage,
                      borderRadius: BorderRadius.circular(9),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${i + 1}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w900,
                        color: FocusPathColors.webDeepGreen,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _stage.steps[i].title,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: fp.ink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _stage.steps[i].description,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: fp.mutedInk,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (i < _stage.steps.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  /// Stage 4 of 7 ("Build a focus routine"):
  /// Strict 3-step sequential auto-unlock progression + Time Block Method intro + gated Quick Reflection.
  Widget _buildStage4AutoProgression(
    BuildContext context,
    FocusPathAppState appState,
    Stage4AutoProgress progress,
  ) {
    final theme = Theme.of(context);
    final fp = context.fp;
    final goalTitle = appState.activeGoal?.title.trim().isNotEmpty == true
        ? appState.activeGoal!.title.trim()
        : 'First Time Block Session';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FocusPathCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.bolt_rounded,
                    size: 20,
                    color: fp.accentGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Automatic 3-Step Focus Routine',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  FocusPathBadge(
                    label: '${progress.completedStepCount}/3 auto-done',
                    icon: Icons.auto_graph_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Each step unlocks automatically from your real sessions—no manual tick-offs.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 14),

              // Step 1: Complete 2 Practice sessions
              _AutoProgressStepCard(
                stepNumber: 1,
                title: 'Complete 2 Practice sessions',
                subtitle:
                    'Build real skill reps first so your routine starts with deliberate practice.',
                progressLabel:
                    '${progress.practiceProgress}/${Stage4AutoProgress.practiceTarget}',
                progressValue:
                    progress.practiceProgress / Stage4AutoProgress.practiceTarget,
                unlocked: progress.step1Unlocked,
                completed: progress.step1Done,
                actionLabel: 'Go to Practice',
                actionIcon: Icons.school_outlined,
                onAction: _jumpToPractice,
              ),
              const SizedBox(height: 12),

              // Step 2: Complete 4 To-Dos (unlocks after Step 1)
              _AutoProgressStepCard(
                stepNumber: 2,
                title: 'Complete 4 To-Dos',
                subtitle: progress.step2Unlocked
                    ? 'Turn momentum into execution by finishing 4 real tasks.'
                    : 'Unlocks automatically after completing 2 Practice sessions.',
                progressLabel:
                    '${progress.todoProgress}/${Stage4AutoProgress.todoTarget}',
                progressValue:
                    progress.todoProgress / Stage4AutoProgress.todoTarget,
                unlocked: progress.step2Unlocked,
                completed: progress.step2Done,
                actionLabel: 'Go to To-Dos',
                actionIcon: Icons.checklist_rounded,
                onAction: progress.step2Unlocked ? _jumpToTodos : null,
              ),
              const SizedBox(height: 12),

              // Step 3: Time Block Method intro + Focus Shield timer (unlocks after Step 2)
              _AutoProgressStepCard(
                stepNumber: 3,
                title: 'Complete 1 Focus Timer block (00:00)',
                subtitle: progress.step3Unlocked
                    ? 'Experience uninterrupted deep work with Focus Shield.'
                    : 'Unlocks automatically after completing 4 To-Dos.',
                progressLabel:
                    '${progress.focusProgress}/${Stage4AutoProgress.focusTarget}',
                progressValue:
                    progress.focusProgress / Stage4AutoProgress.focusTarget,
                unlocked: progress.step3Unlocked,
                completed: progress.step3Done,
                actionLabel: 'Launch Focus Timer',
                actionIcon: Icons.shield_outlined,
                onAction: progress.step3Unlocked
                    ? () => launchFocusShield(
                          context,
                          taskTitle: goalTitle,
                          durationMinutes: appState.minutesTarget.clamp(10, 90),
                        )
                    : null,
                extraContent: progress.step3Unlocked
                    ? Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: fp.isDark
                              ? const Color(0xFF172C22)
                              : const Color(0xFFF3FAF4),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: FocusPathColors.freshLeafGreen
                                .withValues(alpha: 0.45),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.timer_outlined,
                                  size: 16,
                                  color: fp.accentGreen,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'THE TIME BLOCK METHOD',
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.8,
                                      color: fp.accentGreen,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Multitasking drains attention through constant context switching. A Time Block dedicates one fixed window (e.g., 25 min) to a single task inside Focus Shield—finish all the way to 00:00 to lock in deep work.',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: fp.ink,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      )
                    : null,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Quick Reflection (Strictly locked until all 3 steps are auto-completed)
        FocusPathCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    progress.reflectionUnlocked
                        ? Icons.auto_awesome_rounded
                        : Icons.lock_outline_rounded,
                    size: 19,
                    color: progress.reflectionUnlocked
                        ? fp.accentGreen
                        : fp.mutedInk,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Quick Reflection',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  FocusPathBadge(
                    label: progress.reflectionUnlocked ? 'Unlocked' : 'Locked',
                    icon: progress.reflectionUnlocked
                        ? Icons.lock_open_rounded
                        : Icons.lock_outline_rounded,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (!progress.reflectionUnlocked)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: fp.subtleSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: fp.border),
                  ),
                  child: Text(
                    'Complete all 3 automatic steps above (2 Practices → 4 To-Dos → 1 Focus Timer block) to unlock your Quick Reflection. Your note directly personalizes Protect Your Energy AI coaching.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: fp.mutedInk,
                      height: 1.45,
                    ),
                  ),
                )
              else ...[
                Text(
                  'How did your focused blocks feel? Mention what energized or distracted you—Protect Your Energy AI will adapt your break rules to it.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reflectionController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'How did your focus routine feel?',
                    hintText:
                        'e.g. Mornings felt sharp, but after 30 min my phone tempted me…',
                  ),
                ),
                const SizedBox(height: 12),
                FocusPathButton(
                  label: 'Save reflection for AI coaching',
                  icon: Icons.check_rounded,
                  onPressed: _saveStage4Reflection,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Protect Your Energy (index 5):
  /// 1. AI-Based Break Rule (fed by Stage 4 reflection + focus/abandon history)
  /// 2. Peak Focus Window Analysis (Morning/Afternoon/Evening/Night)
  /// 3. "What refreshes you & helps you refocus?" prompt persisted as `refreshActivity`
  /// ZERO checkboxes.
  Widget _buildProtectYourEnergyModules(
    BuildContext context,
    FocusPathAppState appState,
  ) {
    final theme = Theme.of(context);
    final fp = context.fp;
    final peakReport = FocusCoachingEngine.analyzePeakFocusWindow(appState);
    final breakRule = appState.aiBreakRule.isNotEmpty
        ? appState.aiBreakRule
        : FocusCoachingEngine.buildDeterministicBreakRule(
            appState: appState,
            peakReport: peakReport,
          );
    final savedRefresh = appState.refreshActivity;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Module 1: AI-Based Break Rule
        FocusPathCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 20,
                    color: fp.accentGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'AI-Based Break Rule',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  FocusPathBadge(
                    label: appState.stage4Reflection.isNotEmpty
                        ? 'Reflection synced'
                        : 'Adaptive',
                    icon: Icons.psychology_outlined,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: fp.isDark
                      ? const Color(0xFF172C22)
                      : const Color(0xFFF3FAF4),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color:
                        FocusPathColors.freshLeafGreen.withValues(alpha: 0.45),
                  ),
                ),
                child: Text(
                  breakRule,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: fp.ink,
                    height: 1.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (appState.stage4Reflection.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Informed by your Stage 4 reflection: “${appState.stage4Reflection}”',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: fp.mutedInk,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              FocusPathButton(
                label: appState.aiBreakRule.isNotEmpty
                    ? 'Refresh AI break rule'
                    : 'Generate personalized break rule',
                icon: Icons.auto_awesome_outlined,
                variant: FocusPathButtonVariant.secondary,
                isLoading: _generatingBreakRule,
                onPressed: _generateBreakRule,
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Module 2: Peak Focus Window Analysis
        FocusPathCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.wb_twilight_rounded,
                    size: 20,
                    color: fp.accentGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Peak Focus Window Analysis',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (peakReport.peakWindow != null)
                    FocusPathBadge(
                      label: peakReport.peakWindow!.label,
                      icon: Icons.bolt_rounded,
                      backgroundColor: FocusPathColors.streakBackground,
                      foregroundColor: FocusPathColors.streakForeground,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                peakReport.recommendation,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: fp.ink,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 14),
              for (final bucket in peakReport.buckets) ...[
                _PeakWindowRow(
                  bucket: bucket,
                  isPeak: peakReport.peakWindow == bucket.window,
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Module 3: "What refreshes you & helps you refocus?" Prompt
        FocusPathCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.spa_outlined,
                    size: 20,
                    color: fp.accentGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'What refreshes you & helps you refocus?',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'Pick a starter habit or write your own. Focus Shield will gently suggest it whenever you pause, take a 5m/25m break, or end early.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: FocusCoachingEngine.refreshActivityStarterChips
                    .map((chip) {
                  final selected =
                      savedRefresh.toLowerCase() == chip.toLowerCase();
                  return ChoiceChip(
                    selected: selected,
                    label: Text(chip),
                    onSelected: (_) => _saveRefreshActivity(chip),
                  );
                }).toList(),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _refreshActivityController,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Your custom refresh activity',
                  hintText: 'e.g. Play 2 min of guitar, stretch, cold water…',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 10),
              FocusPathButton(
                label: 'Save refresh activity',
                icon: Icons.check_rounded,
                onPressed: () =>
                    _saveRefreshActivity(_refreshActivityController.text),
              ),
              if (savedRefresh.isNotEmpty) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: fp.subtleSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: fp.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 16,
                        color: fp.accentGreen,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Active in Focus Shield: “$savedRefresh”',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: fp.ink,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// Review & Improve (index 6):
  /// Automated Weekend Review with ZERO checkboxes and ZERO manual typing boxes.
  Widget _buildWeekendReviewAndImprove(
    BuildContext context,
    FocusPathAppState appState,
  ) {
    final theme = Theme.of(context);
    final fp = context.fp;
    final report = _weekendReviewOverride ??
        FocusCoachingEngine.evaluateWeekendReview(
          appState,
          now: _now(),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Weekend status banner + countdown badge
        FocusPathCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    report.isWeekendNow
                        ? Icons.event_available_rounded
                        : Icons.schedule_rounded,
                    size: 20,
                    color: report.isWeekendNow
                        ? fp.accentGreen
                        : FocusPathColors.streakForeground,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Automated Weekend Review',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FocusPathBadge(
                    label: report.countdownBadgeLabel,
                    icon: report.isWeekendNow
                        ? Icons.verified_rounded
                        : Icons.hourglass_bottom_rounded,
                    backgroundColor: report.isWeekendNow
                        ? FocusPathColors.paleSage
                        : FocusPathColors.streakBackground,
                    foregroundColor: report.isWeekendNow
                        ? FocusPathColors.webDeepGreen
                        : FocusPathColors.streakForeground,
                  ),
                  FocusPathBadge(
                    label: 'Updated ${report.generatedAtLabel}',
                    icon: Icons.calendar_today_outlined,
                  ),
                ],
              ),
              if (report.isWeekendNow) ...[
                const SizedBox(height: 12),
                FocusPathButton(
                  label: 'Refresh weekend AI adjustments',
                  icon: Icons.auto_awesome_rounded,
                  variant: FocusPathButtonVariant.secondary,
                  compact: true,
                  isLoading: _refreshingWeekendReview,
                  onPressed: () => _refreshWeekendReview(force: true),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Section 1: Weekly Focus Recap
        FocusPathCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.insights_rounded, size: 20, color: fp.accentGreen),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '1. Weekly Focus Recap',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                report.weeklyRecap,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: fp.ink,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FocusPathBadge(
                    label: '${report.stats.totalFocusMinutes} min focused',
                    icon: Icons.timer_outlined,
                  ),
                  FocusPathBadge(
                    label: '${report.stats.completedFocusSessions} completed',
                    icon: Icons.verified_outlined,
                  ),
                  FocusPathBadge(
                    label: '${report.stats.activeDaysThisWeek}/7 active days',
                    icon: Icons.local_fire_department_rounded,
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Section 2: Optimal High-Priority Focus Window
        FocusPathCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.wb_sunny_outlined,
                    size: 20,
                    color: FocusPathColors.streakForeground,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '2. Optimal High-Priority Focus Window',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: fp.isDark
                      ? const Color(0xFF282417)
                      : FocusPathColors.streakBackground.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: FocusPathColors.streakBorder.withValues(alpha: 0.6),
                  ),
                ),
                child: Text(
                  report.optimalFocusWindow,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: fp.ink,
                    height: 1.48,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Section 3: Actionable Goal Adjustments
        FocusPathCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.tune_rounded,
                    size: 20,
                    color: fp.accentGreen,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '3. Actionable Goal Adjustments',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Tailored to “${report.goalTitle}” for faster, calmer progress next week.',
                style: theme.textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              for (var i = 0; i < report.goalAdjustments.length; i++) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    color: fp.subtleSurface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: fp.border),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: FocusPathColors.primaryGreen,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '${i + 1}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          report.goalAdjustments[i],
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: fp.ink,
                            height: 1.48,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (i < report.goalAdjustments.length - 1)
                  const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildStage1GoalCreator(
    BuildContext context,
    GoalSummary? activeGoal,
  ) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return FocusPathCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.explore_outlined,
                color: fp.accentGreen,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Define your goal',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (activeGoal != null)
                const FocusPathBadge(
                  label: 'Goal active',
                  icon: Icons.verified_rounded,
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
    );
  }

  Widget _buildStage2Horizons(BuildContext context, GoalSummary activeGoal) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return FocusPathCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.track_changes_rounded,
                size: 20,
                color: fp.accentGreen,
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
            label: 'Short-term milestone',
            text: activeGoal.shortMilestone,
            progress: activeGoal.shortProgress,
            locked: false,
          ),
          const SizedBox(height: 10),
          _CompactHorizonRow(
            label: 'Mid-term milestone',
            text: activeGoal.midMilestone,
            progress: activeGoal.midProgress,
            locked: !activeGoal.isMidUnlocked,
          ),
          const SizedBox(height: 10),
          _CompactHorizonRow(
            label: 'Long-term milestone',
            text: activeGoal.longMilestone,
            progress: activeGoal.longProgress,
            locked: !activeGoal.isLongUnlocked,
          ),
        ],
      ),
    );
  }

  Widget _buildStageShortcutCard(
    BuildContext context,
    FocusPathAppState appState,
  ) {
    final isFrictionStage = widget.stageIndex == 4;
    return FocusPathCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isFrictionStage
                ? 'Launch distraction-free Focus Shield'
                : 'Put this stage into action',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            isFrictionStage
                ? 'Remove friction right now by starting a timed Focus Shield block or prepping your Daily Plan.'
                : 'Pick your top tasks or practice sessions—your roadmap advances automatically as you finish them.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isFrictionStage)
                FocusPathButton(
                  label: 'Start Focus Shield',
                  icon: Icons.shield_outlined,
                  compact: true,
                  onPressed: () => launchFocusShield(
                    context,
                    taskTitle: appState.activeGoal?.title ?? 'Deep Focus Block',
                    durationMinutes: appState.minutesTarget.clamp(10, 90),
                  ),
                )
              else
                FocusPathButton(
                  label: 'Open To-Dos',
                  icon: Icons.checklist_rounded,
                  compact: true,
                  onPressed: _jumpToTodos,
                ),
              FocusPathButton(
                label: 'Open Daily Plan',
                icon: Icons.wb_sunny_outlined,
                variant: FocusPathButtonVariant.secondary,
                compact: true,
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DailyPlanScreen(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStageFooterCard(
    BuildContext context, {
    required bool isCompleted,
    required bool canComplete,
    Stage4AutoProgress? stage4Progress,
  }) {
    return FocusPathCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (stage4Progress != null && !stage4Progress.reflectionUnlocked) ...[
            Text(
              'Finish all 3 automatic steps above to complete Stage 4.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
          ],
          FocusPathButton(
            label: isCompleted
                ? 'Stage completed'
                : 'Complete stage (+20 XP)',
            icon: isCompleted
                ? Icons.check_circle_rounded
                : Icons.check_rounded,
            expand: true,
            onPressed: canComplete ? _completeStage : null,
          ),
          const SizedBox(height: 8),
          FocusPathButton(
            label: 'Back to path',
            icon: Icons.arrow_back_rounded,
            variant: FocusPathButtonVariant.ghost,
            expand: true,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

class _AutoProgressStepCard extends StatelessWidget {
  const _AutoProgressStepCard({
    required this.stepNumber,
    required this.title,
    required this.subtitle,
    required this.progressLabel,
    required this.progressValue,
    required this.unlocked,
    required this.completed,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
    this.extraContent,
  });

  final int stepNumber;
  final String title;
  final String subtitle;
  final String progressLabel;
  final double progressValue;
  final bool unlocked;
  final bool completed;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;
  final Widget? extraContent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    final borderColor = completed
        ? FocusPathColors.freshLeafGreen
        : unlocked
            ? FocusPathColors.primaryGreen.withValues(alpha: 0.55)
            : fp.border;

    return Opacity(
      opacity: unlocked ? 1.0 : 0.65,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: completed
              ? fp.completedSurface
              : unlocked
                  ? fp.card
                  : fp.subtleSurface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: borderColor,
            width: unlocked ? 1.4 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: completed
                        ? FocusPathColors.freshLeafGreen
                        : unlocked
                            ? FocusPathColors.paleSage
                            : fp.subtleSurface,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: Alignment.center,
                  child: completed
                      ? const Icon(
                          Icons.check_rounded,
                          size: 17,
                          color: Colors.white,
                        )
                      : unlocked
                          ? Text(
                              '$stepNumber',
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                color: FocusPathColors.webDeepGreen,
                              ),
                            )
                          : Icon(
                              Icons.lock_outline_rounded,
                              size: 15,
                              color: fp.mutedInk,
                            ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                      color: fp.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FocusPathBadge(
                  label: unlocked ? progressLabel : 'Locked',
                  icon: completed
                      ? Icons.verified_rounded
                      : unlocked
                          ? Icons.timelapse_rounded
                          : Icons.lock_outline_rounded,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: fp.mutedInk,
                height: 1.4,
              ),
            ),
            if (unlocked) ...[
              const SizedBox(height: 10),
              FocusPathProgressBar(
                value: progressValue.clamp(0.0, 1.0),
                height: 8,
              ),
            ],
            if (extraContent != null) ...[
              const SizedBox(height: 10),
              extraContent!,
            ],
            if (unlocked && !completed && onAction != null) ...[
              const SizedBox(height: 10),
              FocusPathButton(
                label: actionLabel,
                icon: actionIcon,
                variant: FocusPathButtonVariant.secondary,
                compact: true,
                onPressed: onAction,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PeakWindowRow extends StatelessWidget {
  const _PeakWindowRow({
    required this.bucket,
    required this.isPeak,
  });

  final DayPartStats bucket;
  final bool isPeak;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: isPeak
            ? (fp.isDark ? const Color(0xFF1A3326) : const Color(0xFFF1FAF3))
            : fp.subtleSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isPeak ? FocusPathColors.freshLeafGreen : fp.border,
          width: isPeak ? 1.4 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${bucket.window.label} (${bucket.window.timeRange})',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: fp.ink,
                  ),
                ),
              ),
              Text(
                bucket.totalAttempts == 0
                    ? 'No sessions yet'
                    : '${bucket.completionPercent}% · ${bucket.completedCount}/${bucket.totalAttempts}',
                style: theme.textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: isPeak ? fp.accentGreen : fp.mutedInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FocusPathProgressBar(
            value: bucket.completionRate,
            height: 7,
            fillColor: isPeak
                ? FocusPathColors.freshLeafGreen
                : FocusPathColors.primaryGreen.withValues(alpha: 0.65),
          ),
        ],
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
    final fp = context.fp;
    final completed = !locked && progress >= 100;
    return Opacity(
      opacity: locked ? 0.68 : 1.0,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: completed
              ? (fp.isDark ? const Color(0xFF1F3326) : const Color(0xFFFFFBF0))
              : fp.subtleSurface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: completed
                ? FocusPathColors.highlightAmber
                : locked
                    ? fp.border
                    : FocusPathColors.freshLeafGreen,
            width: locked ? 1 : 1.4,
          ),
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
                    color: fp.ink,
                  ),
                ),
                const Spacer(),
                if (locked)
                  Icon(
                    Icons.lock_outline_rounded,
                    size: 14,
                    color: fp.mutedInk,
                  )
                else
                  Text(
                    '${progress.round()}%',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: completed
                          ? FocusPathColors.streakForeground
                          : fp.accentGreen,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              text,
              style: theme.textTheme.bodySmall?.copyWith(
                color: fp.ink,
              ),
            ),
            const SizedBox(height: 8),
            FocusPathProgressBar(
              value: progress / 100,
              height: 8,
              fillColor: completed
                  ? FocusPathColors.highlightAmber
                  : FocusPathColors.freshLeafGreen,
            ),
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
    final fp = context.fp;
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: fp.subtleSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fp.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: fp.accentGreen),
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
                    color: fp.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  body,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: fp.mutedInk,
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
