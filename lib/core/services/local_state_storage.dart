import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../features/state/domain/app_state_model.dart';

/// Manages local device storage (`shared_preferences`) for:
/// 1. Guest Mode demo state (strictly local, never synced to Vercel/Supabase).
/// 2. Per-user offline cache keyed by `userId` (`focuspath_state_v1:user:<id>`).
class LocalStateStorage {
  const LocalStateStorage();

  static const _guestKey = 'focuspath_guest_state_v1';

  String _userKey(String userId) => 'focuspath_state_v1:user:$userId';

  Future<FocusPathAppState> loadGuestState() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_guestKey);
    if (raw == null || raw.isEmpty) {
      final demo = FocusPathAppState.guestDemo();
      await saveGuestState(demo);
      return demo;
    }
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return FocusPathAppState.fromJson(map);
    } catch (_) {
      final demo = FocusPathAppState.guestDemo();
      await saveGuestState(demo);
      return demo;
    }
  }

  Future<void> saveGuestState(FocusPathAppState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_guestKey, jsonEncode(state.toJson()));
  }

  Future<void> resetGuestState() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_guestKey);
  }

  Future<FocusPathAppState?> loadAccountCache(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_userKey(userId));
    if (raw == null || raw.isEmpty) return null;
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return FocusPathAppState.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  Future<void> saveAccountCache(String userId, FocusPathAppState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey(userId), jsonEncode(state.toJson()));
  }
}
