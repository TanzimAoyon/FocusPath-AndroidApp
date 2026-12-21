import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../domain/app_state_model.dart';

/// Communicates with FocusPath's Vercel `/api/state` endpoint for authenticated users.
///
/// Matches `Backend/server.js`:
/// - `GET /api/state` returns the raw `app_state.data` JSON object or `null` for new accounts.
/// - `PUT /api/state` accepts the raw `app_state.data` JSON object and invokes `save_app_state(p_data)`.
class AppStateRepository {
  const AppStateRepository({required this.apiClient});

  final ApiClient apiClient;

  Future<FocusPathAppState?> fetchRemoteState() async {
    final response = await apiClient.get(AppConfig.appState);
    if (response == null) return null;

    if (response is Map<String, dynamic>) {
      // Handle both raw state JSON (Backend/server.js) and defensive `{ data: ... }` wrapper.
      if (response.containsKey('data') &&
          response.length == 1 &&
          response['data'] is Map<String, dynamic>) {
        return FocusPathAppState.fromJson(
          response['data'] as Map<String, dynamic>,
        );
      }
      if (response.isEmpty) return null;
      return FocusPathAppState.fromJson(response);
    }
    return null;
  }

  Future<void> saveRemoteState(FocusPathAppState state) async {
    await apiClient.put(
      AppConfig.appState,
      data: state.toJson(),
    );
  }
}
