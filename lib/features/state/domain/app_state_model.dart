/// Unified FocusPath application state synced with `GET /api/state` and `PUT /api/state`.
///
/// Preserves the exact JSON shape expected by FocusPath's `save_app_state(p_data)`
/// PostgreSQL RPC so mobile and web sessions stay 100% compatible.
class UserProfileState {
  const UserProfileState({
    this.name = '',
    this.handle = '',
    this.email = '',
    this.bio = '',
    this.avatar = '👤',
  });

  factory UserProfileState.fromJson(Map<String, dynamic> json) {
    return UserProfileState(
      name: (json['name'] ?? '').toString(),
      handle: (json['handle'] ?? json['username'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      bio: (json['bio'] ?? '').toString(),
      avatar: (json['avatar'] ?? '👤').toString(),
    );
  }

  final String name;
  final String handle;
  final String email;
  final String bio;
  final String avatar;

  Map<String, dynamic> toJson() => {
        'name': name,
        'handle': handle,
        'email': email,
        'bio': bio,
        'avatar': avatar,
      };

  UserProfileState copyWith({
    String? name,
    String? handle,
    String? email,
    String? bio,
    String? avatar,
  }) {
    return UserProfileState(
      name: name ?? this.name,
      handle: handle ?? this.handle,
      email: email ?? this.email,
      bio: bio ?? this.bio,
      avatar: avatar ?? this.avatar,
    );
  }
}

class GoalSummary {
  const GoalSummary({
    required this.id,
    required this.title,
    this.why = '',
    this.category,
    this.shortMilestone = '',
    this.midMilestone = '',
    this.longMilestone = '',
    this.shortProgress = 0,
    this.midProgress = 0,
    this.longProgress = 0,
    this.progress = 0,
    this.status = 'active',
    this.targetDate = '',
    this.nextStep = '',
    this.createdAt = '',
    this.extraFields = const {},
  });

  factory GoalSummary.fromJson(Map<String, dynamic> json) {
    const knownKeys = {
      'id',
      'title',
      'why',
      'category',
      'short',
      'mid',
      'long',
      'shortProgress',
      'midProgress',
      'longProgress',
      'progress',
      'status',
      'targetDate',
      'nextStep',
      'createdAt',
    };
    final extras = <String, dynamic>{
      for (final entry in json.entries)
        if (!knownKeys.contains(entry.key)) entry.key: entry.value,
    };

    return GoalSummary(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      why: (json['why'] ?? '').toString(),
      category: json['category']?.toString(),
      shortMilestone: (json['short'] ?? '').toString(),
      midMilestone: (json['mid'] ?? '').toString(),
      longMilestone: (json['long'] ?? '').toString(),
      shortProgress: (json['shortProgress'] as num?)?.toDouble() ?? 0,
      midProgress: (json['midProgress'] as num?)?.toDouble() ?? 0,
      longProgress: (json['longProgress'] as num?)?.toDouble() ?? 0,
      progress: (json['progress'] as num?)?.toDouble() ?? 0,
      status: (json['status'] ?? 'active').toString(),
      targetDate: (json['targetDate'] ?? '').toString(),
      nextStep: (json['nextStep'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      extraFields: extras,
    );
  }

  final String id;
  final String title;
  final String why;
  final String? category;
  final String shortMilestone;
  final String midMilestone;
  final String longMilestone;
  final double shortProgress;
  final double midProgress;
  final double longProgress;
  final double progress;
  final String status;
  final String targetDate;
  final String nextStep;
  final String createdAt;
  final Map<String, dynamic> extraFields;

  bool get isSharedGoal => category == 'Shared Goal';

  /// Sequential milestone unlock rules from FocusPath spec:
  /// - Short-term: always unlocked
  /// - Mid-term: unlocked when shortProgress >= 100
  /// - Long-term: unlocked when midProgress >= 40
  bool get isMidUnlocked => status == 'done' || shortProgress >= 100;
  bool get isLongUnlocked => status == 'done' || midProgress >= 40;

  Map<String, dynamic> toJson() => {
        ...extraFields,
        'id': id,
        'title': title,
        'why': why,
        if (category != null) 'category': category,
        'short': shortMilestone,
        'mid': midMilestone,
        'long': longMilestone,
        'shortProgress': shortProgress,
        'midProgress': midProgress,
        'longProgress': longProgress,
        'progress': progress,
        'status': status,
        'targetDate': targetDate,
        'nextStep': nextStep,
        'createdAt': createdAt,
      };
}

class FocusPathAppState {
  const FocusPathAppState({
    required this.profile,
    this.xp = 0,
    this.streak = 0,
    this.focusSessions = 0,
    this.minutesTarget = 25,
    this.completedStages = const [],
    this.activeDays = const [],
    this.goals = const [],
    this.activeGoalId,
    this.todos = const [],
    this.practices = const [],
    this.history = const [],
    this.extraFields = const {},
  });

  /// Clean empty state for brand-new authenticated accounts.
  /// Never seeds dummy goals, tasks, or XP into a real user account.
  factory FocusPathAppState.empty({
    String name = '',
    String email = '',
    String handle = '',
  }) {
    return FocusPathAppState(
      profile: UserProfileState(
        name: name,
        email: email,
        handle: handle,
        avatar: '👤',
      ),
      xp: 0,
      streak: 0,
      focusSessions: 0,
      minutesTarget: 25,
      completedStages: const [],
      activeDays: const [],
      goals: const [],
      activeGoalId: null,
      todos: const [],
      practices: const [],
      history: const [],
      extraFields: const {
        'lastDone': null,
        'stageNotes': <String, dynamic>{},
        'stepChecks': <String, dynamic>{},
        'stageStepNotes': <String, dynamic>{},
        'goalProgressLogs': <String, dynamic>{},
        'daily': <String, dynamic>{
          'tasks': <dynamic>[],
          'blockTime': '25',
          'energy': 'medium',
          'blockNote': '',
        },
        'habits': <String, dynamic>{
          'social': false,
          'errands': false,
          'sleep': false,
          'break': false,
        },
        'review': <String, dynamic>{
          'wins': '',
          'blocks': '',
          'energy': '',
          'next': '',
          'restPlan': '',
        },
        'sound': 'none',
        'shield': <String, dynamic>{
          'focusMode': false,
          'dnd': false,
          'ready': false,
        },
        'pauseCount': 0,
        'pauseByHour': <String, dynamic>{},
        'focusByHour': <String, dynamic>{},
        'todoFilter': 'today',
        'practiceFilter': 'today',
        'lastRewardDate': null,
      },
    );
  }

  /// Local-only Guest Mode sample state matching FocusPath web's `fresh()` demo.
  /// Strictly kept in device storage and never synced to `/api/state`.
  factory FocusPathAppState.guestDemo() {
    final now = DateTime.now();
    String dateKey(DateTime dt) =>
        '${dt.year.toString().padLeft(4, '0')}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}';

    final today = dateKey(now);
    final tomorrow = dateKey(now.add(const Duration(days: 1)));
    final activeDays = List<String>.generate(
      6,
      (index) => dateKey(now.subtract(Duration(days: index))),
    );

    return FocusPathAppState(
      profile: const UserProfileState(
        name: 'Alex Morgan',
        handle: 'alexfocus',
        email: 'guest@focuspath.local',
        bio: 'Exploring FocusPath in local Guest Mode.',
        avatar: '🦊',
      ),
      xp: 420,
      streak: 5,
      focusSessions: 7,
      minutesTarget: 25,
      completedStages: const [0, 1, 2],
      activeDays: activeDays,
      activeGoalId: 'demo-goal-1',
      goals: [
        GoalSummary(
          id: 'demo-goal-1',
          title: 'Become confident in app development',
          why: 'Build useful mobile products with consistent daily focus.',
          shortMilestone:
              'Finish and test the first FocusPath prototype this month',
          midMilestone:
              'Complete guided Flutter practice and ship an independent feature',
          longMilestone:
              'Build three portfolio-ready apps with clean architecture',
          shortProgress: 100,
          midProgress: 45,
          longProgress: 18,
          progress: 18,
          status: 'active',
          targetDate: tomorrow,
          nextStep: 'Finish the dashboard wireframe',
          createdAt: today,
        ),
        GoalSummary(
          id: 'demo-goal-2',
          title: 'Learn to play acoustic guitar',
          why: 'Build a creative daily habit through steady practice.',
          shortMilestone:
              'Build clean chord changes and play a short progression steadily',
          midMilestone:
              'Play three complete songs and move smoothly between chords',
          longMilestone:
              'Perform a short acoustic set with steady timing and expression',
          shortProgress: 100,
          midProgress: 100,
          longProgress: 100,
          progress: 100,
          status: 'done',
          targetDate: tomorrow,
          nextStep: 'Review and maintain the routine',
          createdAt: today,
        ),
      ],
      todos: [
        {
          'id': 'demo-task-1',
          'goalId': 'demo-goal-1',
          'title': 'Finish portfolio wireframe',
          'priority': 'high',
          'date': today,
          'time': '10:00',
          'duration': 25,
          'notes': 'Draft home and goal cards',
          'reminder': true,
          'done': true,
          'createdAt': today,
        },
        {
          'id': 'demo-task-2',
          'goalId': 'demo-goal-1',
          'title': 'Practice Dart async and state patterns',
          'priority': 'medium',
          'date': today,
          'time': '14:00',
          'duration': 25,
          'notes': 'Focus on Riverpod Notifier patterns',
          'reminder': true,
          'done': false,
          'createdAt': today,
        },
      ],
      practices: [
        {
          'id': 'demo-practice-1',
          'goalId': 'demo-goal-1',
          'title': '25-minute deep coding drill',
          'cadence': 'daily',
          'duration': 25,
          'priority': 'medium',
          'date': today,
          'done': false,
        },
      ],
      history: const [],
    );
  }

  factory FocusPathAppState.fromJson(Map<String, dynamic> json) {
    const knownKeys = {
      'profile',
      'xp',
      'streak',
      'focusSessions',
      'minutes',
      'completed',
      'activeDays',
      'goals',
      'activeGoalId',
      'todos',
      'practices',
      'history',
    };
    final extras = <String, dynamic>{
      for (final entry in json.entries)
        if (!knownKeys.contains(entry.key)) entry.key: entry.value,
    };

    final profileMap = json['profile'];
    final rawGoals = json['goals'];
    final rawCompleted = json['completed'];
    final rawActiveDays = json['activeDays'];
    final rawTodos = json['todos'];
    final rawPractices = json['practices'];
    final rawHistory = json['history'];

    return FocusPathAppState(
      profile: profileMap is Map<String, dynamic>
          ? UserProfileState.fromJson(profileMap)
          : const UserProfileState(),
      xp: (json['xp'] as num?)?.toInt() ?? 0,
      streak: (json['streak'] as num?)?.toInt() ?? 0,
      focusSessions: (json['focusSessions'] as num?)?.toInt() ?? 0,
      minutesTarget: int.tryParse('${json['minutes'] ?? 25}') ?? 25,
      completedStages: rawCompleted is List
          ? rawCompleted.whereType<num>().map((e) => e.toInt()).toList()
          : const [],
      activeDays: rawActiveDays is List
          ? rawActiveDays.map((e) => e.toString()).toList()
          : const [],
      goals: rawGoals is List
          ? rawGoals
              .whereType<Map<String, dynamic>>()
              .map(GoalSummary.fromJson)
              .toList()
          : const [],
      activeGoalId: json['activeGoalId']?.toString(),
      todos: rawTodos is List
          ? rawTodos.whereType<Map<String, dynamic>>().toList()
          : const [],
      practices: rawPractices is List
          ? rawPractices.whereType<Map<String, dynamic>>().toList()
          : const [],
      history: rawHistory is List
          ? rawHistory.whereType<Map<String, dynamic>>().toList()
          : const [],
      extraFields: extras,
    );
  }

  final UserProfileState profile;
  final int xp;
  final int streak;
  final int focusSessions;
  final int minutesTarget;
  final List<int> completedStages;
  final List<String> activeDays;
  final List<GoalSummary> goals;
  final String? activeGoalId;
  final List<Map<String, dynamic>> todos;
  final List<Map<String, dynamic>> practices;
  final List<Map<String, dynamic>> history;
  final Map<String, dynamic> extraFields;

  int get openTodoCount => todos.where((item) => item['done'] != true).length;

  GoalSummary? get activeGoal {
    if (goals.isEmpty) return null;
    for (final goal in goals) {
      if (goal.id == activeGoalId) return goal;
    }
    return goals.first;
  }

  Map<String, dynamic> toJson() => {
        ...extraFields,
        'profile': profile.toJson(),
        'xp': xp,
        'streak': streak,
        'focusSessions': focusSessions,
        'minutes': '$minutesTarget',
        'completed': completedStages,
        'activeDays': activeDays,
        'goals': goals.map((g) => g.toJson()).toList(),
        'activeGoalId': activeGoalId,
        'todos': todos,
        'practices': practices,
        'history': history,
      };

  FocusPathAppState copyWith({
    UserProfileState? profile,
    int? xp,
    int? streak,
    int? focusSessions,
    int? minutesTarget,
    List<int>? completedStages,
    List<String>? activeDays,
    List<GoalSummary>? goals,
    String? activeGoalId,
    List<Map<String, dynamic>>? todos,
    List<Map<String, dynamic>>? practices,
    List<Map<String, dynamic>>? history,
    Map<String, dynamic>? extraFields,
  }) {
    return FocusPathAppState(
      profile: profile ?? this.profile,
      xp: xp ?? this.xp,
      streak: streak ?? this.streak,
      focusSessions: focusSessions ?? this.focusSessions,
      minutesTarget: minutesTarget ?? this.minutesTarget,
      completedStages: completedStages ?? this.completedStages,
      activeDays: activeDays ?? this.activeDays,
      goals: goals ?? this.goals,
      activeGoalId: activeGoalId ?? this.activeGoalId,
      todos: todos ?? this.todos,
      practices: practices ?? this.practices,
      history: history ?? this.history,
      extraFields: extraFields ?? this.extraFields,
    );
  }
}
