import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../partners/presentation/partner_controller.dart';
import '../../partners/presentation/widgets/partner_invite_sheet.dart';
import '../../roadmap/presentation/roadmap_screen.dart';
import '../../state/domain/app_state_model.dart';
import '../../state/domain/partner_models.dart';
import 'widgets/goal_card.dart';
import 'widgets/milestone_action_sheet.dart';

/// Interactive Goals & Co-Op Accountability screen mirroring `#view-goals`
/// in `Frontend/index.html` and `renderGoals()` / `renderPartnerOverview()` in `Frontend/app.js`.
/// Mentor Mode is strictly excluded.
class GoalsScreen extends ConsumerStatefulWidget {
  const GoalsScreen({
    super.key,
    required this.onNavigateToTab,
  });

  final ValueChanged<int> onNavigateToTab;

  @override
  ConsumerState<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends ConsumerState<GoalsScreen> {
  final _titleController = TextEditingController();
  final _whyController = TextEditingController();
  bool _creating = false;

  @override
  void dispose() {
    _titleController.dispose();
    _whyController.dispose();
    super.dispose();
  }

  Future<void> _createGoal() async {
    if (_creating) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Give your goal a name first.')),
      );
      return;
    }

    setState(() => _creating = true);
    await ref.read(authControllerProvider.notifier).createGoal(
          title: title,
          why: _whyController.text.trim(),
        );
    if (!mounted) return;
    _titleController.clear();
    _whyController.clear();
    setState(() => _creating = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Goal created! Generating personalized AI roadmap…'),
      ),
    );
  }

  Future<void> _openMilestoneSheet(GoalSummary goal, String tier) async {
    if (goal.isTierLocked(tier)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${goal.unlockMessageForTier(tier)}.')),
      );
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MilestoneActionSheet(
        goal: goal,
        tier: tier,
        onNavigateToTab: widget.onNavigateToTab,
      ),
    );
  }

  Future<void> _openPartnerInvite(GoalSummary goal, bool isGuest) async {
    if (isGuest) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sign in with an account to invite a Study Partner.'),
        ),
      );
      return;
    }

    final invited = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PartnerInviteSheet(goal: goal),
    );
    if (invited == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Study partner invitation sent.')),
      );
    }
  }

  Future<void> _sendPartnerInteraction(
    String partnershipId,
    String type,
  ) async {
    final err = await ref
        .read(partnerControllerProvider.notifier)
        .sendInteraction(partnershipId: partnershipId, type: type);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err ??
              (type == 'xp_boost'
                  ? 'Your study partner received +25 XP!'
                  : 'Nudge sent to your study partner.'),
        ),
      ),
    );
  }

  Future<void> _confirmDeleteGoal(GoalSummary goal) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete goal?'),
        content: Text(
          'Delete "${goal.title}" and its progress history? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(color: FocusPathColors.errorCoral),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(authControllerProvider.notifier).deleteGoal(goal.id);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Goal deleted.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider);
    final partnerState = ref.watch(partnerControllerProvider);
    final goals = session.appState.goals;
    final theme = Theme.of(context);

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
          const FocusPathHeroBanner(
            eyebrow: 'Your goals · Your own words',
            title: 'Make progress visible.',
            description:
                'Create a goal to generate goal-specific short-, mid-, and long-term milestones, then track your progress and invite a study partner.',
            icon: Icons.track_changes_rounded,
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.add_circle_outline_rounded,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Add a goal',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'Create a separate record for each goal you want to work toward.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _titleController,
                  maxLength: 120,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Goal name',
                    hintText: 'e.g. Become confident in app development',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _whyController,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Why does this matter to you?',
                    hintText:
                        'Connect this goal to your values, strengths, or the outcome you want.',
                  ),
                ),
                const SizedBox(height: 14),
                FocusPathButton(
                  label: 'Create goal',
                  icon: Icons.auto_awesome_rounded,
                  isLoading: _creating,
                  onPressed: _createGoal,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.trending_up_rounded,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Your goal tracker',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    FocusPathBadge(
                      label: '${goals.length} ${goals.length == 1 ? 'goal' : 'goals'}',
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  'AI milestones stay goal-specific and read-only. Tap any unlocked milestone for AI task and practice suggestions.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 16),
                if (goals.isEmpty)
                  const FocusPathEmptyState(
                    icon: Icons.flag_outlined,
                    title: 'No goals yet',
                    subtitle:
                        'Create your first goal above to generate a personalized 3-horizon AI roadmap.',
                  )
                else
                  for (var i = 0; i < goals.length; i++) ...[
                    GoalCard(
                      goal: goals[i],
                      goalNumber: goals.length - i,
                      isGeneratingRoadmap:
                          session.generatingGoalIds.contains(goals[i].id),
                      isGuest: session.isGuest,
                      onOpenRoadmap: () async {
                        await ref
                            .read(authControllerProvider.notifier)
                            .setActiveGoal(goals[i].id);
                        if (!context.mounted) return;
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => RoadmapScreen(
                            onNavigateToTab: widget.onNavigateToTab,
                          ),
                          ),
                        );
                      },
                      onMilestoneTap: (tier) =>
                          _openMilestoneSheet(goals[i], tier),
                      onInvitePartner: () =>
                          _openPartnerInvite(goals[i], session.isGuest),
                      onSendPartnerInteraction: _sendPartnerInteraction,
                      onDeleteGoal: () => _confirmDeleteGoal(goals[i]),
                    ),
                    if (i < goals.length - 1) const SizedBox(height: 14),
                  ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          _SharedPartnersSection(
            isGuest: session.isGuest,
            partnerState: partnerState,
            onRefresh: () =>
                ref.read(partnerControllerProvider.notifier).loadOverview(),
            onRespond: (invitationId, status) async {
              final err = await ref
                  .read(partnerControllerProvider.notifier)
                  .respondToInvite(invitationId: invitationId, status: status);
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    err ??
                        (status == 'accepted'
                            ? 'Partnership accepted! Shared goal added to your tracker.'
                            : 'Invitation declined.'),
                  ),
                ),
              );
            },
            onSendInteraction: _sendPartnerInteraction,
          ),
        ],
      ),
    );
  }
}

class _SharedPartnersSection extends StatelessWidget {
  const _SharedPartnersSection({
    required this.isGuest,
    required this.partnerState,
    required this.onRefresh,
    required this.onRespond,
    required this.onSendInteraction,
  });

  final bool isGuest;
  final PartnerHubState partnerState;
  final VoidCallback onRefresh;
  final void Function(String invitationId, String status) onRespond;
  final void Function(String partnershipId, String type) onSendInteraction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final overview = partnerState.overview;

    return FocusPathCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.group_outlined,
                size: 20,
                color: FocusPathColors.webDeepGreen,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Shared & Partners',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Stay accountable together and celebrate weekly XP.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (!isGuest)
                FocusPathButton(
                  label: 'Refresh',
                  icon: Icons.refresh_rounded,
                  variant: FocusPathButtonVariant.secondary,
                  compact: true,
                  isLoading: partnerState.isLoading,
                  onPressed: onRefresh,
                ),
            ],
          ),
          const SizedBox(height: 14),
          if (isGuest)
            const FocusPathEmptyState(
              icon: Icons.group_add_outlined,
              title: 'Sign in for Co-Op Study Partners',
              subtitle:
                  'Invite friends by username, track Shared Weekly XP, and send nudges or +25 XP boosts when signed in.',
            )
          else if (partnerState.errorMessage != null)
            Text(
              partnerState.errorMessage!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: FocusPathColors.errorCoral,
              ),
            )
          else ...[
            if (overview.incoming.isNotEmpty) ...[
              Text(
                'Incoming invitations',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              for (final invite in overview.incoming)
                _IncomingInviteTile(
                  invite: invite,
                  onAccept: () => onRespond(invite.id, 'accepted'),
                  onDecline: () => onRespond(invite.id, 'declined'),
                ),
              const SizedBox(height: 14),
            ],
            if (overview.active.isEmpty)
              const FocusPathEmptyState(
                icon: Icons.handshake_outlined,
                title: 'No active shared goals yet',
                subtitle:
                    'Tap "Invite Partner" on any of your goals above to collaborate with a friend.',
              )
            else ...[
              Text(
                'Shared Goal Progress',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              for (final p in overview.active) ...[
                _SharedProgressCard(
                  partnership: p,
                  onNudge: () => onSendInteraction(p.id, 'nudge'),
                  onBoost: () => onSendInteraction(p.id, 'xp_boost'),
                ),
                const SizedBox(height: 10),
              ],
            ],
            if (overview.interactions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                'Recent nudges & XP boosts',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              for (final item in overview.interactions.take(5))
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                  decoration: const BoxDecoration(
                    color: Color(0xFFF8FBF5),
                    border: Border(
                      left: BorderSide(
                        color: FocusPathColors.logAccent,
                        width: 3,
                      ),
                    ),
                    borderRadius: BorderRadius.only(
                      topRight: Radius.circular(10),
                      bottomRight: Radius.circular(10),
                    ),
                  ),
                  child: Text(
                    '${item.sender?.displayName ?? 'Your partner'} '
                    '${item.type == 'xp_boost' ? 'sent you +25 XP' : 'sent you a nudge'}'
                    '${item.message.isNotEmpty ? ': ${item.message}' : ''}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: FocusPathColors.ink,
                    ),
                  ),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

class _IncomingInviteTile extends StatelessWidget {
  const _IncomingInviteTile({
    required this.invite,
    required this.onAccept,
    required this.onDecline,
  });

  final PartnerInvitation invite;
  final VoidCallback onAccept;
  final VoidCallback onDecline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final senderName = invite.senderName.isNotEmpty
        ? invite.senderName
        : invite.partner.displayName;
    final senderUsername = invite.senderUsername.isNotEmpty
        ? '@${invite.senderUsername}'
        : '';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: FocusPathColors.horizonSurface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: FocusPathColors.borderLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            senderName,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            '${senderUsername.isNotEmpty ? '$senderUsername · ' : ''}Shared goal: ${invite.goalTitle}',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              FocusPathButton(
                label: 'Accept',
                icon: Icons.check_rounded,
                compact: true,
                onPressed: onAccept,
              ),
              const SizedBox(width: 8),
              FocusPathButton(
                label: 'Decline',
                variant: FocusPathButtonVariant.ghost,
                compact: true,
                onPressed: onDecline,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SharedProgressCard extends StatelessWidget {
  const _SharedProgressCard({
    required this.partnership,
    required this.onNudge,
    required this.onBoost,
  });

  final PartnerInvitation partnership;
  final VoidCallback onNudge;
  final VoidCallback onBoost;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final partnerStreak = partnership.partnerStreak > 0
        ? partnership.partnerStreak
        : partnership.partnerActivity.streak;
    final partnerXp = partnership.partnerXp > 0
        ? partnership.partnerXp
        : partnership.partnerActivity.xp;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: FocusPathColors.cardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: FocusPathColors.borderLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      partnership.goalTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${partnership.partner.displayName}'
                      '${partnership.partner.username.isNotEmpty ? ' · @${partnership.partner.username}' : ''}',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              FocusPathBadge(
                label: '$partnerStreak day streak',
                icon: Icons.local_fire_department_rounded,
                backgroundColor: FocusPathColors.streakBackground,
                foregroundColor: FocusPathColors.streakForeground,
              ),
            ],
          ),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
            childAspectRatio: 2.3,
            children: [
              _MiniMetric(
                value: '${partnership.sharedWeeklyXp}',
                label: 'Shared weekly XP',
              ),
              _MiniMetric(
                value: '${partnership.yourActivity.xp}',
                label: 'Your XP',
              ),
              _MiniMetric(
                value: '$partnerXp',
                label: 'Partner XP',
              ),
              _MiniMetric(
                value: '${partnership.partnerActivity.activeDays}/7',
                label: 'Partner active days',
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FocusPathButton(
                label: 'Send Nudge',
                icon: Icons.notifications_active_outlined,
                variant: FocusPathButtonVariant.secondary,
                compact: true,
                onPressed: onNudge,
              ),
              FocusPathButton(
                label: 'Send +25 XP Boost',
                icon: Icons.bolt_rounded,
                compact: true,
                onPressed: onBoost,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MiniMetric extends StatelessWidget {
  const _MiniMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: FocusPathColors.subtleSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: FocusPathColors.borderLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            value,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(fontSize: 10.5),
          ),
        ],
      ),
    );
  }
}
