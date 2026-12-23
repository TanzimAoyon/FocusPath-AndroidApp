import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../state/domain/partner_models.dart';

/// Communicates with FocusPath's Co-Op Study Partner endpoints on Vercel:
/// - `GET /api/users/search?q=<query>`
/// - `POST /api/partners/invite`
/// - `GET /api/partners/overview`
/// - `POST /api/partners/respond`
/// - `POST /api/partners/interact`
///
/// Mentor Mode endpoints are intentionally excluded.
class PartnerRepository {
  const PartnerRepository({required this.apiClient});

  final ApiClient apiClient;

  Future<List<PartnerProfile>> searchUsers(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];

    final response = await apiClient.get(
      AppConfig.usersSearch,
      queryParameters: {'q': trimmed},
    );

    if (response is List) {
      return response
          .whereType<Map<String, dynamic>>()
          .map(PartnerProfile.fromJson)
          .toList();
    }
    if (response is Map<String, dynamic> && response['users'] is List) {
      return (response['users'] as List)
          .whereType<Map<String, dynamic>>()
          .map(PartnerProfile.fromJson)
          .toList();
    }
    return const [];
  }

  Future<void> sendInvite({
    required String receiverId,
    required String goalId,
    required String goalTitle,
  }) async {
    await apiClient.post(
      AppConfig.partnersInvite,
      data: {
        'receiver_id': receiverId,
        'goal_id': goalId,
        'goal_title': goalTitle.trim(),
      },
    );
  }

  Future<PartnerOverviewData> fetchOverview() async {
    final response = await apiClient.get(AppConfig.partnersOverview);
    if (response is! Map<String, dynamic>) {
      throw const ApiException('Unable to load Study Partner overview.');
    }
    return PartnerOverviewData.fromJson(response);
  }

  Future<PartnerInvitation> respondToInvite({
    required String invitationId,
    required String status,
  }) async {
    final response = await apiClient.post(
      AppConfig.partnersRespond,
      data: {
        'invitation_id': invitationId,
        'status': status,
      },
    );

    if (response is Map<String, dynamic>) {
      final payload = response['partnership'] is Map<String, dynamic>
          ? response['partnership'] as Map<String, dynamic>
          : response;
      return PartnerInvitation.fromJson(payload);
    }
    throw const ApiException('Could not process invitation response.');
  }

  Future<void> sendInteraction({
    required String partnershipId,
    required String type,
    String? message,
  }) async {
    await apiClient.post(
      AppConfig.partnersInteract,
      data: {
        'partnership_id': partnershipId,
        'type': type,
        if (message != null && message.trim().isNotEmpty)
          'message': message.trim(),
      },
    );
  }
}
