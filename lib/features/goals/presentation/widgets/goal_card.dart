import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/focuspath_colors.dart';
import '../../../../core/widgets/focuspath_components.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../state/domain/app_state_model.dart';

/// Goal tracker card mirroring `.goal-card` and `.milestone-list` from `Frontend/style.css`.
/// Includes sequential 3-tier milestone tiles, progress journal, target date/status editing,
/// Open Roadmap, and Co-Op Study Partner actions (Mentor Mode excluded).
class GoalCard extends ConsumerStatefulWidget {
  const GoalCard({
    super.key,
    required this.goal,
    required this.goalNumber,
    required this.isGeneratingRoadmap,
    required this.isGuest,
    required this.onOpenRoadmap,
    required this.onMilestoneTap,
    required this.onInvitePartner,
    required this.onSendPartnerInteraction,
    required this.onDeleteGoal,
  });

  final GoalSummary goal;
  final int goalNumber;
  final bool isGeneratingRoadmap;
  final bool isGuest;
  final VoidCallback onOpenRoadmap;
  final ValueChanged<String> onMilestoneTap;
  final VoidCallback onInvitePartner;
  final void Function(String partnershipId, String type)
      onSendPartnerInteraction;
  final VoidCallback onDeleteGoal;

  @override
  ConsumerState<GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends ConsumerState<GoalCard> {
  late final TextEditingController _nextStepController;
  final _logController = TextEditingController();
  bool _showDetails = false;

  @override
  void initState() {
    super.initState();
    _nextStepController = TextEditingController(text: widget.goal.nextStep);
  }

  @override
  void didUpdateWidget(covariant GoalCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.goal.nextStep != widget.goal.nextStep &&
        _nextStepController.text != widget.goal.nextStep) {
      _nextStepController.text = widget.goal.nextStep;
    }
  }

  @override
  void dispose() {
    _nextStepController.dispose();
    _logController.dispose();
    super.dispose();
  }

  Future<void> _pickTargetDate() async {
    final initial = DateTime.tryParse(widget.goal.targetDate) ??
        DateTime.now().add(const Duration(days: 30));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    final formatted = FocusPathAppState.formatDateKey(picked);
    await ref
        .read(authControllerProvider.notifier)
        .updateGoal(widget.goal.id, targetDate: formatted);
  }

  Future<void> _updateStatus(String? status) async {
    if (status == null || status == widget.goal.status) return;
    final err = await ref
        .read(authControllerProvider.notifier)
        .updateGoal(widget.goal.id, status: status);
    if (err != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  Future<void> _editTitleAndWhy() async {
    final titleCtrl = TextEditingController(text: widget.goal.title);
    final whyCtrl = TextEditingController(text: widget.goal.why);
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit goal'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                maxLength: 120,
                decoration: const InputDecoration(
                  labelText: 'Goal name',
                  counterText: '',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: whyCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Why does this matter?',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    final newTitle = titleCtrl.text.trim();
    final newWhy = whyCtrl.text.trim();
    titleCtrl.dispose();
    whyCtrl.dispose();
    if (saved != true) return;
    final err = await ref.read(authControllerProvider.notifier).updateGoal(
          widget.goal.id,
          title: newTitle,
          why: newWhy,
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(err ?? 'Goal updated.')),
    );
  }

  Future<void> _addLog() async {
    final text = _logController.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Write a quick progress note first.')),
      );
      return;
    }
    await ref
        .read(authControllerProvider.notifier)
        .addGoalLog(widget.goal.id, text);
    _logController.clear();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Progress update saved.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final goal = widget.goal;

    final (statusLabel, statusIcon) = switch (goal.status) {
      'done' => ('Achieved', Icons.check_circle_rounded),
      'paused' => ('Paused', Icons.pause_circle_outline_rounded),
      _ => ('In progress', Icons.radio_button_checked_rounded),
    };

    return FocusPathCard(
      padding: const EdgeInsets.all(18),
      borderRadius: 18,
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
                      'GOAL ${widget.goalNumber}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        letterSpacing: 1.4,
                        color: FocusPathColors.webDeepGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      goal.title,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FocusPathBadge(
                label: statusLabel,
                icon: statusIcon,
              ),
            ],
          ),
          if (goal.isSharedGoal) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const FocusPathBadge(
                  label: 'Shared Goal',
                  icon: Icons.group_outlined,
                  backgroundColor: FocusPathColors.sharedGoalBg,
                  foregroundColor: FocusPathColors.sharedGoalFg,
                ),
                Text(
                  'With @${goal.sharedWith?.username.isNotEmpty == true ? goal.sharedWith!.username : (goal.sharedWith?.name ?? 'partner')} · Shared Weekly XP: ${goal.sharedWeeklyXp}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: FocusPathColors.sharedGoalFg,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ],
          if (goal.why.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              goal.why,
              style: theme.textTheme.bodySmall?.copyWith(
                color: FocusPathColors.mutedInk,
                height: 1.45,
              ),
            ),
          ],
          if (widget.isGeneratingRoadmap) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: FocusPathColors.primaryGreen,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Generating personalized AI milestones…',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: FocusPathColors.webDeepGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ] else if (goal.roadmapNeedsGeneration) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    goal.roadmapGenerationFailed
                        ? 'AI roadmap unavailable; showing goal-specific starter milestones.'
                        : 'Starter milestones active.',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => ref
                      .read(authControllerProvider.notifier)
                      .generateGoalRoadmap(goal.id),
                  icon: const Icon(Icons.auto_awesome_rounded, size: 16),
                  label: const Text('Retry AI'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 14),
          _MilestoneTile(
            tier: 'short',
            icon: Icons.eco_outlined,
            title: 'Short-term milestone',
            helper: 'Progress through focused tasks and practice sessions.',
            description: goal.shortMilestone,
            progress: goal.shortProgress,
            locked: false,
            onTap: () => widget.onMilestoneTap('short'),
          ),
          const SizedBox(height: 10),
          _MilestoneTile(
            tier: 'mid',
            icon: Icons.forest_outlined,
            title: 'Mid-term milestone',
            helper: goal.isMidUnlocked
                ? 'Work toward this after completing the short-term milestone.'
                : 'Unlocks when short-term progress reaches 100%',
            description: goal.midMilestone,
            progress: goal.midProgress,
            locked: !goal.isMidUnlocked,
            onTap: () => widget.onMilestoneTap('mid'),
          ),
          const SizedBox(height: 10),
          _MilestoneTile(
            tier: 'long',
            icon: Icons.emoji_events_outlined,
            title: 'Long-term milestone',
            helper: goal.isLongUnlocked
                ? 'Your long-term target progresses alongside mid-term work.'
                : 'Unlocks when mid-term progress reaches 40%',
            description: goal.longMilestone,
            progress: goal.longProgress,
            locked: !goal.isLongUnlocked,
            onTap: () => widget.onMilestoneTap('long'),
          ),
          const SizedBox(height: 12),
          InkWell(
            onTap: () => setState(() => _showDetails = !_showDetails),
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.edit_note_rounded,
                    size: 18,
                    color: FocusPathColors.webDeepGreen,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Target date, next step & journal (${goal.log.length})',
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: FocusPathColors.webDeepGreen,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    _showDetails
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: FocusPathColors.webDeepGreen,
                  ),
                ],
              ),
            ),
          ),
          if (_showDetails) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: _pickTargetDate,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Target date',
                        suffixIcon: Icon(Icons.calendar_today_outlined, size: 18),
                      ),
                      child: Text(
                        goal.targetDate.isNotEmpty
                            ? goal.targetDate
                            : 'Not set',
                        style: theme.textTheme.bodyMedium,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: const ['active', 'paused', 'done']
                            .contains(goal.status)
                        ? goal.status
                        : 'active',
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: const [
                      DropdownMenuItem(
                        value: 'active',
                        child: Text('In progress'),
                      ),
                      DropdownMenuItem(
                        value: 'paused',
                        child: Text('Paused'),
                      ),
                      DropdownMenuItem(
                        value: 'done',
                        child: Text('Achieved'),
                      ),
                    ],
                    onChanged: _updateStatus,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _editTitleAndWhy,
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit goal name & why'),
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _nextStepController,
              decoration: const InputDecoration(
                labelText: 'Next concrete action',
                hintText: 'The next small action I will take…',
              ),
              onSubmitted: (value) => ref
                  .read(authControllerProvider.notifier)
                  .updateGoal(goal.id, nextStep: value.trim()),
              onChanged: (value) => ref
                  .read(authControllerProvider.notifier)
                  .updateGoal(goal.id, nextStep: value),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _logController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Progress journal',
                hintText:
                    'What did you do, learn, or overcome? Add a dated update.',
              ),
            ),
            const SizedBox(height: 10),
            FocusPathButton(
              label: 'Save progress update',
              icon: Icons.add_rounded,
              variant: FocusPathButtonVariant.secondary,
              compact: true,
              onPressed: _addLog,
            ),
            const SizedBox(height: 12),
            Text(
              'Progress history (${goal.log.length})',
              style: theme.textTheme.titleSmall?.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            if (goal.log.isEmpty)
              Text(
                'Your dated progress notes will appear here.',
                style: theme.textTheme.bodySmall,
              )
            else
              for (final entry in goal.log.take(5))
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.only(top: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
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
                  child: RichText(
                    text: TextSpan(
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: FocusPathColors.ink,
                        fontSize: 12.5,
                      ),
                      children: [
                        TextSpan(
                          text: '${entry.date} · ',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        TextSpan(text: entry.text),
                        TextSpan(
                          text: ' (${entry.progress.round()}%)',
                          style: const TextStyle(
                            color: FocusPathColors.mutedInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
          ],
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FocusPathButton(
                label: 'Open roadmap',
                icon: Icons.route_outlined,
                compact: true,
                onPressed: widget.onOpenRoadmap,
              ),
              if (goal.isSharedGoal &&
                  goal.partnershipId != null &&
                  !widget.isGuest) ...[
                FocusPathButton(
                  label: 'Send Nudge',
                  icon: Icons.notifications_active_outlined,
                  variant: FocusPathButtonVariant.secondary,
                  compact: true,
                  onPressed: () => widget.onSendPartnerInteraction(
                    goal.partnershipId!,
                    'nudge',
                  ),
                ),
                FocusPathButton(
                  label: '+25 XP Boost',
                  icon: Icons.bolt_rounded,
                  variant: FocusPathButtonVariant.secondary,
                  compact: true,
                  onPressed: () => widget.onSendPartnerInteraction(
                    goal.partnershipId!,
                    'xp_boost',
                  ),
                ),
              ],
              FocusPathButton(
                label: 'Invite Partner',
                icon: Icons.group_add_outlined,
                variant: FocusPathButtonVariant.secondary,
                compact: true,
                onPressed: widget.onInvitePartner,
              ),
              FocusPathButton(
                label: 'Delete',
                icon: Icons.delete_outline_rounded,
                variant: FocusPathButtonVariant.ghost,
                compact: true,
                onPressed: widget.onDeleteGoal,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MilestoneTile extends StatelessWidget {
  const _MilestoneTile({
    required this.tier,
    required this.icon,
    required this.title,
    required this.helper,
    required this.description,
    required this.progress,
    required this.locked,
    required this.onTap,
  });

  final String tier;
  final IconData icon;
  final String title;
  final String helper;
  final String description;
  final double progress;
  final bool locked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Opacity(
      opacity: locked ? 0.68 : 1.0,
      child: Material(
        color: FocusPathColors.horizonSurface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: FocusPathColors.borderLine),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      icon,
                      size: 16,
                      color: locked
                          ? FocusPathColors.mutedInk
                          : FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (locked) ...[
                          const Icon(
                            Icons.lock_outline_rounded,
                            size: 13,
                            color: FocusPathColors.mutedInk,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Locked',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 10.5,
                              color: FocusPathColors.mutedInk,
                            ),
                          ),
                        ] else ...[
                          Text(
                            'AI Actions',
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 10.5,
                              color: FocusPathColors.webDeepGreen,
                            ),
                          ),
                          const SizedBox(width: 2),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 13,
                            color: FocusPathColors.webDeepGreen,
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  helper,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 11.5,
                    color: FocusPathColors.subtleMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: FocusPathColors.readonlySurface,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(color: FocusPathColors.milestoneBorder),
                  ),
                  child: Text(
                    description,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: FocusPathColors.ink,
                      height: 1.45,
                      fontSize: 12.5,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FocusPathProgressBar(
                        value: progress / 100,
                        height: 8,
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 36,
                      child: Text(
                        '${progress.round()}%',
                        textAlign: TextAlign.right,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: FocusPathColors.ink,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
