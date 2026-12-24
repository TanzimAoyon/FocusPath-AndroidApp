import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../state/domain/partner_models.dart';
import '../data/partner_repository.dart';

class PartnerHubState {
  const PartnerHubState({
    this.overview = const PartnerOverviewData(),
    this.isLoading = false,
    this.errorMessage,
    this.seenInviteIds = const {},
    this.seenInteractionIds = const {},
  });

  final PartnerOverviewData overview;
  final bool isLoading;
  final String? errorMessage;
  final Set<String> seenInviteIds;
  final Set<String> seenInteractionIds;

  PartnerHubState copyWith({
    PartnerOverviewData? overview,
    bool? isLoading,
    String? errorMessage,
    bool clearError = false,
    Set<String>? seenInviteIds,
    Set<String>? seenInteractionIds,
  }) {
    return PartnerHubState(
      overview: overview ?? this.overview,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      seenInviteIds: seenInviteIds ?? this.seenInviteIds,
      seenInteractionIds: seenInteractionIds ?? this.seenInteractionIds,
    );
  }
}

final partnerControllerProvider =
    NotifierProvider<PartnerController, PartnerHubState>(PartnerController.new);

class PartnerController extends Notifier<PartnerHubState> {
  @override
  PartnerHubState build() {
    ref.listen<(AuthStatus, String?)>(
      authControllerProvider.select((s) => (s.status, s.account?.userId)),
      (previous, next) {
        if (next.$1 != AuthStatus.authenticated || previous?.$2 != next.$2) {
          state = const PartnerHubState();
        }
      },
    );
    return const PartnerHubState();
  }

  void reset() {
    state = const PartnerHubState();
  }

  PartnerRepository get _repo => ref.read(partnerRepositoryProvider);

  /// Loads `GET /api/partners/overview` for signed-in accounts, syncs accepted
  /// Shared Goals into `AuthController`, and triggers native Android local
  /// notifications for any newly received invites or nudges/boosts.
  ///
  /// Strictly no-ops in Guest Mode.
  Future<void> loadOverview() async {
    final session = ref.read(authControllerProvider);
    if (session.isGuest || !(session.account?.isAuthenticated ?? false)) {
      state = const PartnerHubState();
      return;
    }

    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final overview = await _repo.fetchOverview();
      await ref
          .read(authControllerProvider.notifier)
          .syncSharedGoalsFromPartnerships(overview.active);

      final notifications = ref.read(notificationServiceProvider);
      final nextSeenInvites = {...state.seenInviteIds};
      final nextSeenInteractions = {...state.seenInteractionIds};

      var notifOffset = 0;
      for (final invite in overview.incoming) {
        if (invite.id.isNotEmpty && !nextSeenInvites.contains(invite.id)) {
          nextSeenInvites.add(invite.id);
          final sender = invite.senderName.isNotEmpty
              ? invite.senderName
              : invite.partner.displayName;
          await notifications.showPartnerNotification(
            offsetId: notifOffset++,
            title: 'New Study Partner Invite',
            body: '$sender invited you to collaborate on "${invite.goalTitle}".',
            payload: 'partner_invite:${invite.id}',
          );
        }
      }

      for (final interaction in overview.interactions) {
        if (interaction.id.isNotEmpty &&
            !interaction.isRead &&
            !nextSeenInteractions.contains(interaction.id)) {
          nextSeenInteractions.add(interaction.id);
          final sender = interaction.sender?.displayName ?? 'Your study partner';
          final title = interaction.type == 'xp_boost'
              ? '+25 XP Boost from $sender'
              : 'Nudge from $sender';
          await notifications.showPartnerNotification(
            offsetId: 50 + (notifOffset++),
            title: title,
            body: interaction.message.isNotEmpty
                ? interaction.message
                : 'Keep going on your shared goal!',
            payload: 'partner_interaction:${interaction.id}',
          );
        }
      }

      state = state.copyWith(
        overview: overview,
        isLoading: false,
        seenInviteIds: nextSeenInvites,
        seenInteractionIds: nextSeenInteractions,
      );
    } on ApiException catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: ApiClient.sanitizeMessage(
          error.message,
          statusCode: error.statusCode,
        ),
      );
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Could not load study partner updates.',
      );
    }
  }

  Future<List<PartnerProfile>> searchUsers(String query) async {
    final session = ref.read(authControllerProvider);
    if (session.isGuest || !(session.account?.isAuthenticated ?? false)) {
      return const [];
    }
    return _repo.searchUsers(query);
  }

  Future<String?> sendInvite({
    required String receiverId,
    required String goalId,
    required String goalTitle,
  }) async {
    try {
      await _repo.sendInvite(
        receiverId: receiverId,
        goalId: goalId,
        goalTitle: goalTitle,
      );
      await loadOverview();
      return null;
    } on ApiException catch (error) {
      return ApiClient.sanitizeMessage(
        error.message,
        statusCode: error.statusCode,
      );
    } catch (_) {
      return 'Could not send invitation right now.';
    }
  }

  Future<String?> respondToInvite({
    required String invitationId,
    required String status,
  }) async {
    try {
      final partnership = await _repo.respondToInvite(
        invitationId: invitationId,
        status: status,
      );
      if (status == 'accepted') {
        await ref
            .read(authControllerProvider.notifier)
            .syncSharedGoalsFromPartnerships([partnership]);
      }
      await loadOverview();
      return null;
    } on ApiException catch (error) {
      return ApiClient.sanitizeMessage(
        error.message,
        statusCode: error.statusCode,
      );
    } catch (_) {
      return 'Could not respond to that invitation.';
    }
  }

  Future<String?> sendInteraction({
    required String partnershipId,
    required String type,
  }) async {
    try {
      await _repo.sendInteraction(partnershipId: partnershipId, type: type);
      await loadOverview();
      return null;
    } on ApiException catch (error) {
      return ApiClient.sanitizeMessage(
        error.message,
        statusCode: error.statusCode,
      );
    } catch (_) {
      return 'Could not send partner support right now.';
    }
  }
}
