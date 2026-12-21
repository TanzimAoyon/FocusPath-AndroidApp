import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../state/domain/app_state_model.dart';
import 'widgets/focuspath_brand_mark.dart';
import 'widgets/top_status_pills.dart';

/// Phase 1 primary 5-tab mobile navigation shell (Home, Goals, To-Do, Practice, Profile).
///
/// Reflects either:
/// - Clean empty state for brand-new authenticated accounts (or hydrated remote state), OR
/// - Local-only Guest Mode demo state.
///
/// Mentor Mode is intentionally excluded; Co-Op Study Partner hooks are preserved.
class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider);
    final appState = session.appState;

    final tabs = <Widget>[
      _HomeOverviewTab(session: session),
      _GoalsPlaceholderTab(appState: appState, isGuest: session.isGuest),
      _TodosPlaceholderTab(appState: appState),
      _PracticePlaceholderTab(appState: appState),
      _ProfileTab(session: session),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const FocusPathBrandMark(size: 34),
        actions: [
          if (session.isSyncingState)
            const Padding(
              padding: EdgeInsets.only(right: 8),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => setState(() => _selectedIndex = index),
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
    );
  }
}

class _HomeOverviewTab extends ConsumerWidget {
  const _HomeOverviewTab({required this.session});

  final AuthSessionState session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final appState = session.appState;
    final displayName = appState.profile.name.isNotEmpty
        ? appState.profile.name
        : (session.account?.name ?? 'Learner');
    final activeGoal = appState.activeGoal;

    return RefreshIndicator(
      color: FocusPathColors.primaryGreen,
      onRefresh: () =>
          ref.read(authControllerProvider.notifier).refreshRemoteState(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          if (session.isGuest) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: FocusPathColors.streakBackground,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: FocusPathColors.streakBorder),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.offline_pin_outlined,
                    color: FocusPathColors.streakForeground,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Guest Mode — sample data stays on this device and is not synced.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: FocusPathColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        ref.read(authControllerProvider.notifier).signOut(),
                    child: const Text('Sign in'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  FocusPathColors.heroGradientStart,
                  FocusPathColors.heroGradientEnd,
                ],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: FocusPathColors.borderLine),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'ONE STEP AT A TIME',
                  style: theme.textTheme.labelSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  'Welcome, $displayName',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  activeGoal != null
                      ? 'Active goal: ${activeGoal.title}'
                      : 'Your account starts clean with 0 goals, 0 XP, and 0 streak. Create your first goal to begin your roadmap.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: FocusPathColors.mutedInk,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _MetricTile(
                  value: '${appState.completedStages.length}/7',
                  label: 'Roadmap stages',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  value: '${appState.goals.length}',
                  label: 'Active goals',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricTile(
                  value: '${appState.minutesTarget} min',
                  label: 'Focus target',
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        color: FocusPathColors.primaryGreen,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Android Native Hooks Ready',
                        style: theme.textTheme.titleMedium,
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Local notification channels and Focus Shield Android Lock Task hooks are configured for Phase 2 timers, reminders, and study partner alerts.',
                    style: theme.textTheme.bodySmall,
                  ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          final granted = await ref
                              .read(notificationServiceProvider)
                              .requestAndroidPermissions();
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                granted
                                    ? 'Android notifications enabled for FocusPath.'
                                    : 'Notification permission can be enabled in Android settings.',
                              ),
                            ),
                          );
                        },
                        icon: const Icon(Icons.notifications_active_outlined, size: 18),
                        label: const Text('Enable notifications'),
                      ),
                      Chip(
                        avatar: const Icon(
                          Icons.lock_clock_outlined,
                          size: 16,
                          color: FocusPathColors.deepForestGreen,
                        ),
                        label: const Text('Focus Shield Bridge Ready'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _GoalsPlaceholderTab extends StatelessWidget {
  const _GoalsPlaceholderTab({
    required this.appState,
    required this.isGuest,
  });

  final FocusPathAppState appState;
  final bool isGuest;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (appState.goals.isEmpty) {
      return _EmptySectionView(
        icon: Icons.flag_outlined,
        title: 'No goals yet',
        subtitle:
            'Your authenticated account starts cleanly at 0 goals. Phase 2 will unlock AI 3-tier roadmaps and Co-Op Study Partner invites here.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: appState.goals.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final goal = appState.goals[index];
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(goal.title, style: theme.textTheme.titleMedium),
                    ),
                    if (goal.isSharedGoal)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: FocusPathColors.sharedGoalBg,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'Shared Goal',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: FocusPathColors.sharedGoalFg,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                  ],
                ),
                if (goal.why.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(goal.why, style: theme.textTheme.bodySmall),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    Chip(
                      label: Text('Short ${goal.shortProgress.round()}%'),
                    ),
                    Chip(
                      avatar: goal.isMidUnlocked
                          ? null
                          : const Icon(Icons.lock_outline, size: 15),
                      label: Text('Mid ${goal.midProgress.round()}%'),
                    ),
                    Chip(
                      avatar: goal.isLongUnlocked
                          ? null
                          : const Icon(Icons.lock_outline, size: 15),
                      label: Text('Long ${goal.longProgress.round()}%'),
                    ),
                  ],
                ),
                if (isGuest) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Sign in to invite a Study Partner to this goal.',
                    style: theme.textTheme.bodySmall?.copyWith(fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TodosPlaceholderTab extends StatelessWidget {
  const _TodosPlaceholderTab({required this.appState});

  final FocusPathAppState appState;

  @override
  Widget build(BuildContext context) {
    if (appState.todos.isEmpty) {
      return const _EmptySectionView(
        icon: Icons.checklist_rounded,
        title: 'Your To-Do list is clear',
        subtitle:
            'Add milestone tasks, schedule Android reminders, and launch Focus Shield time blocks in Phase 2.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: appState.todos.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = appState.todos[index];
        final done = item['done'] == true;
        return Card(
          child: ListTile(
            leading: Icon(
              done ? Icons.check_circle_rounded : Icons.radio_button_unchecked,
              color: done
                  ? FocusPathColors.primaryGreen
                  : FocusPathColors.mutedInk,
            ),
            title: Text(
              (item['title'] ?? 'Untitled task').toString(),
              style: TextStyle(
                decoration: done ? TextDecoration.lineThrough : null,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text('${item['duration'] ?? 25} min'),
          ),
        );
      },
    );
  }
}

class _PracticePlaceholderTab extends StatelessWidget {
  const _PracticePlaceholderTab({required this.appState});

  final FocusPathAppState appState;

  @override
  Widget build(BuildContext context) {
    if (appState.practices.isEmpty) {
      return const _EmptySectionView(
        icon: Icons.school_outlined,
        title: 'No practice sessions scheduled',
        subtitle:
            'Repeatable skill-building sessions and AI milestone practice plans arrive in Phase 2.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: appState.practices.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final item = appState.practices[index];
        return Card(
          child: ListTile(
            leading: const Icon(
              Icons.auto_awesome_outlined,
              color: FocusPathColors.primaryGreen,
            ),
            title: Text(
              (item['title'] ?? 'Practice session').toString(),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${item['cadence'] ?? 'daily'} · ${item['duration'] ?? 25} min',
            ),
          ),
        );
      },
    );
  }
}

class _ProfileTab extends ConsumerWidget {
  const _ProfileTab({required this.session});

  final AuthSessionState session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final profile = session.appState.profile;
    final displayName = profile.name.isNotEmpty
        ? profile.name
        : (session.account?.name ?? 'Learner');

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: FocusPathColors.softMint,
                  child: Text(
                    profile.avatar.isNotEmpty ? profile.avatar : '👤',
                    style: const TextStyle(fontSize: 26),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(displayName, style: theme.textTheme.titleLarge),
                      if (profile.handle.isNotEmpty)
                        Text(
                          '@${profile.handle}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: FocusPathColors.deepForestGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      Text(
                        session.isGuest
                            ? 'Local Guest Mode'
                            : (session.account?.email ?? ''),
                        style: theme.textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(
                      Icons.group_outlined,
                      color: FocusPathColors.primaryGreen,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Co-Op Study Partners',
                      style: theme.textTheme.titleMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  session.isGuest
                      ? 'Sign in with a FocusPath account to invite friends by username, track Shared Weekly XP, and send nudges or +25 XP boosts.'
                      : 'Ready for Study Partner invites, Shared Goals, and weekly XP boosts via FocusPath Co-Op endpoints.',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: session.isBusy
              ? null
              : () => ref.read(authControllerProvider.notifier).signOut(),
          icon: const Icon(Icons.logout_rounded),
          label: Text(session.isGuest ? 'Exit Guest Mode' : 'Sign out'),
        ),
      ],
    );
  }
}

class _EmptySectionView extends StatelessWidget {
  const _EmptySectionView({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(
                color: FocusPathColors.softMint,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                size: 36,
                color: FocusPathColors.primaryGreen,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              subtitle,
              style: theme.textTheme.bodySmall?.copyWith(fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
