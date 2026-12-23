import 'package:material_ui/material_ui.dart';

import '../../state/domain/app_state_model.dart';

class RoadmapStageStep {
  const RoadmapStageStep({
    required this.title,
    required this.description,
  });

  final String title;
  final String description;
}

/// Defines each of the 7 sequential FocusPath learning roadmap stages
/// matching `stages` in `Frontend/app.js`, using cohesive vector iconography.
class RoadmapStage {
  const RoadmapStage({
    required this.index,
    required this.title,
    required this.shortLabel,
    required this.icon,
    required this.durationLabel,
    required this.description,
    required this.intro,
    required this.steps,
    required this.reflectionPrompt,
    required this.unlockRequirement,
  });

  final int index;
  final String title;
  final String shortLabel;
  final IconData icon;
  final String durationLabel;
  final String description;
  final String intro;
  final List<RoadmapStageStep> steps;
  final String reflectionPrompt;
  final String unlockRequirement;

  static const List<RoadmapStage> all = [
    RoadmapStage(
      index: 0,
      title: 'Find your true direction',
      shortLabel: 'Clarify what you really want',
      icon: Icons.explore_outlined,
      durationLabel: '8–12 min',
      description:
          'A goal gives your effort direction instead of scattering it.',
      intro:
          'Choose one meaningful goal. Connect it to your real desire, strengths, skills, and values—not just what sounds impressive.',
      steps: [
        RoadmapStageStep(
          title: 'Name one goal',
          description:
              'Write one thing you genuinely want to learn or achieve.',
        ),
        RoadmapStageStep(
          title: 'Find your why',
          description:
              'What makes this goal meaningful to you? Which value or outcome does it connect to?',
        ),
        RoadmapStageStep(
          title: 'Check your fit',
          description:
              'What strengths or skills can help you? What would you like to grow?',
        ),
      ],
      reflectionPrompt: 'My goal and why it matters…',
      unlockRequirement: 'Available immediately',
    ),
    RoadmapStage(
      index: 1,
      title: 'Make the goal clear',
      shortLabel: 'Shape a clear vision',
      icon: Icons.track_changes_rounded,
      durationLabel: '8–10 min',
      description:
          'Turn a fuzzy wish into a goal you can use to guide choices.',
      intro:
          'Make your goal clear enough to guide your next decision. Your vision can evolve as you learn more.',
      steps: [
        RoadmapStageStep(
          title: 'Describe the result',
          description:
              'What would real progress look like in observable terms?',
        ),
        RoadmapStageStep(
          title: 'Set three horizons',
          description:
              'Review your short-term, mid-term, and long-term milestones for this same goal.',
        ),
        RoadmapStageStep(
          title: 'Refine the vision',
          description:
              'What still feels fuzzy? Write one question you need to answer.',
        ),
      ],
      reflectionPrompt: 'My short-, mid-, and long-term milestones…',
      unlockRequirement: 'Available immediately',
    ),
    RoadmapStage(
      index: 2,
      title: 'Choose the right work',
      shortLabel: 'Find the important 20%',
      icon: Icons.spa_outlined,
      durationLabel: '10 min',
      description:
          'Focus on the few actions that create meaningful progress.',
      intro:
          'Not every task matters equally. Choose a small number of useful actions and keep the rest out of the way.',
      steps: [
        RoadmapStageStep(
          title: 'Brain-dump possible tasks',
          description:
              'List the actions you think could move your goal forward.',
        ),
        RoadmapStageStep(
          title: 'Pick the high-impact few',
          description:
              'Which small set of tasks is most likely to create momentum?',
        ),
        RoadmapStageStep(
          title: 'Choose today’s top 3',
          description:
              'Pick three important tasks for your next focus window. Keep extras for later.',
        ),
      ],
      reflectionPrompt: 'The highest-impact tasks for my goal…',
      unlockRequirement: 'Unlocks when short-term milestone reaches 100%',
    ),
    RoadmapStage(
      index: 3,
      title: 'Build a focus routine',
      shortLabel: 'Use time blocks and energy',
      icon: Icons.timer_outlined,
      durationLabel: '10–15 min',
      description:
          'Match demanding work to high-energy times and lighter work to low-energy times.',
      intro:
          'A realistic plan works with your attention and energy. Use time blocks to practise, observe, and adjust.',
      steps: [
        RoadmapStageStep(
          title: 'Find your best focus window',
          description: 'When do you usually feel most alert and clear-headed?',
        ),
        RoadmapStageStep(
          title: 'Plan one time block',
          description:
              'Choose one task, a start time, and a realistic duration.',
        ),
        RoadmapStageStep(
          title: 'Prepare the space',
          description:
              'Silence notifications, close unrelated apps, and define what "done" means.',
        ),
      ],
      reflectionPrompt: 'My focus window and planned time block…',
      unlockRequirement: 'Unlocks when mid-term milestone reaches 40%',
    ),
    RoadmapStage(
      index: 4,
      title: 'Remove friction',
      shortLabel: 'Make focus easier',
      icon: Icons.cleaning_services_outlined,
      durationLabel: '8–12 min',
      description:
          'Reduce distractions and unnecessary effort before deep work begins.',
      intro:
          'Attention is easier to protect when distractions and small barriers are handled in advance.',
      steps: [
        RoadmapStageStep(
          title: 'Audit your routine',
          description:
              'Notice where social media, notifications, or task switching consume time.',
        ),
        RoadmapStageStep(
          title: 'Choose one boundary',
          description:
              'Set a specific limit or rule for one major distraction.',
        ),
        RoadmapStageStep(
          title: 'Set up your next session',
          description:
              'Put what you need ready and remove one interruption trigger.',
        ),
      ],
      reflectionPrompt: 'The distraction I will reduce and how…',
      unlockRequirement: 'Unlocks when mid-term milestone reaches 50%',
    ),
    RoadmapStage(
      index: 5,
      title: 'Protect your energy',
      shortLabel: 'Work, rest, and recover',
      icon: Icons.eco_outlined,
      durationLabel: '8–10 min',
      description:
          'Use breaks, sleep, and recovery to make your routine sustainable.',
      intro:
          'Deep focus uses energy. Plan recovery rather than waiting until you feel completely drained.',
      steps: [
        RoadmapStageStep(
          title: 'Choose a break rule',
          description:
              'Decide when you will step away from a focus block to recharge.',
        ),
        RoadmapStageStep(
          title: 'Protect sleep',
          description:
              'Name one small habit that helps you feel fresher and more focused.',
        ),
        RoadmapStageStep(
          title: 'Plan around energy',
          description:
              'Choose a lighter task for low-energy periods instead of forcing deep work.',
        ),
      ],
      reflectionPrompt: 'My energy and recovery plan…',
      unlockRequirement: 'Unlocks when mid-term milestone reaches 50%',
    ),
    RoadmapStage(
      index: 6,
      title: 'Review and improve',
      shortLabel: 'Learn from each week',
      icon: Icons.autorenew_rounded,
      durationLabel: '10–15 min',
      description:
          'Reflect on results, improve the routine, and make room for flexibility.',
      intro:
          'Mastery comes from improving over time. A missed day or dip in performance is feedback—not proof you have failed.',
      steps: [
        RoadmapStageStep(
          title: 'Review the week',
          description:
              'What helped? What got in the way? What did you actually finish?',
        ),
        RoadmapStageStep(
          title: 'Plan one improvement',
          description: 'Choose one specific adjustment for next week.',
        ),
        RoadmapStageStep(
          title: 'Allow a flexible day',
          description:
              'If your routine slips, plan a lighter recovery day and a clear return point.',
        ),
      ],
      reflectionPrompt: 'My weekly lesson and next adjustment…',
      unlockRequirement: 'Unlocks when mid-term milestone reaches 60%',
    ),
  ];

  /// Exact mirror of `isStageUnlocked(index, goal)` from `Frontend/app.js`.
  static bool isUnlocked(int index, GoalSummary? goal) {
    if (goal == null) return index <= 2;
    if (goal.status == 'done' || goal.completedStages.length >= 7) return true;
    final shortP = goal.shortProgress;
    final midP = goal.midProgress;
    if (index <= 1) return true;
    if (index == 2) return shortP >= 100;
    if (index == 3) return midP >= 40;
    if (index == 4 || index == 5) return midP >= 50;
    if (index == 6) return midP >= 60;
    return false;
  }

  /// Finds the index of the next suggested (first unlocked & incomplete) stage.
  static int? nextSuggestedIndex(GoalSummary? goal, List<int> completedStages) {
    for (var i = 0; i < all.length; i++) {
      if (isUnlocked(i, goal) && !completedStages.contains(i)) {
        return i;
      }
    }
    return null;
  }
}
