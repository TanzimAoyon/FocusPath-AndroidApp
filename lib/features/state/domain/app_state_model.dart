import '../../../core/widgets/custom_avatar_model.dart';

/// Unified FocusPath application state synced with `GET /api/state` and `PUT /api/state`.
///
/// Preserves the exact JSON shape expected by FocusPath's `save_app_state(p_data)`
/// PostgreSQL RPC so mobile and web sessions stay 100% compatible.
int _safeInt(dynamic value, {int fallback = 0, int? min, int? max}) {
  int? parsed;
  if (value is num) {
    parsed = value.toInt();
  } else if (value is String) {
    final trimmed = value.trim();
    parsed = int.tryParse(trimmed) ?? double.tryParse(trimmed)?.toInt();
  }
  var result = parsed ?? fallback;
  if (min != null && result < min) result = min;
  if (max != null && result > max) result = max;
  return result;
}

double _safeDouble(dynamic value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}

Map<String, dynamic>? _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  return null;
}

class UserProfileState {
  const UserProfileState({
    this.name = '',
    this.handle = '',
    this.email = '',
    this.bio = '',
    this.avatar = '🦊',
    this.customAvatar,
  });

  factory UserProfileState.fromJson(Map<String, dynamic> json) {
    return UserProfileState(
      name: (json['name'] ?? '').toString(),
      handle: (json['handle'] ?? json['username'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      bio: (json['bio'] ?? '').toString(),
      avatar: (json['avatar'] ?? '🦊').toString(),
      customAvatar: CustomAvatarConfig.tryFromJson(json['customAvatar']),
    );
  }

  final String name;
  final String handle;
  final String email;
  final String bio;
  final String avatar;
  final CustomAvatarConfig? customAvatar;

  Map<String, dynamic> toJson() => {
        'name': name,
        'handle': handle,
        'email': email,
        'bio': bio,
        'avatar': avatar,
        if (customAvatar != null) 'customAvatar': customAvatar!.toJson(),
      };

  UserProfileState copyWith({
    String? name,
    String? handle,
    String? email,
    String? bio,
    String? avatar,
    CustomAvatarConfig? customAvatar,
    bool clearCustomAvatar = false,
  }) {
    return UserProfileState(
      name: name ?? this.name,
      handle: handle ?? this.handle,
      email: email ?? this.email,
      bio: bio ?? this.bio,
      avatar: avatar ?? this.avatar,
      customAvatar:
          clearCustomAvatar ? null : (customAvatar ?? this.customAvatar),
    );
  }
}

class DailyTaskItem {
  const DailyTaskItem({
    required this.text,
    this.done = false,
  });

  factory DailyTaskItem.fromJson(Map<String, dynamic> json) {
    return DailyTaskItem(
      text: (json['text'] ?? '').toString(),
      done: json['done'] == true,
    );
  }

  final String text;
  final bool done;

  DailyTaskItem copyWith({String? text, bool? done}) => DailyTaskItem(
        text: text ?? this.text,
        done: done ?? this.done,
      );

  Map<String, dynamic> toJson() => {'text': text, 'done': done};
}

class DailyPlanState {
  const DailyPlanState({
    this.tasks = const [],
    this.blockTime = 25,
    this.energy = 'medium',
    this.blockNote = '',
  });

  factory DailyPlanState.fromJson(Map<String, dynamic> json) {
    final rawTasks = json['tasks'];
    return DailyPlanState(
      tasks: rawTasks is List
          ? rawTasks
              .map(_asMap)
              .whereType<Map<String, dynamic>>()
              .map(DailyTaskItem.fromJson)
              .toList()
          : const [],
      blockTime: _safeInt(json['blockTime'], fallback: 25, min: 5, max: 180),
      energy: (json['energy'] ?? 'medium').toString(),
      blockNote: (json['blockNote'] ?? '').toString(),
    );
  }

  final List<DailyTaskItem> tasks;
  final int blockTime;
  final String energy;
  final String blockNote;

  int get completedCount => tasks.where((t) => t.done).length;

  DailyPlanState copyWith({
    List<DailyTaskItem>? tasks,
    int? blockTime,
    String? energy,
    String? blockNote,
  }) {
    return DailyPlanState(
      tasks: tasks ?? this.tasks,
      blockTime: blockTime ?? this.blockTime,
      energy: energy ?? this.energy,
      blockNote: blockNote ?? this.blockNote,
    );
  }

  Map<String, dynamic> toJson() => {
        'tasks': tasks.map((t) => t.toJson()).toList(),
        'blockTime': '$blockTime',
        'energy': energy,
        'blockNote': blockNote,
      };
}

class WeeklyReviewState {
  const WeeklyReviewState({
    this.wins = '',
    this.blocks = '',
    this.energy = '',
    this.next = '',
    this.restPlan = '',
    this.savedAt,
  });

  factory WeeklyReviewState.fromJson(Map<String, dynamic> json) {
    return WeeklyReviewState(
      wins: (json['wins'] ?? '').toString(),
      blocks: (json['blocks'] ?? '').toString(),
      energy: (json['energy'] ?? '').toString(),
      next: (json['next'] ?? '').toString(),
      restPlan: (json['restPlan'] ?? json['rest'] ?? '').toString(),
      savedAt: json['savedAt']?.toString(),
    );
  }

  final String wins;
  final String blocks;
  final String energy;
  final String next;
  final String restPlan;
  final String? savedAt;

  WeeklyReviewState copyWith({
    String? wins,
    String? blocks,
    String? energy,
    String? next,
    String? restPlan,
    String? savedAt,
  }) {
    return WeeklyReviewState(
      wins: wins ?? this.wins,
      blocks: blocks ?? this.blocks,
      energy: energy ?? this.energy,
      next: next ?? this.next,
      restPlan: restPlan ?? this.restPlan,
      savedAt: savedAt ?? this.savedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'wins': wins,
        'blocks': blocks,
        'energy': energy,
        'next': next,
        'restPlan': restPlan,
        if (savedAt != null) 'savedAt': savedAt,
      };
}

class GoalLogEntry {
  const GoalLogEntry({
    required this.date,
    required this.text,
    this.progress = 0,
  });

  factory GoalLogEntry.fromJson(Map<String, dynamic> json) {
    return GoalLogEntry(
      date: (json['date'] ?? '').toString(),
      text: (json['text'] ?? '').toString(),
      progress: _safeDouble(json['progress']).clamp(0.0, 100.0),
    );
  }

  final String date;
  final String text;
  final double progress;

  Map<String, dynamic> toJson() => {
        'date': date,
        'text': text,
        'progress': progress.round(),
      };
}

class RoadmapMilestoneItem {
  const RoadmapMilestoneItem({
    required this.title,
    required this.description,
    this.practiceCount,
    this.target,
  });

  factory RoadmapMilestoneItem.fromJson(Map<String, dynamic> json) {
    return RoadmapMilestoneItem(
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      practiceCount: json['practiceCount'] != null
          ? _safeInt(json['practiceCount'], fallback: 0, min: 0)
          : null,
      target: json['target']?.toString(),
    );
  }

  final String title;
  final String description;
  final int? practiceCount;
  final String? target;

  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        if (practiceCount != null) 'practiceCount': practiceCount,
        if (target != null) 'target': target,
      };
}

class GoalRoadmapData {
  const GoalRoadmapData({
    this.shortMilestones = const [],
    this.midMilestone,
    this.longMilestone,
    this.tasks = const [],
    this.quote = '',
  });

  factory GoalRoadmapData.fromJson(Map<String, dynamic> json) {
    final rawShorts = json['shortMilestones'];
    final rawMid = _asMap(json['midMilestone']);
    final rawLong = _asMap(json['longMilestone']);
    final rawTasks = json['tasks'];

    return GoalRoadmapData(
      shortMilestones: rawShorts is List
          ? rawShorts
              .map(_asMap)
              .whereType<Map<String, dynamic>>()
              .map(RoadmapMilestoneItem.fromJson)
              .toList()
          : const [],
      midMilestone: rawMid != null ? RoadmapMilestoneItem.fromJson(rawMid) : null,
      longMilestone:
          rawLong != null ? RoadmapMilestoneItem.fromJson(rawLong) : null,
      tasks: rawTasks is List
          ? rawTasks
              .where((e) => e != null)
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList()
          : const [],
      quote: (json['quote'] ?? '').toString(),
    );
  }

  final List<RoadmapMilestoneItem> shortMilestones;
  final RoadmapMilestoneItem? midMilestone;
  final RoadmapMilestoneItem? longMilestone;
  final List<String> tasks;
  final String quote;

  bool get hasGeneratedContent =>
      shortMilestones.any((m) => m.description.trim().isNotEmpty) &&
      (midMilestone?.description.trim().isNotEmpty ?? false) &&
      (longMilestone?.description.trim().isNotEmpty ?? false);

  Map<String, dynamic> toJson() => {
        'shortMilestones': shortMilestones.map((m) => m.toJson()).toList(),
        if (midMilestone != null) 'midMilestone': midMilestone!.toJson(),
        if (longMilestone != null) 'longMilestone': longMilestone!.toJson(),
        'tasks': tasks,
        'quote': quote,
      };
}

class MilestoneActionSuggestion {
  const MilestoneActionSuggestion({
    required this.title,
    required this.description,
    required this.priority,
    required this.duration,
  });

  final String title;
  final String description;
  final String priority;
  final int duration;
}

class MilestoneSuggestionSet {
  const MilestoneSuggestionSet({
    required this.tasks,
    required this.practices,
  });

  final List<MilestoneActionSuggestion> tasks;
  final List<MilestoneActionSuggestion> practices;
}

class SharedPartnerInfo {
  const SharedPartnerInfo({
    required this.id,
    required this.name,
    required this.username,
    this.avatar = '🦊',
    this.customAvatar,
  });

  factory SharedPartnerInfo.fromJson(Map<String, dynamic> json) {
    return SharedPartnerInfo(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? 'Study partner').toString(),
      username: (json['username'] ?? '').toString(),
      avatar: (json['avatar'] ?? '🦊').toString(),
      customAvatar: CustomAvatarConfig.tryFromJson(json['customAvatar']),
    );
  }

  final String id;
  final String name;
  final String username;
  final String avatar;
  final CustomAvatarConfig? customAvatar;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'username': username,
        'avatar': avatar,
        if (customAvatar != null) 'customAvatar': customAvatar!.toJson(),
      };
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
    this.completedStages = const [0, 1],
    this.log = const [],
    this.roadmap,
    this.goalXp = 0,
    this.isShared = false,
    this.partnershipId,
    this.sharedWith,
    this.sharedWeeklyXp = 0,
    this.partnerXp = 0,
    this.partnerStreak = 0,
    this.roadmapNeedsGeneration = false,
    this.roadmapGenerationFailed = false,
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
      'completed',
      'log',
      'roadmap',
      'goalXP',
      'isShared',
      'partnershipId',
      'sharedWith',
      'sharedWeeklyXP',
      'partnerXP',
      'partnerStreak',
      'roadmapNeedsGeneration',
      'roadmapGenerationFailed',
    };
    final extras = <String, dynamic>{
      for (final entry in json.entries)
        if (!knownKeys.contains(entry.key)) entry.key: entry.value,
    };

    final rawCompleted = json['completed'];
    final rawLog = json['log'];
    final rawRoadmap = _asMap(json['roadmap']);
    final rawSharedWith = _asMap(json['sharedWith']);

    final roadmap =
        rawRoadmap != null ? GoalRoadmapData.fromJson(rawRoadmap) : null;

    final title = (json['title'] ?? '').toString();
    final shortText = (roadmap?.shortMilestones.isNotEmpty == true &&
            roadmap!.shortMilestones.first.description.isNotEmpty)
        ? roadmap.shortMilestones.first.description
        : (json['short'] ?? '').toString();
    final midText = (roadmap?.midMilestone?.description.isNotEmpty == true)
        ? roadmap!.midMilestone!.description
        : (json['mid'] ?? '').toString();
    final longText = (roadmap?.longMilestone?.description.isNotEmpty == true)
        ? roadmap!.longMilestone!.description
        : (json['long'] ?? '').toString();

    final shortP = _safeDouble(json['shortProgress']).clamp(0.0, 100.0);
    final midP = _safeDouble(json['midProgress']).clamp(0.0, 100.0);
    final longP = _safeDouble(json['longProgress']).clamp(0.0, 100.0);

    final isShared =
        json['isShared'] == true || json['category'] == 'Shared Goal';

    final parsedCompleted = rawCompleted is List
        ? rawCompleted
            .map((e) => _safeInt(e, fallback: -1))
            .where((e) => e >= 0)
            .toList()
        : const [0, 1];

    return GoalSummary(
      id: (json['id'] ?? '').toString(),
      title: title,
      why: (json['why'] ?? '').toString(),
      category: json['category']?.toString(),
      shortMilestone: shortText.isNotEmpty
          ? shortText
          : 'Complete an initial focused practice session toward "$title" and record what you can do.',
      midMilestone: midText.isNotEmpty
          ? midText
          : 'Practise "$title" consistently and apply the skill in increasingly independent tasks.',
      longMilestone: longText.isNotEmpty
          ? longText
          : 'Reach the goal you set: "$title".',
      shortProgress: shortP,
      midProgress: midP,
      longProgress: longP,
      progress: longP,
      status: (json['status'] ?? 'active').toString(),
      targetDate: (json['targetDate'] ?? '').toString(),
      nextStep: (json['nextStep'] ?? '').toString(),
      createdAt: (json['createdAt'] ?? '').toString(),
      completedStages: parsedCompleted,
      log: rawLog is List
          ? rawLog
              .map(_asMap)
              .whereType<Map<String, dynamic>>()
              .map(GoalLogEntry.fromJson)
              .toList()
          : const [],
      roadmap: roadmap,
      goalXp: _safeInt(json['goalXP'], min: 0),
      isShared: isShared,
      partnershipId: json['partnershipId']?.toString(),
      sharedWith: rawSharedWith != null
          ? SharedPartnerInfo.fromJson(rawSharedWith)
          : null,
      sharedWeeklyXp: _safeInt(json['sharedWeeklyXP'], min: 0),
      partnerXp: _safeInt(json['partnerXP'], min: 0),
      partnerStreak: _safeInt(json['partnerStreak'], min: 0),
      roadmapNeedsGeneration: json['roadmapNeedsGeneration'] == true ||
          !(roadmap?.hasGeneratedContent ?? false),
      roadmapGenerationFailed: json['roadmapGenerationFailed'] == true,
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
  final List<int> completedStages;
  final List<GoalLogEntry> log;
  final GoalRoadmapData? roadmap;
  final int goalXp;
  final bool isShared;
  final String? partnershipId;
  final SharedPartnerInfo? sharedWith;
  final int sharedWeeklyXp;
  final int partnerXp;
  final int partnerStreak;
  final bool roadmapNeedsGeneration;
  final bool roadmapGenerationFailed;
  final Map<String, dynamic> extraFields;

  bool get isSharedGoal => isShared || category == 'Shared Goal';

  bool get allMilestonesComplete =>
      shortProgress >= 100 && midProgress >= 100 && longProgress >= 100;

  /// Sequential milestone unlock rules from FocusPath spec:
  /// - Short-term: always unlocked
  /// - Mid-term: unlocked when shortProgress >= 100
  /// - Long-term: unlocked when midProgress >= 40
  bool get isMidUnlocked =>
      status == 'done' || completedStages.length >= 7 || shortProgress >= 100;
  bool get isLongUnlocked =>
      status == 'done' || completedStages.length >= 7 || midProgress >= 40;

  double progressForTier(String tier) => switch (tier) {
        'short' => shortProgress,
        'mid' => midProgress,
        'long' => longProgress,
        _ => shortProgress,
      };

  String descriptionForTier(String tier) => switch (tier) {
        'short' => shortMilestone,
        'mid' => midMilestone,
        'long' => longMilestone,
        _ => shortMilestone,
      };

  String titleForTier(String tier) => switch (tier) {
        'short' => 'Short-term milestone',
        'mid' => 'Mid-term milestone',
        'long' => 'Long-term milestone',
        _ => 'Milestone',
      };

  bool isTierLocked(String tier) => switch (tier) {
        'short' => false,
        'mid' => !isMidUnlocked,
        'long' => !isLongUnlocked,
        _ => false,
      };

  String unlockMessageForTier(String tier) => switch (tier) {
        'short' => 'Available now',
        'mid' => 'Unlocks when short-term progress reaches 100%',
        'long' => 'Unlocks when mid-term progress reaches 40%',
        _ => '',
      };

  GoalSummary copyWith({
    String? id,
    String? title,
    String? why,
    String? category,
    String? shortMilestone,
    String? midMilestone,
    String? longMilestone,
    double? shortProgress,
    double? midProgress,
    double? longProgress,
    double? progress,
    String? status,
    String? targetDate,
    String? nextStep,
    String? createdAt,
    List<int>? completedStages,
    List<GoalLogEntry>? log,
    GoalRoadmapData? roadmap,
    int? goalXp,
    bool? isShared,
    String? partnershipId,
    SharedPartnerInfo? sharedWith,
    int? sharedWeeklyXp,
    int? partnerXp,
    int? partnerStreak,
    bool? roadmapNeedsGeneration,
    bool? roadmapGenerationFailed,
    Map<String, dynamic>? extraFields,
  }) {
    return GoalSummary(
      id: id ?? this.id,
      title: title ?? this.title,
      why: why ?? this.why,
      category: category ?? this.category,
      shortMilestone: shortMilestone ?? this.shortMilestone,
      midMilestone: midMilestone ?? this.midMilestone,
      longMilestone: longMilestone ?? this.longMilestone,
      shortProgress: shortProgress ?? this.shortProgress,
      midProgress: midProgress ?? this.midProgress,
      longProgress: longProgress ?? this.longProgress,
      progress: progress ?? this.progress,
      status: status ?? this.status,
      targetDate: targetDate ?? this.targetDate,
      nextStep: nextStep ?? this.nextStep,
      createdAt: createdAt ?? this.createdAt,
      completedStages: completedStages ?? this.completedStages,
      log: log ?? this.log,
      roadmap: roadmap ?? this.roadmap,
      goalXp: goalXp ?? this.goalXp,
      isShared: isShared ?? this.isShared,
      partnershipId: partnershipId ?? this.partnershipId,
      sharedWith: sharedWith ?? this.sharedWith,
      sharedWeeklyXp: sharedWeeklyXp ?? this.sharedWeeklyXp,
      partnerXp: partnerXp ?? this.partnerXp,
      partnerStreak: partnerStreak ?? this.partnerStreak,
      roadmapNeedsGeneration:
          roadmapNeedsGeneration ?? this.roadmapNeedsGeneration,
      roadmapGenerationFailed:
          roadmapGenerationFailed ?? this.roadmapGenerationFailed,
      extraFields: extraFields ?? this.extraFields,
    );
  }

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
        'completed': completedStages,
        'log': log.map((e) => e.toJson()).toList(),
        if (roadmap != null) 'roadmap': roadmap!.toJson(),
        'goalXP': goalXp,
        if (isSharedGoal) 'isShared': true,
        if (partnershipId != null) 'partnershipId': partnershipId,
        if (sharedWith != null) 'sharedWith': sharedWith!.toJson(),
        if (isSharedGoal) 'sharedWeeklyXP': sharedWeeklyXp,
        if (isSharedGoal) 'partnerXP': partnerXp,
        if (isSharedGoal) 'partnerStreak': partnerStreak,
        'roadmapNeedsGeneration': roadmapNeedsGeneration,
        'roadmapGenerationFailed': roadmapGenerationFailed,
      };
}

class FocusPathAppState {
  const FocusPathAppState({
    required this.profile,
    this.xp = 0,
    this.streak = 0,
    this.lastDone,
    this.lastRewardDate,
    this.focusSessions = 0,
    this.pauseCount = 0,
    this.minutesTarget = 25,
    this.sound = 'silence',
    this.completedStages = const [],
    this.activeDays = const [],
    this.stageNotes = const {},
    this.stepChecks = const {},
    this.focusByHour = const {},
    this.pauseByHour = const {},
    this.daily = const DailyPlanState(),
    this.habits = const {
      'social': false,
      'errands': false,
      'sleep': false,
      'break': false,
    },
    this.shield = const {
      'focusMode': false,
      'dnd': false,
      'ready': false,
    },
    this.review = const WeeklyReviewState(),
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
        avatar: '🦊',
      ),
      xp: 0,
      streak: 0,
      lastDone: null,
      lastRewardDate: null,
      focusSessions: 0,
      pauseCount: 0,
      minutesTarget: 25,
      sound: 'silence',
      completedStages: const [],
      activeDays: const [],
      stageNotes: const {},
      stepChecks: const {},
      focusByHour: const {},
      pauseByHour: const {},
      daily: const DailyPlanState(),
      habits: const {
        'social': false,
        'errands': false,
        'sleep': false,
        'break': false,
      },
      shield: const {
        'focusMode': false,
        'dnd': false,
        'ready': false,
      },
      review: const WeeklyReviewState(),
      goals: const [],
      activeGoalId: null,
      todos: const [],
      practices: const [],
      history: const [],
      extraFields: const {
        'stageStepNotes': <String, dynamic>{},
        'goalProgressLogs': <String, dynamic>{},
        'todoFilter': 'today',
        'practiceFilter': 'today',
      },
    );
  }

  /// Local-only Guest Mode sample state matching FocusPath web's `fresh()` demo.
  /// Strictly kept in device storage and never synced to `/api/state`.
  factory FocusPathAppState.guestDemo() {
    final now = DateTime.now();
    final today = formatDateKey(now);
    final tomorrow = formatDateKey(now.add(const Duration(days: 1)));
    final activeDays = List<String>.generate(
      6,
      (index) => formatDateKey(now.subtract(Duration(days: index))),
    );
    final history = List<Map<String, dynamic>>.generate(5, (i) {
      final date = formatDateKey(now.subtract(Duration(days: i)));
      return {
        'type': i.isOdd ? 'practice' : 'task',
        'title': i.isOdd
            ? 'Dart async & state practice'
            : 'Finish FocusPath wireframe',
        'date': date,
        'time': '09:${(10 + i * 5).toString().padLeft(2, '0')}',
        'xp': i.isOdd ? 10 : 15,
        'minutes': [25, 40, 25, 50, 25][i],
      };
    });

    return FocusPathAppState(
      profile: const UserProfileState(
        name: 'Alex Morgan',
        handle: 'alexfocus',
        email: 'guest@focuspath.local',
        bio: 'Building consistent daily focus habits in local Guest Mode.',
        avatar: '🦊',
      ),
      xp: 420,
      streak: 5,
      lastDone: today,
      lastRewardDate: today,
      focusSessions: 7,
      pauseCount: 2,
      minutesTarget: 25,
      sound: 'rain',
      completedStages: const [0, 1, 2],
      activeDays: activeDays,
      stageNotes: const {
        '0': 'I want to build real projects consistently.',
        '1':
            'Short: finish the prototype. Mid: complete guided mobile builds. Long: ship a polished portfolio.',
      },
      focusByHour: const {'9': 3, '10': 2, '14': 2, '20': 1},
      pauseByHour: const {'14': 1, '20': 1},
      daily: const DailyPlanState(
        tasks: [
          DailyTaskItem(text: 'Finish portfolio wireframe', done: true),
          DailyTaskItem(text: 'Practice Dart async patterns', done: false),
          DailyTaskItem(text: 'Review database schema', done: false),
        ],
        blockTime: 25,
        energy: 'high',
        blockNote: 'Finish portfolio wireframe',
      ),
      habits: const {
        'social': true,
        'errands': false,
        'sleep': true,
        'break': true,
      },
      shield: const {
        'focusMode': true,
        'dnd': false,
        'ready': true,
      },
      review: const WeeklyReviewState(
        wins: 'Built a consistent morning routine.',
        blocks: 'Phone notifications interrupted two study blocks.',
        energy: 'Mornings before 11 am.',
        next: 'Keep the phone out of reach for 25-minute blocks.',
        restPlan: 'Keep Sundays light and resume Monday.',
      ),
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
          completedStages: const [0, 1, 2],
          createdAt: today,
          log: [
            GoalLogEntry(
              date: today,
              text:
                  'Reviewed the roadmap and scheduled a 25-minute coding session.',
              progress: 18,
            ),
          ],
          roadmap: const GoalRoadmapData(
            quote:
                'Small, well-practised steps make a developer’s confidence grow.',
            shortMilestones: [
              RoadmapMilestoneItem(
                title: 'First working build',
                description:
                    'Finish and test the first FocusPath prototype this month',
              ),
              RoadmapMilestoneItem(
                title: 'Core coding rhythm',
                description:
                    'Practise state and UI composition several times each week.',
              ),
              RoadmapMilestoneItem(
                title: 'Independent build',
                description:
                    'Complete one small feature independently without copying step-by-step.',
              ),
            ],
            midMilestone: RoadmapMilestoneItem(
              title: 'Guided independence',
              description:
                  'Complete guided Flutter practice and ship an independent feature',
            ),
            longMilestone: RoadmapMilestoneItem(
              title: 'Portfolio mastery',
              description:
                  'Build three portfolio-ready apps with clean architecture',
            ),
            tasks: [
              'Finish the dashboard wireframe',
              'Practice Riverpod state updates',
              'Review API payload contracts',
            ],
          ),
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
          completedStages: const [0, 1, 2, 3, 4, 5, 6],
          createdAt: today,
          log: [
            GoalLogEntry(
              date: today,
              text:
                  'Completed every roadmap stage and reached the long-term guitar milestone.',
              progress: 100,
            ),
          ],
          roadmap: const GoalRoadmapData(
            quote: 'Repetition turns unfamiliar chords into music.',
            shortMilestones: [
              RoadmapMilestoneItem(
                title: 'Clean chord control',
                description:
                    'Build clean chord changes and play a short progression steadily',
              ),
            ],
            midMilestone: RoadmapMilestoneItem(
              title: 'Full songs',
              description:
                  'Play three complete songs and move smoothly between chords',
            ),
            longMilestone: RoadmapMilestoneItem(
              title: 'Acoustic set',
              description:
                  'Perform a short acoustic set with steady timing and expression',
            ),
            tasks: [
              'Practise chord changes',
              'Record one song rehearsal',
              'Review timing and expression',
            ],
          ),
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
        {
          'id': 'demo-task-3',
          'goalId': 'demo-goal-1',
          'title': 'Review database schema',
          'priority': 'low',
          'date': tomorrow,
          'time': '11:00',
          'duration': 40,
          'notes': 'Check Supabase RLS policies',
          'reminder': false,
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
          'time': '16:00',
          'plan': 'Build one widget from scratch without referencing templates.',
          'done': false,
        },
      ],
      history: history,
    );
  }

  factory FocusPathAppState.fromJson(Map<String, dynamic> json) {
    const knownKeys = {
      'profile',
      'xp',
      'streak',
      'lastDone',
      'lastRewardDate',
      'focusSessions',
      'pauseCount',
      'minutes',
      'sound',
      'completed',
      'activeDays',
      'stageNotes',
      'stepChecks',
      'focusByHour',
      'pauseByHour',
      'daily',
      'habits',
      'shield',
      'review',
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

    Map<String, String> parseStringMap(dynamic raw) {
      if (raw is! Map) return const {};
      return {
        for (final entry in raw.entries)
          entry.key.toString(): (entry.value ?? '').toString(),
      };
    }

    Map<String, bool> parseBoolMap(
      dynamic raw,
      Map<String, bool> defaults,
    ) {
      final result = Map<String, bool>.from(defaults);
      if (raw is Map) {
        for (final entry in raw.entries) {
          result[entry.key.toString()] = entry.value == true;
        }
      }
      return result;
    }

    Map<String, int> parseIntMap(dynamic raw) {
      if (raw is! Map) return const {};
      return {
        for (final entry in raw.entries)
          entry.key.toString(): _safeInt(entry.value, min: 0),
      };
    }

    final profileMap = _asMap(json['profile']);
    final dailyMap = _asMap(json['daily']);
    final reviewMap = _asMap(json['review']);
    final rawGoals = json['goals'];
    final rawCompleted = json['completed'];
    final rawActiveDays = json['activeDays'];
    final rawTodos = json['todos'];
    final rawPractices = json['practices'];
    final rawHistory = json['history'];

    return FocusPathAppState(
      profile: profileMap != null
          ? UserProfileState.fromJson(profileMap)
          : const UserProfileState(),
      xp: _safeInt(json['xp'], min: 0),
      streak: _safeInt(json['streak'], min: 0),
      lastDone: json['lastDone']?.toString(),
      lastRewardDate: json['lastRewardDate']?.toString(),
      focusSessions: _safeInt(json['focusSessions'], min: 0),
      pauseCount: _safeInt(json['pauseCount'], min: 0),
      minutesTarget: _safeInt(json['minutes'], fallback: 25, min: 5, max: 180),
      sound: (json['sound'] ?? 'silence').toString(),
      completedStages: rawCompleted is List
          ? rawCompleted
              .map((e) => _safeInt(e, fallback: -1))
              .where((e) => e >= 0)
              .toList()
          : const [],
      activeDays: rawActiveDays is List
          ? rawActiveDays
              .where((e) => e != null)
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList()
          : const [],
      stageNotes: parseStringMap(json['stageNotes']),
      stepChecks: parseBoolMap(json['stepChecks'], const {}),
      focusByHour: parseIntMap(json['focusByHour']),
      pauseByHour: parseIntMap(json['pauseByHour']),
      daily: dailyMap != null
          ? DailyPlanState.fromJson(dailyMap)
          : const DailyPlanState(),
      habits: parseBoolMap(json['habits'], const {
        'social': false,
        'errands': false,
        'sleep': false,
        'break': false,
      }),
      shield: parseBoolMap(json['shield'], const {
        'focusMode': false,
        'dnd': false,
        'ready': false,
      }),
      review: reviewMap != null
          ? WeeklyReviewState.fromJson(reviewMap)
          : const WeeklyReviewState(),
      goals: rawGoals is List
          ? rawGoals
              .map(_asMap)
              .whereType<Map<String, dynamic>>()
              .map(GoalSummary.fromJson)
              .toList()
          : const [],
      activeGoalId: json['activeGoalId']?.toString(),
      todos: rawTodos is List
          ? rawTodos.map(_asMap).whereType<Map<String, dynamic>>().toList()
          : const [],
      practices: rawPractices is List
          ? rawPractices.map(_asMap).whereType<Map<String, dynamic>>().toList()
          : const [],
      history: rawHistory is List
          ? rawHistory.map(_asMap).whereType<Map<String, dynamic>>().toList()
          : const [],
      extraFields: extras,
    );
  }

  final UserProfileState profile;
  final int xp;
  final int streak;
  final String? lastDone;
  final String? lastRewardDate;
  final int focusSessions;
  final int pauseCount;
  final int minutesTarget;
  final String sound;
  final List<int> completedStages;
  final List<String> activeDays;
  final Map<String, String> stageNotes;
  final Map<String, bool> stepChecks;
  final Map<String, int> focusByHour;
  final Map<String, int> pauseByHour;
  final DailyPlanState daily;
  final Map<String, bool> habits;
  final Map<String, bool> shield;
  final WeeklyReviewState review;
  final List<GoalSummary> goals;
  final String? activeGoalId;
  final List<Map<String, dynamic>> todos;
  final List<Map<String, dynamic>> practices;
  final List<Map<String, dynamic>> history;
  final Map<String, dynamic> extraFields;

  static String formatDateKey(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  static String todayKey() => formatDateKey(DateTime.now());

  static String plusDaysKey(int days) =>
      formatDateKey(DateTime.now().add(Duration(days: days)));

  int get openTodoCount => todos.where((item) => item['done'] != true).length;
  int get completedTodoCount =>
      todos.where((item) => item['done'] == true).length;
  int get completedPracticeCount =>
      practices.where((item) => item['done'] == true).length;
  int get totalCompletedSessions => focusSessions + completedPracticeCount;

  int get totalCompletedMinutes => history.fold<int>(
        0,
        (sum, entry) => sum + ((entry['minutes'] as num?)?.toInt() ?? 0),
      );

  /// Stage 4 reflection stored inside `app_state` JSON (`extraFields` + `stageNotes['3']`)
  /// so Stage 5 & Review/Improve AI coaching adapt without any SQL schema changes.
  String get stage4Reflection {
    final fromExtra = (extraFields['stage4Reflection'] ?? '').toString().trim();
    if (fromExtra.isNotEmpty) return fromExtra;
    return (stageNotes['3'] ?? '').trim();
  }

  /// User's saved recharge/refocus activity (e.g. "5-min stretch", "cold water")
  /// used inside Focus Shield pause/break/abandon coaching banners.
  String get refreshActivity =>
      (extraFields['refreshActivity'] ?? '').toString().trim();

  /// Cached Stage 5 AI break rule text.
  String get aiBreakRule =>
      (extraFields['aiBreakRule'] ?? '').toString().trim();

  /// Cached latest Weekend Review snapshot (Map with weekKey, weeklyRecap, optimalFocusWindow, goalAdjustments).
  Map<String, dynamic>? get weekendReviewSnapshot =>
      _asMap(extraFields['weekendReviewSnapshot']);

  GoalSummary? get activeGoal {
    if (goals.isEmpty) return null;
    for (final goal in goals) {
      if (goal.id == activeGoalId) return goal;
    }
    return goals.first;
  }

  List<int> get activeCompletedStages =>
      activeGoal?.completedStages ?? completedStages;

  Map<String, dynamic> toJson() => {
        ...extraFields,
        'profile': profile.toJson(),
        'xp': xp,
        'streak': streak,
        'lastDone': lastDone,
        'lastRewardDate': lastRewardDate,
        'focusSessions': focusSessions,
        'pauseCount': pauseCount,
        'minutes': '$minutesTarget',
        'sound': sound,
        'completed': completedStages,
        'activeDays': activeDays,
        'stageNotes': stageNotes,
        'stepChecks': stepChecks,
        'focusByHour': focusByHour,
        'pauseByHour': pauseByHour,
        'daily': daily.toJson(),
        'habits': habits,
        'shield': shield,
        'review': review.toJson(),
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
    String? lastDone,
    String? lastRewardDate,
    int? focusSessions,
    int? pauseCount,
    int? minutesTarget,
    String? sound,
    List<int>? completedStages,
    List<String>? activeDays,
    Map<String, String>? stageNotes,
    Map<String, bool>? stepChecks,
    Map<String, int>? focusByHour,
    Map<String, int>? pauseByHour,
    DailyPlanState? daily,
    Map<String, bool>? habits,
    Map<String, bool>? shield,
    WeeklyReviewState? review,
    List<GoalSummary>? goals,
    String? activeGoalId,
    bool clearActiveGoalId = false,
    List<Map<String, dynamic>>? todos,
    List<Map<String, dynamic>>? practices,
    List<Map<String, dynamic>>? history,
    Map<String, dynamic>? extraFields,
  }) {
    return FocusPathAppState(
      profile: profile ?? this.profile,
      xp: xp ?? this.xp,
      streak: streak ?? this.streak,
      lastDone: lastDone ?? this.lastDone,
      lastRewardDate: lastRewardDate ?? this.lastRewardDate,
      focusSessions: focusSessions ?? this.focusSessions,
      pauseCount: pauseCount ?? this.pauseCount,
      minutesTarget: minutesTarget ?? this.minutesTarget,
      sound: sound ?? this.sound,
      completedStages: completedStages ?? this.completedStages,
      activeDays: activeDays ?? this.activeDays,
      stageNotes: stageNotes ?? this.stageNotes,
      stepChecks: stepChecks ?? this.stepChecks,
      focusByHour: focusByHour ?? this.focusByHour,
      pauseByHour: pauseByHour ?? this.pauseByHour,
      daily: daily ?? this.daily,
      habits: habits ?? this.habits,
      shield: shield ?? this.shield,
      review: review ?? this.review,
      goals: goals ?? this.goals,
      activeGoalId:
          clearActiveGoalId ? null : (activeGoalId ?? this.activeGoalId),
      todos: todos ?? this.todos,
      practices: practices ?? this.practices,
      history: history ?? this.history,
      extraFields: extraFields ?? this.extraFields,
    );
  }
}
