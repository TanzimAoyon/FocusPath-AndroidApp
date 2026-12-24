import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/api_exception.dart';
import '../../../../core/theme/focuspath_colors.dart';
import '../../../../core/widgets/focuspath_components.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../../state/domain/app_state_model.dart';

/// Bottom sheet modal triggered when tapping an unlocked milestone on a GoalCard.
/// Calls `POST /api/ai/milestone-actions` and lets the user add suggested tasks
/// or practice sessions with a single tap.
class MilestoneActionSheet extends ConsumerStatefulWidget {
  const MilestoneActionSheet({
    super.key,
    required this.goal,
    required this.tier,
    required this.onNavigateToTab,
  });

  final GoalSummary goal;
  final String tier;
  final ValueChanged<int> onNavigateToTab;

  @override
  ConsumerState<MilestoneActionSheet> createState() =>
      _MilestoneActionSheetState();
}

class _MilestoneActionSheetState extends ConsumerState<MilestoneActionSheet> {
  MilestoneSuggestionSet? _suggestions;
  String? _error;
  bool _loading = true;
  final Set<int> _addedTasks = {};
  final Set<int> _addedPractices = {};
  final Set<String> _addingKeys = {};

  String get _milestoneTitle => widget.goal.titleForTier(widget.tier);
  String get _milestoneDescription => widget.goal.descriptionForTier(widget.tier);
  double get _progress => widget.goal.progressForTier(widget.tier);

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
  }

  Future<void> _loadSuggestions() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final result = await ref.read(aiRepositoryProvider).generateMilestoneActions(
            goalTitle: widget.goal.title,
            goalWhy: widget.goal.why,
            milestoneType: widget.tier,
            milestoneTitle: _milestoneTitle,
            milestoneDescription: _milestoneDescription,
            progress: _progress,
          );
      if (!mounted) return;
      setState(() {
        _suggestions = result;
        _loading = false;
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      final cleanMsg = ApiClient.sanitizeMessage(
        error.message,
        statusCode: error.statusCode,
      );
      final cleanDetails = error.details != null && error.details!.isNotEmpty
          ? ApiClient.sanitizeMessage(error.details)
          : null;
      setState(() {
        _error = (cleanDetails != null && cleanDetails != cleanMsg)
            ? '$cleanMsg $cleanDetails'
            : cleanMsg;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load AI suggestions right now. Please try again.';
        _loading = false;
      });
    }
  }

  Future<void> _addSuggestion(
    String kind,
    int index,
    MilestoneActionSuggestion suggestion,
  ) async {
    final key = '$kind:$index';
    if (_addingKeys.contains(key)) return;
    if ((kind == 'task' && _addedTasks.contains(index)) ||
        (kind == 'practice' && _addedPractices.contains(index))) {
      return;
    }
    _addingKeys.add(key);
    try {
      await ref.read(authControllerProvider.notifier).addMilestoneSuggestion(
            goalId: widget.goal.id,
            milestoneType: widget.tier,
            milestoneTitle: _milestoneTitle,
            kind: kind,
            suggestion: suggestion,
          );
      if (!mounted) return;
      setState(() {
        if (kind == 'task') {
          _addedTasks.add(index);
        } else {
          _addedPractices.add(index);
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            kind == 'task'
                ? 'Milestone task added to your To-Do list.'
                : 'Milestone practice session added to Practice.',
          ),
        ),
      );
    } finally {
      _addingKeys.remove(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.78,
        minChildSize: 0.45,
        maxChildSize: 0.94,
        builder: (context, scrollController) {
          return Container(
            decoration: BoxDecoration(
              color: context.fp.card,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: FocusPathColors.borderLine,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.goal.title.toUpperCase(),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: FocusPathColors.webDeepGreen,
                              letterSpacing: 1.3,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _milestoneTitle,
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  _milestoneDescription,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: FocusPathColors.mutedInk,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FocusPathProgressBar(value: _progress / 100),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${_progress.round()}% complete',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: FocusPathColors.webDeepGreen,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: context.fp.subtleSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.fp.xpBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.auto_awesome_rounded,
                            size: 18,
                            color: FocusPathColors.webDeepGreen,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'AI Milestone Suggestions',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          if (!_loading)
                            IconButton(
                              onPressed: _loadSuggestions,
                              icon: const Icon(Icons.refresh_rounded, size: 18),
                              tooltip: 'Refresh suggestions',
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (_loading)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          child: Row(
                            children: [
                              const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: FocusPathColors.primaryGreen,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  'Preparing goal-specific tasks and practice sessions…',
                                  style: theme.textTheme.bodySmall,
                                ),
                              ),
                            ],
                          ),
                        )
                      else if (_error != null)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'AI suggestions unavailable: $_error',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: FocusPathColors.errorCoral,
                              ),
                            ),
                            const SizedBox(height: 10),
                            FocusPathButton(
                              label: 'Try again',
                              icon: Icons.refresh_rounded,
                              variant: FocusPathButtonVariant.secondary,
                              compact: true,
                              onPressed: _loadSuggestions,
                            ),
                          ],
                        )
                      else if (_suggestions != null) ...[
                        if (_suggestions!.tasks.isNotEmpty) ...[
                          Text(
                            'Suggested Tasks',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: FocusPathColors.webDeepGreen,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (var i = 0; i < _suggestions!.tasks.length; i++)
                            _SuggestionRow(
                              suggestion: _suggestions!.tasks[i],
                              isAdded: _addedTasks.contains(i),
                              addLabel: 'Add task',
                              onAdd: () => _addSuggestion(
                                'task',
                                i,
                                _suggestions!.tasks[i],
                              ),
                            ),
                        ],
                        if (_suggestions!.practices.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            'Suggested Practice Sessions',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: FocusPathColors.webDeepGreen,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (var i = 0;
                              i < _suggestions!.practices.length;
                              i++)
                            _SuggestionRow(
                              suggestion: _suggestions!.practices[i],
                              isAdded: _addedPractices.contains(i),
                              addLabel: 'Add session',
                              onAdd: () => _addSuggestion(
                                'practice',
                                i,
                                _suggestions!.practices[i],
                              ),
                            ),
                        ],
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FocusPathButton(
                      label: 'Open To-Do tab',
                      icon: Icons.checklist_rounded,
                      variant: FocusPathButtonVariant.secondary,
                      compact: true,
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onNavigateToTab(2);
                      },
                    ),
                    FocusPathButton(
                      label: 'Open Practice tab',
                      icon: Icons.school_outlined,
                      variant: FocusPathButtonVariant.ghost,
                      compact: true,
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onNavigateToTab(3);
                      },
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({
    required this.suggestion,
    required this.isAdded,
    required this.addLabel,
    required this.onAdd,
  });

  final MilestoneActionSuggestion suggestion;
  final bool isAdded;
  final String addLabel;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: FocusPathColors.borderLine),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            suggestion.title,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            suggestion.description,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  FocusPathPriorityBadge(priority: suggestion.priority),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.schedule_rounded,
                    size: 14,
                    color: FocusPathColors.mutedInk,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${suggestion.duration} min',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              FocusPathButton(
                label: isAdded ? 'Added' : addLabel,
                icon: isAdded ? Icons.check_rounded : Icons.add_rounded,
                variant: isAdded
                    ? FocusPathButtonVariant.secondary
                    : FocusPathButtonVariant.primary,
                compact: true,
                onPressed: isAdded ? null : onAdd,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
