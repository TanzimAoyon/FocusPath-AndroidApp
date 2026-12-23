import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:just_audio/just_audio.dart';
import 'package:material_ui/material_ui.dart';

/// Metadata for each FocusPath ambient focus soundscape.
class AmbientSoundScene {
  const AmbientSoundScene({
    required this.id,
    required this.label,
    required this.subtitle,
    required this.icon,
    this.assetPath,
  });

  final String id;
  final String label;
  final String subtitle;
  final IconData icon;
  final String? assetPath;

  bool get isSilent => assetPath == null;
}

/// Complete catalog of ambient focus soundscapes (Off + 5 real CC0/royalty-free OGG loops).
class AmbientSoundCatalog {
  AmbientSoundCatalog._();

  static const String silenceId = 'silence';

  static const List<AmbientSoundScene> scenes = [
    AmbientSoundScene(
      id: silenceId,
      label: 'Off',
      subtitle: 'Pure silence',
      icon: Icons.volume_off_rounded,
    ),
    AmbientSoundScene(
      id: 'rain',
      label: 'Rain',
      subtitle: 'Steady rain on window',
      icon: Icons.water_drop_outlined,
      assetPath: 'assets/audio/rain.ogg',
    ),
    AmbientSoundScene(
      id: 'classroom',
      label: 'Real Classroom',
      subtitle: 'Subtle writing & study room',
      icon: Icons.school_outlined,
      assetPath: 'assets/audio/classroom.ogg',
    ),
    AmbientSoundScene(
      id: 'library',
      label: 'Library',
      subtitle: 'Quiet pages & soft room tone',
      icon: Icons.local_library_outlined,
      assetPath: 'assets/audio/library.ogg',
    ),
    AmbientSoundScene(
      id: 'forest',
      label: 'Forest',
      subtitle: 'Gentle wind through trees',
      icon: Icons.forest_outlined,
      assetPath: 'assets/audio/forest.ogg',
    ),
    AmbientSoundScene(
      id: 'morning',
      label: 'Morning',
      subtitle: 'Calm birds & soft breeze',
      icon: Icons.wb_twilight_rounded,
      assetPath: 'assets/audio/morning.ogg',
    ),
  ];

  static AmbientSoundScene byId(String? id) {
    final normalized = (id ?? silenceId).trim().toLowerCase();
    for (final scene in scenes) {
      if (scene.id == normalized) return scene;
    }
    return scenes.first;
  }

  static String normalizeId(String? id) => byId(id).id;
}

/// Lightweight ambient sound engine built on `just_audio` + `audio_session`:
/// - Seamless `LoopMode.one` playback of bundled `.ogg` loops
/// - Smooth fade-in and fade-out transitions
/// - Proper Android audio focus handling (pauses/ducks during phone calls & alarms)
/// - Clean teardown when Focus Shield ends
class AmbientAudioService {
  AmbientAudioService({
    AudioPlayer? initialPlayer,
    this.fadeDuration = const Duration(milliseconds: 650),
  }) : _player = initialPlayer;

  AudioPlayer? _player;
  final Duration fadeDuration;

  AudioSession? _session;
  StreamSubscription<AudioInterruptionEvent>? _interruptionSub;
  StreamSubscription<void>? _becomingNoisySub;

  String _currentSceneId = AmbientSoundCatalog.silenceId;
  double _targetVolume = 0.65;
  bool _isPlaying = false;
  bool _pausedByInterruption = false;
  bool _isDucked = false;
  bool _sessionConfigured = false;
  int _fadeToken = 0;

  String get currentSceneId => _currentSceneId;
  double get volume => _targetVolume;
  bool get isPlaying => _isPlaying;

  AudioPlayer _ensurePlayer() {
    _player ??= AudioPlayer();
    return _player!;
  }

  Future<void> _ensureAudioSession() async {
    if (_sessionConfigured) return;
    _sessionConfigured = true;

    try {
      final session = await AudioSession.instance;
      await session.configure(
        const AudioSessionConfiguration(
          avAudioSessionCategory: AVAudioSessionCategory.playback,
          avAudioSessionCategoryOptions:
              AVAudioSessionCategoryOptions.mixWithOthers,
          avAudioSessionMode: AVAudioSessionMode.defaultMode,
          avAudioSessionRouteSharingPolicy:
              AVAudioSessionRouteSharingPolicy.defaultPolicy,
          avAudioSessionSetActiveOptions: AVAudioSessionSetActiveOptions.none,
          androidAudioAttributes: AndroidAudioAttributes(
            contentType: AndroidAudioContentType.music,
            flags: AndroidAudioFlags.none,
            usage: AndroidAudioUsage.media,
          ),
          androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
          androidWillPauseWhenDucked: false,
        ),
      );

      _session = session;

      _interruptionSub = session.interruptionEventStream.listen((event) {
        if (event.begin) {
          switch (event.type) {
            case AudioInterruptionType.duck:
              if (_isPlaying && !_isDucked) {
                _isDucked = true;
                unawaited(_setPlayerVolumeSafe(_targetVolume * 0.25));
              }
              break;
            case AudioInterruptionType.pause:
            case AudioInterruptionType.unknown:
              if (_isPlaying) {
                _pausedByInterruption = true;
                unawaited(pause(fade: false));
              }
              break;
          }
        } else {
          switch (event.type) {
            case AudioInterruptionType.duck:
              if (_isDucked) {
                _isDucked = false;
                unawaited(_setPlayerVolumeSafe(_targetVolume));
              }
              break;
            case AudioInterruptionType.pause:
              if (_pausedByInterruption) {
                _pausedByInterruption = false;
                unawaited(resume(fade: true));
              }
              break;
            case AudioInterruptionType.unknown:
              _pausedByInterruption = false;
              break;
          }
        }
      });

      _becomingNoisySub = session.becomingNoisyEventStream.listen((_) {
        if (_isPlaying) {
          unawaited(pause(fade: false));
        }
      });
    } catch (error) {
      debugPrint('AmbientAudioService audio session init skipped: $error');
    }
  }

  /// Selects and plays an ambient sound scene (or fades out & stops if `silence`).
  Future<void> playScene(String sceneId, {double? volume}) async {
    final scene = AmbientSoundCatalog.byId(sceneId);
    if (volume != null) {
      _targetVolume = volume.clamp(0.0, 1.0);
    }

    if (scene.isSilent) {
      _currentSceneId = AmbientSoundCatalog.silenceId;
      await stop(fade: true);
      return;
    }

    await _ensureAudioSession();

    final switchingTrack = _currentSceneId != scene.id;
    _currentSceneId = scene.id;
    _pausedByInterruption = false;
    _isDucked = false;

    try {
      final player = _ensurePlayer();
      if (_isPlaying && switchingTrack) {
        await _fadeVolume(from: _targetVolume, to: 0.0, duration: const Duration(milliseconds: 280));
        await player.stop();
      }

      if (switchingTrack || player.audioSource == null) {
        await player.setAsset(scene.assetPath!);
        await player.setLoopMode(LoopMode.one);
      }

      await _session?.setActive(true);
      await player.setVolume(0.0);
      _isPlaying = true;
      unawaited(player.play());
      await _fadeVolume(from: 0.0, to: _targetVolume, duration: fadeDuration);
    } catch (error) {
      _isPlaying = false;
      debugPrint('AmbientAudioService.playScene failed ($sceneId): $error');
    }
  }

  /// Updates the ambient playback volume immediately (0.0 to 1.0).
  Future<void> setVolume(double volume) async {
    _fadeToken++;
    _targetVolume = volume.clamp(0.0, 1.0);
    final effective = _isDucked ? _targetVolume * 0.25 : _targetVolume;
    await _setPlayerVolumeSafe(effective);
  }

  /// Pauses playback with an optional smooth fade-out.
  Future<void> pause({bool fade = true}) async {
    if (!_isPlaying) return;
    _isPlaying = false;
    try {
      final player = _player;
      if (player == null) return;
      if (fade) {
        await _fadeVolume(
          from: _isDucked ? _targetVolume * 0.25 : _targetVolume,
          to: 0.0,
          duration: const Duration(milliseconds: 350),
        );
      }
      await player.pause();
    } catch (error) {
      debugPrint('AmbientAudioService.pause failed: $error');
    }
  }

  /// Resumes the currently selected scene (if not silent) with an optional fade-in.
  Future<void> resume({bool fade = true}) async {
    final scene = AmbientSoundCatalog.byId(_currentSceneId);
    if (scene.isSilent) return;
    try {
      final player = _ensurePlayer();
      if (player.audioSource == null) {
        await playScene(scene.id);
        return;
      }
      await _session?.setActive(true);
      _isPlaying = true;
      _pausedByInterruption = false;
      if (fade) {
        await player.setVolume(0.0);
        unawaited(player.play());
        await _fadeVolume(from: 0.0, to: _targetVolume, duration: fadeDuration);
      } else {
        await player.setVolume(_targetVolume);
        unawaited(player.play());
      }
    } catch (error) {
      _isPlaying = false;
      debugPrint('AmbientAudioService.resume failed: $error');
    }
  }

  /// Stops playback and releases Android audio focus cleanly.
  Future<void> stop({bool fade = true}) async {
    _pausedByInterruption = false;
    _isDucked = false;
    final wasPlaying = _isPlaying;
    _isPlaying = false;

    try {
      final player = _player;
      if (player != null) {
        if (fade && wasPlaying) {
          await _fadeVolume(
            from: _targetVolume,
            to: 0.0,
            duration: const Duration(milliseconds: 380),
          );
        }
        await player.stop();
      }
      await _session?.setActive(false);
    } catch (error) {
      debugPrint('AmbientAudioService.stop failed: $error');
    }
  }

  /// Releases all player resources and subscriptions.
  Future<void> dispose() async {
    _fadeToken++;
    _isPlaying = false;
    await _interruptionSub?.cancel();
    await _becomingNoisySub?.cancel();
    _interruptionSub = null;
    _becomingNoisySub = null;
    try {
      await _player?.stop();
      await _player?.dispose();
    } catch (_) {}
    _player = null;
    try {
      await _session?.setActive(false);
    } catch (_) {}
  }

  Future<void> _setPlayerVolumeSafe(double v) async {
    try {
      await _player?.setVolume(v.clamp(0.0, 1.0));
    } catch (_) {}
  }

  Future<void> _fadeVolume({
    required double from,
    required double to,
    required Duration duration,
  }) async {
    final token = ++_fadeToken;
    const steps = 10;
    if (duration <= Duration.zero) {
      await _setPlayerVolumeSafe(to);
      return;
    }
    final stepDelay = Duration(
      milliseconds: (duration.inMilliseconds / steps).round().clamp(10, 200),
    );
    for (var i = 1; i <= steps; i++) {
      if (token != _fadeToken) return;
      final t = i / steps;
      final value = from + (to - from) * t;
      await _setPlayerVolumeSafe(value);
      if (i < steps) {
        await Future<void>.delayed(stepDelay);
      }
    }
  }
}
