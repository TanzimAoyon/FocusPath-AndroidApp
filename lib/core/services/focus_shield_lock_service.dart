import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

/// Native Android Focus Shield hook combining:
/// 1. Screen wakelock (`wakelock_plus`) so countdown timers stay active.
/// 2. Android Screen Pinning / Lock Task Mode via `MethodChannel`
///    (`com.focuspath/screen_lock` -> `MainActivity.kt` `startLockTask()` / `stopLockTask()` / `isInLockTaskMode()`).
class FocusShieldLockService {
  const FocusShieldLockService({
    MethodChannel? channel,
  }) : _channel = channel ?? const MethodChannel('com.focuspath/screen_lock');

  final MethodChannel _channel;

  bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Keeps the screen awake while Focus Shield is running.
  Future<void> enableWakelock() async {
    try {
      await WakelockPlus.enable();
    } catch (error) {
      debugPrint('WakelockPlus.enable failed: $error');
    }
  }

  /// Releases the screen wakelock when Focus Shield finishes or pauses.
  Future<void> disableWakelock() async {
    try {
      await WakelockPlus.disable();
    } catch (error) {
      debugPrint('WakelockPlus.disable failed: $error');
    }
  }

  /// Starts Android Screen Pinning (`Activity.startLockTask`) for Strict Lock Mode.
  /// Returns `true` if screen pinning was initiated successfully.
  Future<bool> startStrictScreenLock() async {
    await enableWakelock();
    if (!isAndroid) return false;

    try {
      final started = await _channel.invokeMethod<bool>('startLockTask');
      return started ?? false;
    } on PlatformException catch (error) {
      debugPrint('startLockTask platform error: ${error.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Exits Android Screen Pinning (`Activity.stopLockTask`) and releases wakelock.
  Future<bool> stopStrictScreenLock() async {
    await disableWakelock();
    if (!isAndroid) return false;

    try {
      final stopped = await _channel.invokeMethod<bool>('stopLockTask');
      return stopped ?? false;
    } on PlatformException catch (error) {
      debugPrint('stopLockTask platform error: ${error.message}');
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Checks whether the Android Activity is currently in Lock Task (pinned) mode.
  Future<bool> isInStrictScreenLock() async {
    if (!isAndroid) return false;
    try {
      final locked = await _channel.invokeMethod<bool>('isInLockTaskMode');
      return locked ?? false;
    } catch (_) {
      return false;
    }
  }
}
