import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/services/home_widget_sync_service.dart';
import '../../../core/theme/focuspath_colors.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../daily/presentation/daily_plan_screen.dart';
import '../../focus_shield/presentation/focus_shield_screen.dart';
import '../../goals/presentation/goals_screen.dart';
import '../../home/presentation/home_screen.dart';
import '../../partners/presentation/partner_controller.dart';
import '../../practice/presentation/practice_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../review/presentation/weekly_review_screen.dart';
import '../../roadmap/presentation/roadmap_screen.dart';
import '../../settings/presentation/settings_screen.dart';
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
  StreamSubscription<FocusDeepLinkPayload>? _widgetDeepLinkSub;
  bool _isForeground = true;
  bool _isHandlingDeepLink = false;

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
    _initWidgetDeepLinks();
  }

  void _initWidgetDeepLinks() {
    final widgetSync = ref.read(homeWidgetSyncServiceProvider);
    _widgetDeepLinkSub = widgetSync.focusDeepLinks.listen((payload) {
      unawaited(_handleFocusDeepLink(payload));
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final initial = await widgetSync.checkInitialFocusDeepLink();
      if (initial != null && mounted) {
        await _handleFocusDeepLink(initial);
      }
    });
  }

  Future<void> _handleFocusDeepLink(FocusDeepLinkPayload payload) async {
    if (!mounted || _isHandlingDeepLink) return;
    _isHandlingDeepLink = true;
    try {
      await launchFocusShield(
        context,
        taskTitle: payload.title,
        durationMinutes: payload.durationMinutes,
        linkedItemId: payload.linkedItemId,
        linkedItemType: payload.linkedItemType,
      );
    } finally {
      _isHandlingDeepLink = false;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _partnerPollTimer?.cancel();
    _widgetDeepLinkSub?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _isForeground = state == AppLifecycleState.resumed;
    if (_isForeground) {
      _pollPartnersIfAuthenticated();
      unawaited(ref.read(authControllerProvider.notifier).syncHomeWidgets());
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
    final (isSyncingState, streak, xp) = ref.watch(
      authControllerProvider.select(
        (s) => (s.isSyncingState, s.appState.streak, s.appState.xp),
      ),
    );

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

    final fp = context.fp;

    return Scaffold(
      backgroundColor: fp.canvas,
      appBar: AppBar(
        backgroundColor: fp.canvas,
        titleSpacing: 4,
        title: const FocusPathBrandMark(size: 32),
        actions: [
          if (isSyncingState)
            const Padding(
              padding: EdgeInsets.only(right: 6),
              child: SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: FocusPathColors.freshLeafGreen,
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: TopStatusPills(
              streak: streak,
              xp: xp,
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
          _openRoute(RoadmapScreen(onNavigateToTab: _navigateToTab));
        },
        onOpenDailyPlan: () {
          Navigator.of(context).pop();
          _openRoute(const DailyPlanScreen());
        },
        onOpenWeeklyReview: () {
          Navigator.of(context).pop();
          _openRoute(const WeeklyReviewScreen());
        },
        onOpenSettings: () {
          Navigator.of(context).pop();
          _openRoute(const SettingsScreen());
        },
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          for (var i = 0; i < tabs.length; i++)
            TickerMode(
              enabled: _selectedIndex == i,
              child: tabs[i],
            ),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: fp.border)),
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
    required this.onOpenSettings,
  });

  final int selectedTabIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onOpenRoadmap;
  final VoidCallback onOpenDailyPlan;
  final VoidCallback onOpenWeeklyReview;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fp = context.fp;
    return Drawer(
      backgroundColor: fp.card,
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
                    _DrawerNavItem(
                      icon: Icons.tune_rounded,
                      label: 'Settings',
                      active: false,
                      onTap: onOpenSettings,
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: fp.subtleSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: fp.border),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.eco_outlined,
                      size: 18,
                      color: fp.accentGreen,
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
    final fp = context.fp;
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Material(
        color: active ? fp.paleSage : Colors.transparent,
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
                  color: active ? fp.accentGreen : fp.mutedInk,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: active ? fp.accentGreen : fp.ink,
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
