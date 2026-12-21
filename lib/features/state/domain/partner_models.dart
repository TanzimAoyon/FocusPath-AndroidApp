/// Co-Op Study Partner domain models matching FocusPath's `/api/users/search`
/// and `/api/partners/*` Vercel endpoints.
///
/// Mentor Mode fields (`is_mentor`, `skills`, mentorship requests) are
/// intentionally excluded.
class PartnerProfile {
  const PartnerProfile({
    required this.userId,
    required this.displayName,
    required this.username,
    this.avatar = '👤',
  });

  factory PartnerProfile.fromJson(Map<String, dynamic> json) {
    return PartnerProfile(
      userId: (json['user_id'] ?? json['id'] ?? '').toString(),
      displayName: (json['display_name'] ?? json['name'] ?? 'FocusPath learner')
          .toString(),
      username: (json['username'] ?? '').toString(),
      avatar: (json['avatar'] ?? '👤').toString(),
    );
  }

  final String userId;
  final String displayName;
  final String username;
  final String avatar;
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
    this.sharedWeeklyXp = 0,
    this.partnerXp = 0,
    this.partnerStreak = 0,
    this.createdAt,
  });

  factory PartnerInvitation.fromJson(Map<String, dynamic> json) {
    final partnerJson = json['partner'];
    return PartnerInvitation(
      id: (json['partnership_id'] ?? json['id'] ?? '').toString(),
      goalId: (json['goal_id'] ?? '').toString(),
      goalTitle: (json['goal_title'] ?? '').toString(),
      goalDescription: (json['goal_description'] ?? '').toString(),
      senderId: (json['sender_id'] ?? '').toString(),
      receiverId: (json['receiver_id'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      partner: partnerJson is Map<String, dynamic>
          ? PartnerProfile.fromJson(partnerJson)
          : PartnerProfile(
              userId: (json['sender_id'] ?? '').toString(),
              displayName: (json['sender_name'] ?? 'Study Partner').toString(),
              username: (json['sender_username'] ?? '').toString(),
            ),
      sharedWeeklyXp: (json['shared_weekly_xp'] as num?)?.toInt() ?? 0,
      partnerXp: (json['partner_xp'] as num?)?.toInt() ?? 0,
      partnerStreak: (json['partner_streak'] as num?)?.toInt() ?? 0,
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
  final int sharedWeeklyXp;
  final int partnerXp;
  final int partnerStreak;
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
    final senderJson = json['sender'];
    return PartnerInteraction(
      id: (json['id'] ?? '').toString(),
      partnershipId: (json['partnership_id'] ?? '').toString(),
      senderId: (json['sender_id'] ?? '').toString(),
      receiverId: (json['receiver_id'] ?? '').toString(),
      type: (json['type'] ?? 'nudge').toString(),
      message: (json['message'] ?? '').toString(),
      xpAmount: (json['xp_amount'] as num?)?.toInt() ?? 0,
      isRead: json['is_read'] == true,
      createdAt: json['created_at']?.toString(),
      sender: senderJson is Map<String, dynamic>
          ? PartnerProfile.fromJson(senderJson)
          : null,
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
