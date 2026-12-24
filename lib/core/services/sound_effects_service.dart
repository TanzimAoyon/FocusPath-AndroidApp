import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';

/// Lightweight in-app foreground sound-effects engine powered by `just_audio`.
///
/// Plays instant harmonic feedback over the Android media stream so foreground
/// completions always chime audibly even on OEM launchers/OS builds (like Xiaomi
/// MIUI/HyperOS) that suppress foreground notification audio.
class SoundEffectsService {
  SoundEffectsService({AudioPlayer? player}) : _customPlayer = player;

  static const String taskDoneAsset = 'assets/audio/task_done_ding.ogg';
  static const String focusCompleteAsset =
      'assets/audio/focus_complete_chime.ogg';

  final AudioPlayer? _customPlayer;
  AudioPlayer? _player;
  bool _sessionConfigured = false;
  bool _disposed = false;
  String? _loadedAsset;

  AudioPlayer _ensurePlayer() {
    return _player ??= (_customPlayer ?? AudioPlayer());
  }

  Future<void> _ensureAudioSession() async {
    if (_sessionConfigured || _disposed) return;
    _sessionConfigured = true;
    try {
      final session = await AudioSession.instance;
      await session.configure(
        const AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.ambient,
          avAudioSessionMode: AVAudioSessionMode.defaultMode,
          androidAudioAttributes: AndroidAudioAttributes(
            contentType: AndroidAudioContentType.sonification,
            usage: AndroidAudioUsage.assistanceSonification,
          ),
          androidAudioFocusGainType:
              AndroidAudioFocusGainType.gainTransientMayDuck,
          androidWillPauseWhenDucked: false,
        ),
      );
    } catch (_) {
      // Safe no-op in headless tests or unsupported platforms.
    }
  }

  /// Plays the crisp Duolingo-style chime immediately when a To-Do or Practice completes.
  Future<void> playTaskDone({bool enabled = true}) {
    return _playAsset(taskDoneAsset, enabled: enabled, volume: 0.92);
  }

  /// Plays the warm harmonic completion chime when Focus Shield hits `00:00` in the foreground.
  Future<void> playFocusComplete({bool enabled = true}) {
    return _playAsset(focusCompleteAsset, enabled: enabled, volume: 1.0);
  }

  Future<void> _playAsset(
    String assetPath, {
    required bool enabled,
    required double volume,
  }) async {
    if (!enabled || _disposed) return;
    try {
      await _ensureAudioSession();
      final player = _ensurePlayer();
      await player.setLoopMode(LoopMode.off);
      await player.setVolume(volume.clamp(0.0, 1.0));
      if (_loadedAsset != assetPath) {
        await player.setAsset(assetPath);
        _loadedAsset = assetPath;
      } else {
        await player.seek(Duration.zero);
      }
      unawaited(player.play());
    } on MissingPluginException {
      // Safe no-op inside unit/widget tests.
    } on PlatformException catch (error) {
      debugPrint('SoundEffectsService playback error: ${error.message}');
    } catch (error) {
      debugPrint('SoundEffectsService playback skipped: $error');
    }
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    final p = _player;
    _player = null;
    if (p != null) {
      try {
        await p.stop();
        await p.dispose();
      } catch (_) {}
    }
  }
}
