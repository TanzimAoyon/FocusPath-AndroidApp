import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../../core/widgets/focuspath_components.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../goals/presentation/goals_screen.dart';
import '../../home/presentation/home_screen.dart';
import '../../partners/presentation/partner_controller.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../state/domain/app_state_model.dart';
import 'widgets/focuspath_brand_mark.dart';
import 'widgets/top_status_pills.dart';

/// Primary 5-tab mobile navigation shell (Home, Goals, To-Do, Practice, Profile).
///
/// Phase 2 wires interactive Home, 7-stage Roadmap, Goal Creation + AI Roadmaps,
/// Sequential Milestones + AI Suggestions, Co-Op Study Partners, and Profile Progression.
/// Full To-Do/Practice scheduling, Daily Plan, and Focus Shield countdown timer
/// are scheduled for Phase 3. Mentor Mode is strictly excluded.
class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      final session = ref.read(authControllerProvider);
      if (!session.isGuest && (session.account?.isAuthenticated ?? false)) {
        ref.read(partnerControllerProvider.notifier).loadOverview();
      }
    });
  }

  void _navigateToTab(int index) {
    if (index == _selectedIndex) return;
    setState(() => _selectedIndex = index);
    if (index == 1) {
      final session = ref.read(authControllerProvider);
      if (!session.isGuest && (session.account?.isAuthenticated ?? false)) {
        ref.read(partnerControllerProvider.notifier).loadOverview();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider);
    final appState = session.appState;

    final tabs = <Widget>[
      HomeScreen(onNavigateToTab: _navigateToTab),
      GoalsScreen(onNavigateToTab: _navigateToTab),
      _Phase3TodosPreviewTab(
        appState: appState,
        onOpenGoals: () => _navigateToTab(1),
      ),
      _Phase3PracticePreviewTab(
        appState: appState,
        onOpenGoals: () => _navigateToTab(1),
      ),
      const ProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: FocusPathColors.creamBackground,
      appBar: AppBar(
        backgroundColor: FocusPathColors.creamBackground,
        titleSpacing: 16,
        title: const FocusPathBrandMark(size: 34),
        actions: [
          if (session.isSyncingState)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: FocusPathColors.primaryGreen,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 14),
            child: TopStatusPills(
              streak: appState.streak,
              xp: appState.xp,
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: tabs,
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: FocusPathColors.borderLine)),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: _navigateToTab,
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.flag_outlined),
              selectedIcon: Icon(Icons.flag_rounded),
              label: 'Goals',
            ),
            NavigationDestination(
              icon: Icon(Icons.checklist_outlined),
              selectedIcon: Icon(Icons.checklist_rounded),
              label: 'To-Do',
            ),
            NavigationDestination(
              icon: Icon(Icons.school_outlined),
              selectedIcon: Icon(Icons.school_rounded),
              label: 'Practice',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}

/// Shows live tasks synced from state / added via Milestone AI Suggestions.
/// Full To-Do creation, time-window filters, reminders, and Focus Shield launch arrive in Phase 3.
class _Phase3TodosPreviewTab extends StatelessWidget {
  const _Phase3TodosPreviewTab({
    required this.appState,
    required this.onOpenGoals,
  });

  final FocusPathAppState appState;
  final VoidCallback onOpenGoals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        const FocusPathHeroBanner(
          eyebrow: 'Your task centre',
          title: 'Plan it. Prioritise it. Finish it.',
          description:
              'Tasks added from AI Milestone Suggestions appear here immediately. Full To-Do creation, time-window filters, exact Android reminders, and Focus Shield time blocks arrive in Phase 3.',
          icon: Icons.checklist_rounded,
        ),
        const SizedBox(height: 16),
        if (appState.todos.isEmpty)
          FocusPathEmptyState(
            icon: Icons.checklist_rounded,
            title: 'Your To-Do list is clear',
            subtitle:
                'Tap any unlocked milestone on the Goals tab to generate AI task suggestions and add them here.',
            action: FocusPathButton(
              label: 'Explore Goals & Milestones',
              icon: Icons.flag_outlined,
              variant: FocusPathButtonVariant.secondary,
              compact: true,
              onPressed: onOpenGoals,
            ),
          )
        else
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Synced tasks',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    FocusPathBadge(
                      label: '${appState.openTodoCount} open',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final item in appState.todos) _SyncedTaskCard(item: item),
              ],
            ),
          ),
      ],
    );
  }
}

class _SyncedTaskCard extends StatelessWidget {
  const _SyncedTaskCard({required this.item});

  final Map<String, dynamic> item;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final done = item['done'] == true;
    final notes = (item['notes'] ?? '').toString().trim();
    final priority = (item['priority'] ?? 'medium').toString();
    final duration = item['duration'] ?? 25;
    final date = (item['date'] ?? '').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFF5FAF1) : FocusPathColors.cardSurface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: FocusPathColors.borderLine),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                done
                    ? Icons.check_circle_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: done
                    ? FocusPathColors.freshLeafGreen
                    : FocusPathColors.mutedInk,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (item['title'] ?? 'Untitled task').toString(),
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        decoration: done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (notes.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(notes, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              FocusPathPriorityBadge(priority: priority),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              if (date.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 13,
                      color: FocusPathColors.subtleMuted,
                    ),
                    const SizedBox(width: 4),
                    Text(date, style: theme.textTheme.bodySmall),
                  ],
                ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.timer_outlined,
                    size: 13,
                    color: FocusPathColors.subtleMuted,
                  ),
                  const SizedBox(width: 4),
                  Text('$duration min', style: theme.textTheme.bodySmall),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Shows live practice sessions synced from state / added via Milestone AI Suggestions.
/// Full Practice Studio scheduling & Focus Shield countdown arrive in Phase 3.
class _Phase3PracticePreviewTab extends StatelessWidget {
  const _Phase3PracticePreviewTab({
    required this.appState,
    required this.onOpenGoals,
  });

  final FocusPathAppState appState;
  final VoidCallback onOpenGoals;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: [
        const FocusPathHeroBanner(
          eyebrow: 'Practice studio',
          title: 'Make practice a session, not a checkbox.',
          description:
              'Practice sessions added from AI Milestone Suggestions appear here live. Full cadence presets, session timers, and Focus Shield strict lock arrive in Phase 3.',
          icon: Icons.school_outlined,
        ),
        const SizedBox(height: 16),
        if (appState.practices.isEmpty)
          FocusPathEmptyState(
            icon: Icons.school_outlined,
            title: 'No practice sessions yet',
            subtitle:
                'Tap any unlocked milestone on the Goals tab to add tailored AI practice sessions here.',
            action: FocusPathButton(
              label: 'Explore Goals & Milestones',
              icon: Icons.flag_outlined,
              variant: FocusPathButtonVariant.secondary,
              compact: true,
              onPressed: onOpenGoals,
            ),
          )
        else
          FocusPathCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Synced practice sessions',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    FocusPathBadge(
                      label: '${appState.practices.length} total',
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (final item in appState.practices)
                  Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: FocusPathColors.cardSurface,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: FocusPathColors.borderLine),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.auto_awesome_outlined,
                              size: 18,
                              color: FocusPathColors.webDeepGreen,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                (item['title'] ?? 'Practice session').toString(),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            FocusPathPriorityBadge(
                              priority: (item['priority'] ?? 'medium').toString(),
                            ),
                          ],
                        ),
                        if ((item['plan'] ?? '').toString().trim().isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Text(
                            item['plan'].toString(),
                            style: theme.textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              Icons.repeat_rounded,
                              size: 13,
                              color: FocusPathColors.subtleMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${item['cadence'] ?? 'daily'} · ${item['duration'] ?? 25} min',
                              style: theme.textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
