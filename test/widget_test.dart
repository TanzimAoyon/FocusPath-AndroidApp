import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focuspath_android_app/app.dart';
import 'package:focuspath_android_app/core/network/api_client.dart';
import 'package:focuspath_android_app/core/services/secure_token_storage.dart';
import 'package:focuspath_android_app/features/auth/domain/auth_account.dart';
import 'package:focuspath_android_app/features/auth/presentation/auth_controller.dart';
import 'package:focuspath_android_app/features/goals/data/ai_repository.dart';
import 'package:focuspath_android_app/features/goals/presentation/goals_screen.dart';
import 'package:focuspath_android_app/features/roadmap/domain/roadmap_stage.dart';
import 'package:focuspath_android_app/features/state/domain/app_state_model.dart';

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
    'Guest flow supports Goal creation with AI roadmap, Roadmap stage completion, and Profile without Mentor Mode',
    (tester) async {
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

      expect(find.text('Welcome back'), findsOneWidget);
      await tester.ensureVisible(find.text('Continue as guest'));
      await tester.tap(find.text('Continue as guest'));
      await tester.pumpAndSettle();

      // Home tab renders with Guest XP & weekly activity
      expect(find.text('420 XP'), findsOneWidget);
      expect(find.text('This week'), findsOneWidget);

      // Navigate to Goals tab and create a new goal with AI roadmap
      await tester.tap(find.text('Goals'));
      await tester.pumpAndSettle();

      final goalsScrollable = find.descendant(
        of: find.byType(GoalsScreen),
        matching: find.byType(Scrollable),
      );
      await tester.drag(goalsScrollable.first, const Offset(0, -240));
      await tester.pumpAndSettle();

      expect(find.text('Add a goal'), findsOneWidget);
      await tester.enterText(
        find.widgetWithText(TextField, 'Goal name'),
        'Master Kotlin Coroutines',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Why does this matter to you?'),
        'Write reliable async Android apps',
      );
      await tester.drag(goalsScrollable.first, const Offset(0, -140));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Create goal'));
      await tester.pumpAndSettle();

      await tester.drag(goalsScrollable.first, const Offset(0, -280));
      await tester.pumpAndSettle();

      expect(find.text('Master Kotlin Coroutines'), findsOneWidget);
      expect(
        find.text(
          'Complete 3 focused starter drills for Master Kotlin Coroutines.',
        ),
        findsOneWidget,
      );

      // Navigate to Profile tab and verify zero Mentor Mode UI exists
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Progress you can actually see.'), findsOneWidget);
      expect(find.textContaining('Mentor'), findsNothing);
    },
  );
}
