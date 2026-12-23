import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/focuspath_colors.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../daily/presentation/daily_plan_screen.dart';
import '../../goals/presentation/goals_screen.dart';
import '../../home/presentation/home_screen.dart';
import '../../partners/presentation/partner_controller.dart';
import '../../practice/presentation/practice_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../review/presentation/weekly_review_screen.dart';
import '../../roadmap/presentation/roadmap_screen.dart';
import '../../todos/presentation/todos_screen.dart';
import 'widgets/focuspath_brand_mark.dart';
import 'widgets/top_status_pills.dart';

/// Primary FocusPath navigation shell combining:
/// - 5-tab mobile bottom NavigationBar (Home, Goals, To-Do, Practice, Profile)
/// - Full web-parity Navigation Drawer exposing every FocusPath section
///   (Home, Roadmap, Goals, To-Do, Practice, Profile, Daily Plan, Weekly Review).
///
/// Mentor Mode is strictly excluded.
class MainShellScreen extends ConsumerStatefulWidget {
  const MainShellScreen({super.key});

  @override
  ConsumerState<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends ConsumerState<MainShellScreen>
    with WidgetsBindingObserver {
  int _selectedIndex = 0;
  Timer? _partnerPollTimer;
  bool _isForeground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(_pollPartnersIfAuthenticated);
    _partnerPollTimer = Timer.periodic(
      const Duration(seconds: 30),
      (_) {
        if (_isForeground) _pollPartnersIfAuthenticated();
      },
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _partnerPollTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    if (_isForeground) {
      _pollPartnersIfAuthenticated();
    }
  }

  void _pollPartnersIfAuthenticated() {
    if (!mounted) return;
    final session = ref.read(authControllerProvider);
    if (!session.isGuest && (session.account?.isAuthenticated ?? false)) {
      ref.read(partnerControllerProvider.notifier).loadOverview();
    }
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

  void _openRoute(Widget screen) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(authControllerProvider);
    final appState = session.appState;

    final tabs = <Widget>[
      HomeScreen(
        onNavigateToTab: _navigateToTab,
        onOpenDailyPlan: () => _openRoute(const DailyPlanScreen()),
      ),
      GoalsScreen(onNavigateToTab: _navigateToTab),
      const TodosScreen(),
      const PracticeScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      backgroundColor: FocusPathColors.creamBackground,
      appBar: AppBar(
        backgroundColor: FocusPathColors.creamBackground,
        titleSpacing: 4,
        title: const FocusPathBrandMark(size: 32),
        actions: [
          if (session.isSyncingState)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: FocusPathColors.primaryGreen,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TopStatusPills(
              streak: appState.streak,
              xp: appState.xp,
            ),
          ),
        ],
      ),
      drawer: _FocusPathDrawer(
        selectedTabIndex: _selectedIndex,
        onSelectTab: (index) {
          Navigator.of(context).pop();
          _navigateToTab(index);
        },
        onOpenRoadmap: () {
          Navigator.of(context).pop();
          _openRoute(const RoadmapScreen());
        },
        onOpenDailyPlan: () {
          Navigator.of(context).pop();
          _openRoute(const DailyPlanScreen());
        },
        onOpenWeeklyReview: () {
          Navigator.of(context).pop();
          _openRoute(const WeeklyReviewScreen());
        },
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

/// Mobile equivalent of FocusPath's web `<aside class="sidebar">` providing
/// direct access to every web navigation destination (excluding Mentor Mode).
class _FocusPathDrawer extends StatelessWidget {
  const _FocusPathDrawer({
    required this.selectedTabIndex,
    required this.onSelectTab,
    required this.onOpenRoadmap,
    required this.onOpenDailyPlan,
    required this.onOpenWeeklyReview,
  });

  final int selectedTabIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenRoadmap;
  final VoidCallback onOpenDailyPlan;
  final VoidCallback onOpenWeeklyReview;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Drawer(
      backgroundColor: FocusPathColors.cardSurface,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: FocusPathBrandMark(size: 36),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    _DrawerNavItem(
                      icon: Icons.home_outlined,
                      label: 'Home',
                      active: selectedTabIndex == 0,
                      onTap: () => onSelectTab(0),
                    ),
                    _DrawerNavItem(
                      icon: Icons.route_outlined,
                      label: 'Roadmap',
                      active: false,
                      onTap: onOpenRoadmap,
                    ),
                    _DrawerNavItem(
                      icon: Icons.flag_outlined,
                      label: 'Goals',
                      active: selectedTabIndex == 1,
                      onTap: () => onSelectTab(1),
                    ),
                    _DrawerNavItem(
                      icon: Icons.checklist_rounded,
                      label: 'To-Do',
                      active: selectedTabIndex == 2,
                      onTap: () => onSelectTab(2),
                    ),
                    _DrawerNavItem(
                      icon: Icons.school_outlined,
                      label: 'Practice',
                      active: selectedTabIndex == 3,
                      onTap: () => onSelectTab(3),
                    ),
                    _DrawerNavItem(
                      icon: Icons.person_outline_rounded,
                      label: 'Profile',
                      active: selectedTabIndex == 4,
                      onTap: () => onSelectTab(4),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Divider(),
                    ),
                    _DrawerNavItem(
                      icon: Icons.wb_sunny_outlined,
                      label: 'Daily Plan & Focus Shield',
                      active: false,
                      onTap: onOpenDailyPlan,
                    ),
                    _DrawerNavItem(
                      icon: Icons.autorenew_rounded,
                      label: 'Weekly Review',
                      active: false,
                      onTap: onOpenWeeklyReview,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: FocusPathColors.subtleSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: FocusPathColors.borderLine),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.eco_outlined,
                      size: 18,
                      color: FocusPathColors.webDeepGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Progress, not perfection',
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Your path can bend. Rest, review, and begin again whenever you need to.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerNavItem extends StatelessWidget {
  const _DrawerNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: active ? FocusPathColors.paleSage : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: active
                      ? FocusPathColors.webDeepGreen
                      : FocusPathColors.mutedInk,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: active
                              ? FocusPathColors.webDeepGreen
                              : FocusPathColors.ink,
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
