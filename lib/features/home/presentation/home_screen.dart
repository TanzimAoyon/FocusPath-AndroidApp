import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../partners/presentation/partner_controller.dart';
import '../../roadmap/domain/roadmap_stage.dart';
import '../../roadmap/presentation/roadmap_screen.dart';
import '../../roadmap/presentation/stage_lesson_screen.dart';
import '../../roadmap/presentation/widgets/roadmap_timeline.dart';
import '../../state/domain/app_state_model.dart';
import '../../state/domain/partner_models.dart';
import 'widgets/shared_goal_buddy_banner.dart';

/// Home dashboard mirroring `#view-home` in `Frontend/index.html` and `Frontend/style.css`.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({
    super.key,
    required this.onNavigateToTab,
    required this.onOpenDailyPlan,
  });

  final ValueChanged<int> onNavigateToTab;
  final VoidCallback onOpenDailyPlan;

  void _openNextStage(BuildContext context, FocusPathAppState appState) {
    final activeGoal = appState.activeGoal;
    final nextIdx = RoadmapStage.nextSuggestedIndex(
      activeGoal,
      appState.activeCompletedStages,
    );
    if (nextIdx == null) {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => RoadmapScreen(onNavigateToTab: onNavigateToTab),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => StageLessonScreen(
          stageIndex: nextIdx,
          onNavigateToTab: onNavigateToTab,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(authControllerProvider);
    final incomingInvites = ref.watch(
      partnerControllerProvider.select((p) => p.overview.incoming),
    );
    final appState = session.appState;
    final activeGoal = appState.activeGoal;
    final completed = appState.activeCompletedStages;
    final theme = Theme.of(context);

    final heroDescription = activeGoal != null
        ? [
            if (activeGoal.nextStep.isNotEmpty) 'Next: ${activeGoal.nextStep}.',
            if (activeGoal.midMilestone.isNotEmpty)
              'Mid-term milestone: ${activeGoal.midMilestone}',
          ].join(' ')
        : 'Create your first goal to generate a personalized 3-horizon AI roadmap and start building steady momentum.';

    final quoteTitle = activeGoal != null
        ? 'For your goal: ${activeGoal.title}'
        : 'Start with your goal';
    final quoteBody = (activeGoal?.roadmap?.quote.isNotEmpty == true)
        ? '“${activeGoal!.roadmap!.quote}”'
        : '“Your goal is a compass, not a cage.” Refine the plan whenever your direction feels fuzzy.';

    return RefreshIndicator(
      color: FocusPathColors.primaryGreen,
      onRefresh: () async {
        await ref.read(authControllerProvider.notifier).refreshRemoteState();
        if (!session.isGuest) {
          await ref.read(partnerControllerProvider.notifier).loadOverview();
        }
      },
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (session.isGuest) ...[
            _GuestBanner(
              onSignInTap: () =>
                  ref.read(authControllerProvider.notifier).signOut(),
            ),
            const SizedBox(height: 14),
          ],
          if (!session.isGuest && incomingInvites.isNotEmpty) ...[
            _PendingPartnerInviteBanner(
              invite: incomingInvites.first,
              extraCount: incomingInvites.length - 1,
              onAccept: () async {
                final err = await ref
                    .read(partnerControllerProvider.notifier)
                    .respondToInvite(
                      invitationId: incomingInvites.first.id,
                      status: 'accepted',
                    );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      err ?? 'Partnership accepted! Shared goal added to Goals.',
                    ),
                  ),
                );
              },
              onDecline: () async {
                final err = await ref
                    .read(partnerControllerProvider.notifier)
                    .respondToInvite(
                      invitationId: incomingInvites.first.id,
                      status: 'declined',
                    );
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(err ?? 'Invitation declined.')),
                );
              },
              onViewAll: () => onNavigateToTab(1),
            ),
            const SizedBox(height: 14),
          ],
          if (activeGoal != null && activeGoal.isSharedGoal) ...[
            SharedGoalBuddyBanner(
              goal: activeGoal,
              userProfile: appState.profile,
              onTap: () => onNavigateToTab(1),
            ),
            const SizedBox(height: 14),
          ],
          FocusPathHeroBanner(
            eyebrow: 'One step at a time',
            title: activeGoal != null
                ? 'Small steps. Clear direction.'
                : 'Make space for what matters.',
            description: heroDescription,
            icon: Icons.explore_outlined,
            actions: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FocusPathButton(
                  label: activeGoal != null
                      ? 'Continue journey'
                      : 'Create first goal',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () {
                    if (activeGoal != null) {
                      _openNextStage(context, appState);
                    } else {
                      onNavigateToTab(1);
                    }
                  },
                ),
                FocusPathButton(
                  label: 'Plan today',
                  icon: Icons.wb_sunny_outlined,
                  variant: FocusPathButtonVariant.secondary,
                  onPressed: onOpenDailyPlan,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _HomeStatCard(
                  icon: Icons.route_rounded,
                  value: '${completed.length}/7',
                  label: 'Roadmap stages',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HomeStatCard(
                  icon: Icons.local_fire_department_rounded,
                  iconColor: FocusPathColors.streakForeground,
                  value: '${appState.streak}',
                  label: 'Current streak',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _HomeStatCard(
                  icon: Icons.timer_outlined,
                  value: '${appState.minutesTarget}m',
                  label: 'Daily target',
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _WeeklyActivityCard(activeDays: appState.activeDays),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.map_outlined,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Your learning path',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              RoadmapScreen(onNavigateToTab: onNavigateToTab),
                        ),
                      ),
                      child: const Text('View all'),
                    ),
                  ],
                ),
                Text(
                  activeGoal != null
                      ? 'Tracking "${activeGoal.title}". Complete milestones to unlock later stages.'
                      : 'Explore the first stages or create a goal to personalize your path.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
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
          const SizedBox(height: 16),
          FocusPathQuoteCard(title: quoteTitle, body: quoteBody),
        ],
      ),
    );
  }
}

class _GuestBanner extends StatelessWidget {
  const _GuestBanner({required this.onSignInTap});

  final VoidCallback onSignInTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: fp.streakBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: fp.streakBorder),
      ),
      child: Row(
        children: [
          Icon(
            Icons.offline_pin_outlined,
            color: fp.streakFg,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Guest Mode — sample data stays on this device and is never synced.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: fp.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: onSignInTap,
            child: const Text('Sign in'),
          ),
        ],
      ),
    );
  }
}

class _PendingPartnerInviteBanner extends StatelessWidget {
  const _PendingPartnerInviteBanner({
    required this.invite,
    required this.extraCount,
    required this.onAccept,
    required this.onDecline,
    required this.onViewAll,
  });

  final PartnerInvitation invite;
  final int extraCount;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sender = invite.senderName.isNotEmpty
        ? invite.senderName
        : invite.partner.displayName;
    final username = invite.senderUsername.isNotEmpty
        ? '@${invite.senderUsername}'
        : '';

    final fp = context.fp;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: fp.card,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: FocusPathColors.freshLeafGreen, width: 1.8),
        boxShadow: [
          BoxShadow(
            color: fp.cardShadow,
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Flexible(
                child: FocusPathBadge(
                  label: 'New Study Partner Invite',
                  icon: Icons.group_add_outlined,
                ),
              ),
              if (extraCount > 0) ...[
                const SizedBox(width: 8),
                Text(
                  '+$extraCount more',
                  style: theme.textTheme.labelSmall,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '$sender ${username.isNotEmpty ? '($username)' : ''}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Shared goal: ${invite.goalTitle}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: fp.ink,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FocusPathButton(
                label: 'Accept',
                icon: Icons.check_rounded,
                compact: true,
                onPressed: onAccept,
              ),
              FocusPathButton(
                label: 'Decline',
                variant: FocusPathButtonVariant.ghost,
                compact: true,
                onPressed: onDecline,
              ),
              FocusPathButton(
                label: 'View',
                variant: FocusPathButtonVariant.secondary,
                compact: true,
                onPressed: onViewAll,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HomeStatCard extends StatelessWidget {
  const _HomeStatCard({
    required this.icon,
    required this.value,
    required this.label,
    this.iconColor = FocusPathColors.webDeepGreen,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FocusPathCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      borderRadius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(height: 8),
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w900,
              fontSize: 22,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontSize: 11,
              color: FocusPathColors.subtleMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _WeeklyActivityCard extends StatelessWidget {
  const _WeeklyActivityCard({required this.activeDays});

  final List<String> activeDays;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final activeSet = activeDays.toSet();

    var weekActiveCount = 0;
    final dayWidgets = <Widget>[];
    for (var i = 0; i < 7; i++) {
      final date = monday.add(Duration(days: i));
      final key = FocusPathAppState.formatDateKey(date);
      final isOn = activeSet.contains(key);
      if (isOn) weekActiveCount++;
      dayWidgets.add(
        Column(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isOn
                    ? context.fp.weekDotActiveBg
                    : context.fp.weekDotIdleBg,
              ),
              alignment: Alignment.center,
              child: isOn
                  ? Icon(
                      Icons.check_rounded,
                      size: 16,
                      color: context.fp.accentGreen,
                    )
                  : Text(
                      '${date.day}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: context.fp.weekDotIdleInk,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
            ),
            const SizedBox(height: 6),
            Text(
              labels[i],
              style: theme.textTheme.labelSmall?.copyWith(
                fontSize: 10.5,
                color: FocusPathColors.subtleMuted,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      );
    }

    final uniqueActiveCount = activeSet.length;

    return FocusPathCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 18,
                color: FocusPathColors.webDeepGreen,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'This week',
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$weekActiveCount/7 active',
                style: theme.textTheme.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: dayWidgets,
          ),
          const SizedBox(height: 14),
          FocusPathProgressBar(
            value: (uniqueActiveCount.clamp(0, 7)) / 7.0,
          ),
          const SizedBox(height: 10),
          Text(
            uniqueActiveCount > 0
                ? 'You have logged $uniqueActiveCount active day${uniqueActiveCount == 1 ? '' : 's'}. Keep it realistic.'
                : 'Your week starts with one focused session or completed roadmap stage.',
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
