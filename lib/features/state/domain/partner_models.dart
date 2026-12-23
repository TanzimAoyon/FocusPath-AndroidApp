/// Co-Op Study Partner domain models matching FocusPath's `/api/users/search`
/// and `/api/partners/*` Vercel endpoints.
///
/// Mentor Mode fields (`is_mentor`, `skills`, mentorship requests) are
/// intentionally excluded.
int _safePartnerInt(dynamic value, {int fallback = 0, int? min}) {
  int? parsed;
  if (value is num) {
    parsed = value.toInt();
  } else if (value is String) {
    final trimmed = value.trim();
    parsed = int.tryParse(trimmed) ?? double.tryParse(trimmed)?.toInt();
  }
  var result = parsed ?? fallback;
  if (min != null && result < min) result = min;
  return result;
}

Map<String, dynamic>? _asPartnerMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return {
      for (final entry in value.entries) entry.key.toString(): entry.value,
    };
  }
  return null;
}

class PartnerProfile {
  const PartnerProfile({
    required this.userId,
    required this.displayName,
    required this.username,
    this.avatar = 'person',
  });

  factory PartnerProfile.fromJson(Map<String, dynamic> json) {
    return PartnerProfile(
      userId: (json['user_id'] ?? json['id'] ?? '').toString(),
      displayName: (json['display_name'] ?? json['name'] ?? 'FocusPath learner')
          .toString(),
      username: (json['username'] ?? '').toString(),
      avatar: (json['avatar'] ?? 'person').toString(),
    );
  }

  final String userId;
  final String displayName;
  final String username;
  final String avatar;

  Map<String, dynamic> toJson() => {
        'id': userId,
        'name': displayName,
        'username': username,
        'avatar': avatar,
      };
}

class PartnerActivityStats {
  const PartnerActivityStats({
    this.weeklyXp = 0,
    this.activeDays = 0,
    this.dailyActivity = const [],
    this.xp = 0,
    this.streak = 0,
  });

  factory PartnerActivityStats.fromJson(Map<String, dynamic> json) {
    final rawDays = json['daily_activity'];
    return PartnerActivityStats(
      weeklyXp: _safePartnerInt(json['weekly_xp'], min: 0),
      activeDays: _safePartnerInt(json['active_days'], min: 0),
      dailyActivity: rawDays is List
          ? rawDays
              .where((e) => e != null)
              .map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList()
          : const [],
      xp: _safePartnerInt(json['xp'], min: 0),
      streak: _safePartnerInt(json['streak'], min: 0),
    );
  }

  final int weeklyXp;
  final int activeDays;
  final List<String> dailyActivity;
  final int xp;
  final int streak;
}

class PartnerInvitation {
  const PartnerInvitation({
    required this.id,
    required this.goalId,
    required this.goalTitle,
    required this.goalDescription,
    required this.senderId,
    required this.receiverId,
    required this.status,
    required this.partner,
    this.senderName = '',
    this.senderUsername = '',
    this.receiverName = '',
    this.receiverUsername = '',
    this.sharedWeeklyXp = 0,
    this.partnerXp = 0,
    this.partnerStreak = 0,
    this.yourActivity = const PartnerActivityStats(),
    this.partnerActivity = const PartnerActivityStats(),
    this.createdAt,
  });

  factory PartnerInvitation.fromJson(Map<String, dynamic> json) {
    final partnerJson = _asPartnerMap(json['partner']);
    final senderJson = _asPartnerMap(json['sender']);
    final receiverJson = _asPartnerMap(json['receiver']);
    final yourActJson = _asPartnerMap(json['your_activity']);
    final partnerActJson = _asPartnerMap(json['partner_activity']);

    final senderName = senderJson?['name'] ?? json['sender_name'] ?? '';
    final senderUsername =
        senderJson?['username'] ?? json['sender_username'] ?? '';
    final receiverName = receiverJson?['name'] ?? json['receiver_name'] ?? '';
    final receiverUsername =
        receiverJson?['username'] ?? json['receiver_username'] ?? '';

    return PartnerInvitation(
      id: (json['partnership_id'] ?? json['id'] ?? '').toString(),
      goalId: (json['goal_id'] ?? '').toString(),
      goalTitle: (json['goal_title'] ?? '').toString(),
      goalDescription: (json['goal_description'] ?? '').toString(),
      senderId: (json['sender_id'] ?? '').toString(),
      receiverId: (json['receiver_id'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      partner: partnerJson != null
          ? PartnerProfile.fromJson(partnerJson)
          : PartnerProfile(
              userId: (json['sender_id'] ?? '').toString(),
              displayName: senderName.toString().isNotEmpty
                  ? senderName.toString()
                  : 'Study Partner',
              username: senderUsername.toString(),
            ),
      senderName: senderName.toString(),
      senderUsername: senderUsername.toString(),
      receiverName: receiverName.toString(),
      receiverUsername: receiverUsername.toString(),
      sharedWeeklyXp: _safePartnerInt(json['shared_weekly_xp'], min: 0),
      partnerXp: _safePartnerInt(json['partner_xp'], min: 0),
      partnerStreak: _safePartnerInt(json['partner_streak'], min: 0),
      yourActivity: yourActJson != null
          ? PartnerActivityStats.fromJson(yourActJson)
          : const PartnerActivityStats(),
      partnerActivity: partnerActJson != null
          ? PartnerActivityStats.fromJson(partnerActJson)
          : const PartnerActivityStats(),
      createdAt: json['created_at']?.toString(),
    );
  }

  final String id;
  final String goalId;
  final String goalTitle;
  final String goalDescription;
  final String senderId;
  final String receiverId;
  final String status;
  final PartnerProfile partner;
  final String senderName;
  final String senderUsername;
  final String receiverName;
  final String receiverUsername;
  final int sharedWeeklyXp;
  final int partnerXp;
  final int partnerStreak;
  final PartnerActivityStats yourActivity;
  final PartnerActivityStats partnerActivity;
  final String? createdAt;
}

class PartnerInteraction {
  const PartnerInteraction({
    required this.id,
    required this.partnershipId,
    required this.senderId,
    required this.receiverId,
    required this.type,
    required this.message,
    this.xpAmount = 0,
    this.isRead = false,
    this.createdAt,
    this.sender,
  });

  factory PartnerInteraction.fromJson(Map<String, dynamic> json) {
    final senderJson = _asPartnerMap(json['sender']);
    return PartnerInteraction(
      id: (json['id'] ?? '').toString(),
      partnershipId: (json['partnership_id'] ?? '').toString(),
      senderId: (json['sender_id'] ?? '').toString(),
      receiverId: (json['receiver_id'] ?? '').toString(),
      type: (json['type'] ?? 'nudge').toString(),
      message: (json['message'] ?? '').toString(),
      xpAmount: _safePartnerInt(json['xp_amount'], min: 0),
      isRead: json['is_read'] == true,
      createdAt: json['created_at']?.toString(),
      sender: senderJson != null ? PartnerProfile.fromJson(senderJson) : null,
    );
  }

  final String id;
  final String partnershipId;
  final String senderId;
  final String receiverId;
  final String type;
  final String message;
  final int xpAmount;
  final bool isRead;
  final String? createdAt;
  final PartnerProfile? sender;
}

class PartnerOverviewData {
  const PartnerOverviewData({
    this.incoming = const [],
    this.active = const [],
    this.interactions = const [],
  });

  factory PartnerOverviewData.fromJson(Map<String, dynamic> json) {
    final rawIncoming = json['incoming'] ?? json['incomingInvites'];
    final rawActive = json['active'] ?? json['activePartnerships'];
    final rawInteractions = json['interactions'];

    return PartnerOverviewData(
      incoming: rawIncoming is List
          ? rawIncoming
              .map(_asPartnerMap)
              .whereType<Map<String, dynamic>>()
              .map(PartnerInvitation.fromJson)
              .toList()
          : const [],
      active: rawActive is List
          ? rawActive
              .map(_asPartnerMap)
              .whereType<Map<String, dynamic>>()
              .map(PartnerInvitation.fromJson)
              .toList()
          : const [],
      interactions: rawInteractions is List
          ? rawInteractions
              .map(_asPartnerMap)
              .whereType<Map<String, dynamic>>()
              .map(PartnerInteraction.fromJson)
              .toList()
          : const [],
    );
  }

  final List<PartnerInvitation> incoming;
  final List<PartnerInvitation> active;
  final List<PartnerInteraction> interactions;
}
