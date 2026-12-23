import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focuspath_android_app/app.dart';
import 'package:focuspath_android_app/core/network/api_client.dart';
import 'package:focuspath_android_app/core/services/secure_token_storage.dart';
import 'package:focuspath_android_app/core/widgets/focuspath_avatar.dart';
import 'package:focuspath_android_app/features/auth/domain/auth_account.dart';
import 'package:focuspath_android_app/features/auth/presentation/auth_controller.dart';
import 'package:focuspath_android_app/features/daily/presentation/daily_plan_screen.dart';
import 'package:focuspath_android_app/features/goals/data/ai_repository.dart';
import 'package:focuspath_android_app/features/goals/presentation/goals_screen.dart';
import 'package:focuspath_android_app/features/practice/presentation/practice_screen.dart';
import 'package:focuspath_android_app/features/profile/presentation/profile_screen.dart';
import 'package:focuspath_android_app/features/roadmap/domain/roadmap_stage.dart';
import 'package:focuspath_android_app/features/state/domain/app_state_model.dart';
import 'package:focuspath_android_app/features/todos/presentation/todos_screen.dart';

class _InMemoryTokenStorage extends SecureTokenStorage {
  AuthAccount? _account;
  String? _accessToken;
  String? _refreshToken;

  @override
  Future<void> saveAccount(AuthAccount account) async {
    _account = account;
    _accessToken = account.accessToken;
    _refreshToken = account.refreshToken;
  }

  @override
  Future<AuthAccount?> readAccount() async {
    if (_account == null) return null;
    return _account!.copyWith(
      accessToken: _accessToken,
      refreshToken: _refreshToken,
    );
  }

  @override
  Future<String?> readAccessToken() async => _accessToken;

  @override
  Future<String?> readRefreshToken() async => _refreshToken;

  @override
  Future<void> updateTokens({
    required String accessToken,
    String? refreshToken,
  }) async {
    _accessToken = accessToken;
    if (refreshToken != null) _refreshToken = refreshToken;
  }

  @override
  Future<void> clear() async {
    _account = null;
    _accessToken = null;
    _refreshToken = null;
  }
}

class _FakeAiRepository extends AiRepository {
  _FakeAiRepository()
      : super(apiClient: ApiClient(tokenStorage: _InMemoryTokenStorage()));

  @override
  Future<GoalRoadmapData> generateRoadmap({
    required String title,
    String why = '',
  }) async {
    return GoalRoadmapData(
      quote: 'Steady practice builds real fluency in $title.',
      shortMilestones: [
        RoadmapMilestoneItem(
          title: 'First milestone',
          description: 'Complete 3 focused starter drills for $title.',
        ),
      ],
      midMilestone: RoadmapMilestoneItem(
        title: 'Mid milestone',
        description: 'Ship one independent project applying $title.',
      ),
      longMilestone: RoadmapMilestoneItem(
        title: 'Long milestone',
        description: 'Demonstrate confident mastery of $title.',
      ),
      tasks: ['Complete first starter drill for $title'],
    );
  }

  @override
  Future<MilestoneSuggestionSet> generateMilestoneActions({
    required String goalTitle,
    String goalWhy = '',
    required String milestoneType,
    required String milestoneTitle,
    required String milestoneDescription,
    required double progress,
  }) async {
    return const MilestoneSuggestionSet(
      tasks: [
        MilestoneActionSuggestion(
          title: 'Draft core checklist',
          description: 'Write the 3 concrete steps for this milestone.',
          priority: 'high',
          duration: 25,
        ),
      ],
      practices: [
        MilestoneActionSuggestion(
          title: '25-minute guided drill',
          description: 'Practise one core skill without looking up solutions.',
          priority: 'medium',
          duration: 25,
        ),
      ],
    );
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Clean empty state for new authenticated accounts has zero demo items', () {
    final emptyState = FocusPathAppState.empty(
      name: 'New User',
      email: 'new@example.com',
      handle: 'newuser',
    );

    expect(emptyState.xp, 0);
    expect(emptyState.streak, 0);
    expect(emptyState.goals, isEmpty);
    expect(emptyState.todos, isEmpty);
    expect(emptyState.practices, isEmpty);
    expect(emptyState.daily.tasks, isEmpty);
    expect(emptyState.profile.name, 'New User');
    expect(emptyState.profile.handle, 'newuser');
  });

  test('Sequential milestone and 7-stage roadmap unlock rules match web spec', () {
    const starterGoal = GoalSummary(
      id: 'g1',
      title: 'Learn Dart',
      shortProgress: 60,
      midProgress: 0,
      longProgress: 0,
    );
    expect(starterGoal.isMidUnlocked, isFalse);
    expect(starterGoal.isLongUnlocked, isFalse);
    expect(RoadmapStage.isUnlocked(0, starterGoal), isTrue);
    expect(RoadmapStage.isUnlocked(1, starterGoal), isTrue);
    expect(RoadmapStage.isUnlocked(2, starterGoal), isFalse);

    const midProgressGoal = GoalSummary(
      id: 'g2',
      title: 'Learn Flutter',
      shortProgress: 100,
      midProgress: 45,
      longProgress: 10,
    );
    expect(midProgressGoal.isMidUnlocked, isTrue);
    expect(midProgressGoal.isLongUnlocked, isTrue);
    expect(RoadmapStage.isUnlocked(2, midProgressGoal), isTrue);
    expect(RoadmapStage.isUnlocked(3, midProgressGoal), isTrue);
    expect(RoadmapStage.isUnlocked(4, midProgressGoal), isFalse);
  });

  testWidgets(
    'Full web parity: Drawer nav, Personal To-Do CRUD + working checkbox XP, Practice checkbox, Daily Plan, and no Mentor Mode',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final tokenStorage = _InMemoryTokenStorage();
      final fakeAi = _FakeAiRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            secureTokenStorageProvider.overrideWithValue(tokenStorage),
            aiRepositoryProvider.overrideWithValue(fakeAi),
          ],
          child: const FocusPathApp(useGoogleFonts: false),
        ),
      );

      await tester.pumpAndSettle();

      // Enter Guest Mode
      await tester.ensureVisible(find.text('Continue as guest'));
      await tester.tap(find.text('Continue as guest'));
      await tester.pumpAndSettle();

      expect(find.text('420 XP'), findsOneWidget);
      expect(find.text('Plan today'), findsOneWidget);

      // Verify full navigation drawer contains Roadmap, Daily Plan & Weekly Review
      await tester.tap(find.byTooltip('Open navigation menu'));
      await tester.pumpAndSettle();
      expect(find.text('Roadmap'), findsOneWidget);
      expect(find.text('Daily Plan & Focus Shield'), findsOneWidget);
      expect(find.text('Weekly Review'), findsOneWidget);
      expect(find.textContaining('Mentor'), findsNothing);

      // Open Daily Plan from Drawer and test interactive Top-3 checkbox
      await tester.tap(find.text('Daily Plan & Focus Shield'));
      await tester.pumpAndSettle();
      expect(find.byType(DailyPlanScreen), findsOneWidget);
      expect(find.text('1/3 complete'), findsOneWidget);
      await tester.tap(find.text('Practice Dart async patterns'));
      await tester.pumpAndSettle();
      expect(find.text('2/3 complete'), findsOneWidget);

      // Return to main shell
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Test To-Do tab: manual creation + working checkbox (+15 XP)
      await tester.tap(find.text('To-Do'));
      await tester.pumpAndSettle();
      expect(find.byType(TodosScreen), findsOneWidget);

      final todoScrollable = find.descendant(
        of: find.byType(TodosScreen),
        matching: find.byType(Scrollable),
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Task'),
        'Write FocusPath unit tests',
      );
      await tester.drag(todoScrollable.first, const Offset(0, -450));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save task'));
      await tester.pumpAndSettle();

      await tester.drag(todoScrollable.first, const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(find.text('Write FocusPath unit tests'), findsOneWidget);

      // Toggle checkbox on newly created personal To-Do -> awards +15 XP (420 -> 435)
      // and advances demo-goal-1 midProgress 45% -> 50%, unlocking Stage 4!
      await tester.tap(
        find.bySemanticsLabel('Complete task Write FocusPath unit tests'),
      );
      await tester.pumpAndSettle();
      expect(find.text('Stage unlocked'), findsOneWidget);
      await tester.tap(find.text('OK, let’s go'));
      await tester.pumpAndSettle();
      expect(find.text('435 XP'), findsOneWidget);

      // Test Practice tab: mark practice complete (+10 XP -> 445 XP)
      await tester.tap(find.text('Practice'));
      await tester.pumpAndSettle();
      expect(find.byType(PracticeScreen), findsOneWidget);

      final practiceScrollable = find.descendant(
        of: find.byType(PracticeScreen),
        matching: find.byType(Scrollable),
      );
      await tester.drag(practiceScrollable.first, const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.drag(practiceScrollable.first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mark completed').first);
      await tester.pumpAndSettle();
      expect(find.text('445 XP'), findsOneWidget);

      // Verify Goals AI roadmap creation still works
      await tester.tap(find.text('Goals'));
      await tester.pumpAndSettle();
      final goalsScrollable = find.descendant(
        of: find.byType(GoalsScreen),
        matching: find.byType(Scrollable),
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Goal name'),
        'Master Kotlin Coroutines',
      );
      await tester.drag(goalsScrollable.first, const Offset(0, -240));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create goal'));
      await tester.pumpAndSettle();
      await tester.drag(goalsScrollable.first, const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(find.text('Master Kotlin Coroutines'), findsOneWidget);

      // Verify Profile avatar picker (web animals, wizards/characters, & Focus Badges) and zero Mentor Mode UI
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Progress you can actually see.'), findsOneWidget);
      expect(find.textContaining('Mentor'), findsNothing);

      // Open Profile editor, switch to Wizards & Characters, select Wizard, and save
      await tester.tap(find.text('Edit profile'));
      await tester.pumpAndSettle();
      final profileScrollable = find.descendant(
        of: find.byType(ProfileScreen),
        matching: find.byType(Scrollable),
      );
      await tester.drag(profileScrollable.first, const Offset(0, -320));
      await tester.pumpAndSettle();

      expect(find.text('Animals & Nature'), findsOneWidget);
      expect(find.text('Wizards & Characters'), findsOneWidget);
      expect(find.text('Focus Badges'), findsOneWidget);

      await tester.tap(find.text('Wizards & Characters'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wizard'));
      await tester.pumpAndSettle();
      await tester.drag(profileScrollable.first, const Offset(0, -180));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save profile'));
      await tester.pumpAndSettle();
      await tester.drag(profileScrollable.first, const Offset(0, 420));
      await tester.pumpAndSettle();
      expect(find.text('🧙'), findsOneWidget);
    },
  );

  test(
    'FocusPathAvatar preserves all 14 web avatars, wizards/characters, and 10 vector Focus Badges with Supabase parity',
    () {
      const exactWebAvatars = [
        '🦊', '🐼', '🦉', '🐯', '🌱', '🐻', '🐸',
        '🐰', '🐱', '🐶', '🦋', '⭐', '🌻', '🐧',
      ];
      for (final avatar in exactWebAvatars) {
        expect(FocusPathAvatar.resolveChoice(avatar), isNotNull);
        expect(FocusPathAvatar.normalizeForStorage(avatar), avatar);
        expect(FocusPathAvatar.resolveVectorIcon(avatar), isNull);
      }

      // Wizards & fictional characters save exact Unicode value for web/Supabase parity
      for (final character in const ['🧙', '🧝', '🧚', '🦄', '🐉', '🤖']) {
        expect(FocusPathAvatar.resolveChoice(character), isNotNull);
        expect(FocusPathAvatar.normalizeForStorage(character), character);
      }

      // All 10 Flutter Focus Badges are retained and normalize legacy keys to web-safe symbols
      expect(
        FocusPathAvatar.choicesForCategory(AvatarCategory.badges).length,
        10,
      );
      expect(FocusPathAvatar.normalizeForStorage('compass'), '🧭');
      expect(FocusPathAvatar.resolveVectorIcon('🧭'), Icons.explore_rounded);
      expect(FocusPathAvatar.resolveVectorIcon('compass'), Icons.explore_rounded);
    },
  );
}
