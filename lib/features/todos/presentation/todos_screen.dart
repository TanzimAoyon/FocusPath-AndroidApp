import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/app_settings_controller.dart';
import '../../../core/services/calendar_export_service.dart';
import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../focus_shield/presentation/focus_shield_screen.dart';
import '../../state/domain/app_state_model.dart';

/// Full interactive To-Do screen mirroring `#view-todos` in `Frontend/index.html`.
/// Supports personal manual To-Dos alongside AI milestone tasks, with full CRUD,
/// interactive completion checkboxes (+15 XP + milestone/goal progress), filters,
/// Android local reminders, and Focus Shield time blocks.
class TodosScreen extends ConsumerStatefulWidget {
  const TodosScreen({super.key});

  @override
  ConsumerState<TodosScreen> createState() => _TodosScreenState();
}

class _TodosScreenState extends ConsumerState<TodosScreen> {
  final _titleController = TextEditingController();
  final _notesController = TextEditingController();
  String _priority = 'medium';
  String _date = FocusPathAppState.todayKey();
  String _time = '';
  int _duration = 25;
  bool _reminder = true;
  bool _saving = false;
  String? _selectedGoalId;
  bool _goalInitialized = false;
  String _filter = 'today';

  static const _filters = [
    ('today', 'Today'),
    ('tomorrow', 'Tomorrow'),
    ('week', 'This week'),
    ('nextweek', 'Next week'),
    ('all', 'All tasks'),
    ('history', 'Completed'),
  ];

  static const _durations = [10, 15, 25, 40, 50, 60, 90];

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final initial = DateTime.tryParse(_date) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    setState(() => _date = FocusPathAppState.formatDateKey(picked));
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked == null) return;
    final formatted =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    setState(() => _time = formatted);
  }

  Future<void> _createTodo() async {
    if (_saving) return;
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a task name first.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(authControllerProvider.notifier).createTodo(
            title: title,
            priority: _priority,
            date: _date,
            time: _time,
            duration: _duration,
            notes: _notesController.text.trim(),
            reminder: _reminder,
            goalId: _selectedGoalId,
          );
      if (!mounted) return;
      _titleController.clear();
      _notesController.clear();
      setState(() => _time = '');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _reminder
                ? 'Task saved and Android reminder scheduled.'
                : 'Task saved to your To-Do list.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _toggleTodo(Map<String, dynamic> task, bool done) async {
    final id = (task['id'] ?? '').toString();
    final feedback =
        await ref.read(authControllerProvider.notifier).toggleTodo(id, done);
    if (!mounted) return;
    if (done && feedback != null) {
      final sfxEnabled = ref.read(appSettingsProvider).soundEffectsEnabled;
      ref.read(soundEffectsServiceProvider).playTaskDone(enabled: sfxEnabled);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            feedback.xpEarned > 0
                ? 'Task completed! +${feedback.xpEarned} XP earned.'
                : 'Task marked completed.',
          ),
        ),
      );
      if (feedback.unlockedStage != null) {
        await showStageUnlockedDialog(context, feedback.unlockedStage!);
      }
    }
  }

  Future<void> _editTodo(
    Map<String, dynamic> task,
    List<GoalSummary> goals,
  ) async {
    final titleCtrl = TextEditingController(
      text: (task['title'] ?? '').toString(),
    );
    final notesCtrl = TextEditingController(
      text: (task['notes'] ?? '').toString(),
    );
    var priority = (task['priority'] ?? 'medium').toString();
    if (!const ['high', 'medium', 'low'].contains(priority)) {
      priority = 'medium';
    }
    var date = (task['date'] ?? FocusPathAppState.todayKey()).toString();
    var time = (task['time'] ?? '').toString();
    var duration = (task['duration'] as num?)?.toInt() ?? 25;
    if (!_durations.contains(duration)) duration = 25;
    var reminder = task['reminder'] == true;
    String? goalId = task['goalId']?.toString();
    if (goalId != null && !goals.any((g) => g.id == goalId)) {
      goalId = null;
    }

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(sheetCtx).viewInsets.bottom,
                ),
                child: Container(
                  decoration: BoxDecoration(
                    color: Theme.of(sheetCtx).colorScheme.surface,
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Edit task',
                                style: Theme.of(sheetCtx)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w900),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.of(sheetCtx).pop(false),
                              icon: const Icon(Icons.close_rounded),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: titleCtrl,
                          maxLength: 180,
                          decoration: const InputDecoration(
                            labelText: 'Task',
                            counterText: '',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                isExpanded: true,
                                initialValue: priority,
                                decoration:
                                    const InputDecoration(labelText: 'Priority'),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'high',
                                    child: Text('High'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'medium',
                                    child: Text('Medium'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'low',
                                    child: Text('Low'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setSheetState(() => priority = v);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                isExpanded: true,
                                initialValue: duration,
                                decoration: const InputDecoration(
                                  labelText: 'Duration',
                                ),
                                items: _durations
                                    .map(
                                      (m) => DropdownMenuItem(
                                        value: m,
                                        child: Text('$m min'),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v != null) {
                                    setSheetState(() => duration = v);
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showDatePicker(
                                    context: sheetCtx,
                                    initialDate:
                                        DateTime.tryParse(date) ?? DateTime.now(),
                                    firstDate: DateTime(2020),
                                    lastDate: DateTime(2035),
                                  );
                                  if (picked != null) {
                                    setSheetState(
                                      () => date = FocusPathAppState.formatDateKey(
                                        picked,
                                      ),
                                    );
                                  }
                                },
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Date',
                                  ),
                                  child: Text(date),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: InkWell(
                                onTap: () async {
                                  final picked = await showTimePicker(
                                    context: sheetCtx,
                                    initialTime: TimeOfDay.now(),
                                  );
                                  if (picked != null) {
                                    setSheetState(() {
                                      time =
                                          '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
                                    });
                                  }
                                },
                                child: InputDecorator(
                                  decoration: const InputDecoration(
                                    labelText: 'Start time',
                                  ),
                                  child: Text(time.isNotEmpty ? time : 'Any time'),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: notesCtrl,
                          maxLines: 2,
                          decoration: const InputDecoration(labelText: 'Notes'),
                        ),
                        const SizedBox(height: 10),
                        _CheckboxTile(
                          value: reminder,
                          title: 'Schedule Android reminder',
                          subtitle:
                              'Receive a local notification for this task.',
                          onChanged: (v) => setSheetState(() => reminder = v),
                        ),
                        const SizedBox(height: 16),
                        FocusPathButton(
                          label: 'Save changes',
                          icon: Icons.check_rounded,
                          expand: true,
                          onPressed: () {
                            if (titleCtrl.text.trim().isEmpty) return;
                            Navigator.of(sheetCtx).pop(true);
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      await ref.read(authControllerProvider.notifier).updateTodo(
            id: (task['id'] ?? '').toString(),
            title: titleCtrl.text.trim(),
            priority: priority,
            date: date,
            time: time,
            duration: duration,
            notes: notesCtrl.text.trim(),
            reminder: reminder,
            goalId: goalId,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Task updated.')),
        );
      }
    }

    // Dispose after bottom sheet pop transition completes so exiting TextFields never touch disposed controllers.
    Future<void>.delayed(const Duration(milliseconds: 350), () {
      titleCtrl.dispose();
      notesCtrl.dispose();
    });
  }

  bool _matchesFilter(Map<String, dynamic> task, String filter) {
    final done = task['done'] == true;
    if (filter == 'history') return done;
    if (done) return false;
    if (filter == 'all') return true;

    final today = FocusPathAppState.todayKey();
    final tomorrow = FocusPathAppState.plusDaysKey(1);
    final taskDate = (task['date'] ?? today).toString();
    if (filter == 'today') return taskDate == today;
    if (filter == 'tomorrow') return taskDate == tomorrow;

    final parsed =
        DateTime.tryParse('${taskDate}T12:00:00') ?? DateTime.now();
    final now = DateTime.now();
    final startOfWeek = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: now.weekday - 1));
    if (filter == 'week') {
      final end = startOfWeek.add(const Duration(days: 7));
      return !parsed.isBefore(startOfWeek) && parsed.isBefore(end);
    }
    if (filter == 'nextweek') {
      final nextStart = startOfWeek.add(const Duration(days: 7));
      final nextEnd = nextStart.add(const Duration(days: 7));
      return !parsed.isBefore(nextStart) && parsed.isBefore(nextEnd);
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider);
    final appState = session.appState;
    final goals = appState.goals;
    final theme = Theme.of(context);

    if (!_goalInitialized) {
      _selectedGoalId = appState.activeGoal?.id;
      _goalInitialized = true;
    } else if (_selectedGoalId != null &&
        !goals.any((g) => g.id == _selectedGoalId)) {
      _selectedGoalId = null;
    }

    final filtered =
        appState.todos.where((t) => _matchesFilter(t, _filter)).toList();

    return RefreshIndicator(
      color: FocusPathColors.primaryGreen,
      onRefresh: () =>
          ref.read(authControllerProvider.notifier).refreshRemoteState(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const FocusPathHeroBanner(
            eyebrow: 'Your task centre',
            title: 'Plan it. Prioritise it. Finish it.',
            description:
                'Add personal To-Dos or AI milestone tasks, check them off to earn +15 XP and advance your goals, or start a Focus Shield time block.',
            icon: Icons.checklist_rounded,
          ),
          const SizedBox(height: 16),
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.add_task_rounded,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Create a task',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    FocusPathBadge(label: '${appState.openTodoCount} open'),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _titleController,
                  maxLength: 180,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Task',
                    hintText: 'What do you need to do?',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        initialValue: _priority,
                        decoration: const InputDecoration(labelText: 'Priority'),
                        items: const [
                          DropdownMenuItem(
                            value: 'high',
                            child: Text(
                              'High — must do',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'medium',
                            child: Text(
                              'Medium — important',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'low',
                            child: Text(
                              'Low — optional',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          if (v != null) setState(() => _priority = v);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        isExpanded: true,
                        initialValue: _duration,
                        decoration: const InputDecoration(
                          labelText: 'Time block',
                        ),
                        items: _durations
                            .map(
                              (m) => DropdownMenuItem(
                                value: m,
                                child: Text('$m min'),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _duration = v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(14),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Date',
                            suffixIcon:
                                Icon(Icons.calendar_today_outlined, size: 18),
                          ),
                          child: Text(_date),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: _pickTime,
                        borderRadius: BorderRadius.circular(14),
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Start time',
                            suffixIcon: Icon(Icons.schedule_outlined, size: 18),
                          ),
                          child: Text(_time.isNotEmpty ? _time : 'Any time'),
                        ),
                      ),
                    ),
                  ],
                ),
                if (goals.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: _selectedGoalId,
                    decoration: const InputDecoration(
                      labelText: 'Link to goal (optional)',
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Personal task (no linked goal)'),
                      ),
                      for (final goal in goals)
                        DropdownMenuItem<String?>(
                          value: goal.id,
                          child: Text(
                            goal.title,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _selectedGoalId = v),
                  ),
                ],
                const SizedBox(height: 12),
                TextField(
                  controller: _notesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Notes (optional)',
                    hintText: 'Small steps, materials, or details…',
                  ),
                ),
                const SizedBox(height: 12),
                _CheckboxTile(
                  value: _reminder,
                  title: 'Remind me on Android',
                  subtitle:
                      'Schedules a local notification at the task date and time.',
                  onChanged: (v) => setState(() => _reminder = v),
                ),
                const SizedBox(height: 14),
                FocusPathButton(
                  label: 'Save task',
                  icon: Icons.add_rounded,
                  isLoading: _saving,
                  onPressed: _createTodo,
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
                      Icons.calendar_month_outlined,
                      size: 20,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Task schedule',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in _filters)
                      InkWell(
                        onTap: () => setState(() => _filter = entry.$1),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: _filter == entry.$1
                                ? FocusPathColors.paleSage
                                : FocusPathColors.cardSurface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _filter == entry.$1
                                  ? FocusPathColors.freshLeafGreen
                                  : FocusPathColors.borderLine,
                            ),
                          ),
                          child: Text(
                            entry.$2,
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: FocusPathColors.webDeepGreen,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (filtered.isEmpty)
                  const FocusPathEmptyState(
                    icon: Icons.checklist_rounded,
                    title: 'No tasks in this view',
                    subtitle:
                        'Add a personal task above, choose another date filter, or add AI suggestions from an unlocked Goal milestone.',
                  )
                else
                  for (final task in filtered)
                    _TodoTaskCard(
                      task: task,
                      onToggle: (done) => _toggleTodo(task, done),
                      onStartFocus: () => launchFocusShield(
                        context,
                        taskTitle: (task['title'] ?? 'Focus block').toString(),
                        durationMinutes:
                            (task['duration'] as num?)?.toInt() ?? 25,
                        linkedItemId: task['id']?.toString(),
                        linkedItemType: 'task',
                      ),
                      onRemind: () async {
                        final res = await ref
                            .read(authControllerProvider.notifier)
                            .scheduleTodoReminder(
                              (task['id'] ?? '').toString(),
                            );
                        if (!context.mounted) return;
                        final message = !res.permissionGranted
                            ? 'Allow notification permission in Android settings for reminders.'
                            : res.scheduled
                                ? (res.usedExactAlarm
                                    ? 'Exact Android reminder scheduled.'
                                    : 'Reminder scheduled (inexact mode).')
                                : 'Could not schedule reminder on this device.';
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(message)),
                        );
                      },
                      onAddToCalendar: () async {
                        final opened = await ref
                            .read(calendarExportServiceProvider)
                            .exportTodo(task);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              opened
                                  ? 'Opening Calendar with task details...'
                                  : 'No calendar app available on this device.',
                            ),
                          ),
                        );
                      },
                      onEdit: () => _editTodo(task, goals),
                      onDelete: () async {
                        await ref
                            .read(authControllerProvider.notifier)
                            .deleteTodo((task['id'] ?? '').toString());
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Task deleted.')),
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

class _TodoTaskCard extends StatelessWidget {
  const _TodoTaskCard({
    required this.task,
    required this.onToggle,
    required this.onStartFocus,
    required this.onRemind,
    required this.onAddToCalendar,
    required this.onEdit,
    required this.onDelete,
  });

  final Map<String, dynamic> task;
  final ValueChanged<bool> onToggle;
  final VoidCallback onStartFocus;
  final VoidCallback onRemind;
  final VoidCallback onAddToCalendar;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = task['done'] == true;
    final title = (task['title'] ?? 'Untitled task').toString();
    final notes = (task['notes'] ?? '').toString().trim();
    final priority = (task['priority'] ?? 'medium').toString();
    final date = (task['date'] ?? '').toString();
    final time = (task['time'] ?? '').toString();
    final duration = (task['duration'] as num?)?.toInt() ?? 25;
    final milestoneTitle = (task['milestoneTitle'] ?? '').toString().trim();

    final id = (task['id'] ?? title).toString();
    return Dismissible(
      key: ValueKey<String>('todo_$id'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => onDelete(),
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: FocusPathColors.errorSurface,
          borderRadius: BorderRadius.circular(15),
          border: Border.all(
            color: FocusPathColors.errorCoral.withValues(alpha: 0.35),
          ),
        ),
        alignment: Alignment.centerRight,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.delete_outline_rounded,
              color: FocusPathColors.errorCoral,
              size: 20,
            ),
            SizedBox(width: 6),
            Text(
              'Delete',
              style: TextStyle(
                color: FocusPathColors.errorCoral,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
      ),
      child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: done ? context.fp.completedSurface : context.fp.card,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: done
              ? FocusPathColors.freshLeafGreen.withValues(alpha: 0.45)
              : context.fp.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _FocusPathCheckbox(
                value: done,
                semanticLabel: 'Complete task $title',
                onChanged: onToggle,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        decoration: done ? TextDecoration.lineThrough : null,
                        color: done
                            ? context.fp.mutedInk
                            : context.fp.ink,
                      ),
                    ),
                    if (notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        notes,
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FocusPathPriorityBadge(priority: priority),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _MetaChip(
                icon: Icons.calendar_today_outlined,
                text: date.isNotEmpty ? date : 'No date',
              ),
              _MetaChip(
                icon: Icons.schedule_outlined,
                text: time.isNotEmpty ? time : 'Any time',
              ),
              _MetaChip(
                icon: Icons.timer_outlined,
                text: '$duration min',
              ),
              if (milestoneTitle.isNotEmpty)
                FocusPathBadge(
                  label: milestoneTitle,
                  icon: Icons.auto_awesome_outlined,
                ),
              if (done)
                const FocusPathBadge(
                  label: 'Completed',
                  icon: Icons.check_rounded,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (!done)
                FocusPathButton(
                  label: 'Start time block',
                  icon: Icons.play_arrow_rounded,
                  compact: true,
                  onPressed: onStartFocus,
                ),
              if (!done)
                FocusPathButton(
                  label: 'Set reminder',
                  icon: Icons.notifications_outlined,
                  variant: FocusPathButtonVariant.secondary,
                  compact: true,
                  onPressed: onRemind,
                ),
              FocusPathButton(
                label: 'Add to Calendar',
                icon: Icons.event_available_outlined,
                variant: FocusPathButtonVariant.ghost,
                compact: true,
                onPressed: onAddToCalendar,
              ),
              FocusPathButton(
                label: 'Edit',
                icon: Icons.edit_outlined,
                variant: FocusPathButtonVariant.ghost,
                compact: true,
                onPressed: onEdit,
              ),
              FocusPathButton(
                label: 'Delete',
                icon: Icons.delete_outline_rounded,
                variant: FocusPathButtonVariant.ghost,
                compact: true,
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
      ),
    );
  }
}

class _FocusPathCheckbox extends StatelessWidget {
  const _FocusPathCheckbox({
    required this.value,
    required this.semanticLabel,
    required this.onChanged,
  });

  final bool value;
  final String semanticLabel;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: value,
      label: semanticLabel,
      child: InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          width: 24,
          height: 24,
          margin: const EdgeInsets.only(top: 1),
          decoration: BoxDecoration(
            color: value
                ? FocusPathColors.freshLeafGreen
                : FocusPathColors.cardSurface,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(
              color: value
                  ? FocusPathColors.freshLeafGreen
                  : const Color(0xFFC7D7C3),
              width: 2,
            ),
          ),
          alignment: Alignment.center,
          child: value
              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
              : null,
        ),
      ),
    );
  }
}

class _CheckboxTile extends StatelessWidget {
  const _CheckboxTile({
    required this.value,
    required this.title,
    required this.subtitle,
    required this.onChanged,
  });

  final bool value;
  final String title;
  final String subtitle;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(13),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: FocusPathColors.cardSurface,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: FocusPathColors.borderLine),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _FocusPathCheckbox(
              value: value,
              semanticLabel: title,
              onChanged: onChanged,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: FocusPathColors.subtleMuted),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(fontSize: 11.5),
        ),
      ],
    );
  }
}
