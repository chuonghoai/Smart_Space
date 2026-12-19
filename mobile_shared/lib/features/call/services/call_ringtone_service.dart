import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

/// Active audio tone mode managed by [CallRingtoneService].
enum CallToneMode {
  none,
  ringtone,
  ringback,
}

/// Low-level player abstraction enabling deterministic unit tests without
/// invoking native audio platform channels.
abstract class CallTonePlayer {
  Future<void> playLoopAsset({
    required String assetPath,
    required double volume,
    AudioContext? audioContext,
  });

  Future<void> setAudioContext(AudioContext audioContext);

  Future<void> stopAndRelease();

  Future<void> dispose();
}

class _AudioPlayersTonePlayer implements CallTonePlayer {
  AudioPlayer? _player;

  bool get _supportsAudioContext =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  AudioPlayer _ensurePlayer() {
    final existing = _player;
    if (existing != null) return existing;
    final created = AudioPlayer();
    created.audioCache = AudioCache(prefix: 'packages/mobile_shared/assets/');
    _player = created;
    return created;
  }

  @override
  Future<void> playLoopAsset({
    required String assetPath,
    required double volume,
    AudioContext? audioContext,
  }) async {
    final player = _ensurePlayer();
    player.audioCache = AudioCache(prefix: 'packages/mobile_shared/assets/');
    await player.setReleaseMode(ReleaseMode.loop);
    await player.setVolume(volume);
    if (audioContext != null && _supportsAudioContext) {
      try {
        await player.setAudioContext(audioContext);
      } catch (e) {
        debugPrint('[CallRingtoneService] AudioContext setup skipped: $e');
      }
    }
    await player.play(AssetSource(assetPath));
  }

  @override
  Future<void> setAudioContext(AudioContext audioContext) async {
    if (!_supportsAudioContext) return;
    final player = _player;
    if (player == null) return;
    await player.setAudioContext(audioContext);
  }

  @override
  Future<void> stopAndRelease() async {
    final player = _player;
    if (player == null) return;
    await player.stop();
    await player.release();
  }

  @override
  Future<void> dispose() async {
    final player = _player;
    _player = null;
    if (player == null) return;
    await player.dispose();
  }
}

class CallRingtoneService {
  CallRingtoneService._({CallTonePlayer? player})
      : _player = player ?? _AudioPlayersTonePlayer();

  @visibleForTesting
  CallRingtoneService.forTesting(CallTonePlayer player) : _player = player;

  static final CallRingtoneService instance = CallRingtoneService._();

  static const String ringtoneAsset = 'audio/call_ringtone.wav';
  static const String ringbackAsset = 'audio/call_ringback.wav';
  static const double ringtoneVolume = 1.0;
  static const double ringbackVolume = 0.75;

  final CallTonePlayer _player;
  String? _activeCallId;
  CallToneMode _mode = CallToneMode.none;
  bool _ringbackUseSpeaker = false;
  int _generation = 0;

  bool get isRinging => _mode == CallToneMode.ringtone;
  bool get isRingback => _mode == CallToneMode.ringback;
  bool get isRingbackSpeakerOn =>
      _mode == CallToneMode.ringback && _ringbackUseSpeaker;
  bool get isPlaying => _mode != CallToneMode.none;
  CallToneMode get activeMode => _mode;
  String? get activeCallId => _activeCallId;

  AudioContext _buildRingtoneContext() {
    return AudioContext(
      android: const AudioContextAndroid(
        isSpeakerphoneOn: true,
        audioMode: AndroidAudioMode.ringtone,
        contentType: AndroidContentType.sonification,
        usageType: AndroidUsageType.notificationRingtone,
        audioFocus: AndroidAudioFocus.gainTransient,
      ),
      iOS: AudioContextIOS(
        category: AVAudioSessionCategory.playback,
      ),
    );
  }

  AudioContext _buildRingbackContext({required bool useSpeaker}) {
    return AudioContext(
      android: AudioContextAndroid(
        isSpeakerphoneOn: useSpeaker,
        audioMode: AndroidAudioMode.inCommunication,
        contentType: AndroidContentType.sonification,
        usageType: AndroidUsageType.voiceCommunicationSignalling,
        audioFocus: AndroidAudioFocus.gainTransientMayDuck,
      ),
      iOS: AudioContextIOS(
        category: AVAudioSessionCategory.playAndRecord,
        options: useSpeaker
            ? const {
                AVAudioSessionOptions.defaultToSpeaker,
                AVAudioSessionOptions.allowBluetooth,
              }
            : const {
                AVAudioSessionOptions.allowBluetooth,
              },
      ),
    );
  }

  /// Plays the CC0 incoming call ringtone in a single-instance loop.
  /// Must ONLY be called after the receiver device has confirmed the incoming call UI/notification is ready.
  Future<void> startRinging(String callId) async {
    if (callId.isEmpty) return;
    if (_mode == CallToneMode.ringtone && _activeCallId == callId) {
      return; // Prevent duplicate concurrent ringtones for the same CallSession
    }
    await _startTone(
      callId: callId,
      mode: CallToneMode.ringtone,
      assetPath: ringtoneAsset,
      volume: ringtoneVolume,
      audioContext: _buildRingtoneContext(),
    );
  }

  /// Plays the CC0 outgoing call ringback tone in a single-instance loop.
  /// Must ONLY be called after the callee device has confirmed ringing (`CallStatus.ringing`).
  Future<void> startRingback(String callId, {bool useSpeaker = false}) async {
    if (callId.isEmpty) return;
    if (_mode == CallToneMode.ringback && _activeCallId == callId) {
      if (_ringbackUseSpeaker != useSpeaker) {
        await setRingbackSpeaker(useSpeaker);
      }
      return; // Prevent duplicate concurrent ringback tones for the same CallSession
    }
    await _startTone(
      callId: callId,
      mode: CallToneMode.ringback,
      assetPath: ringbackAsset,
      volume: ringbackVolume,
      audioContext: _buildRingbackContext(useSpeaker: useSpeaker),
      useSpeaker: useSpeaker,
    );
  }

  /// Updates earpiece vs speaker routing while an outgoing ringback tone is active.
  Future<void> setRingbackSpeaker(bool useSpeaker) async {
    if (_mode != CallToneMode.ringback) return;
    _ringbackUseSpeaker = useSpeaker;
    try {
      await _player.setAudioContext(
        _buildRingbackContext(useSpeaker: useSpeaker),
      );
    } catch (e) {
      debugPrint('[CallRingtoneService] Unable to update ringback speaker route: $e');
    }
  }

  Future<void> _startTone({
    required String callId,
    required CallToneMode mode,
    required String assetPath,
    required double volume,
    required AudioContext audioContext,
    bool useSpeaker = false,
  }) async {
    await stopRinging();

    final gen = ++_generation;
    _activeCallId = callId;
    _mode = mode;
    _ringbackUseSpeaker = mode == CallToneMode.ringback ? useSpeaker : false;

    try {
      await _player.playLoopAsset(
        assetPath: assetPath,
        volume: volume,
        audioContext: audioContext,
      );
      if (_generation != gen) {
        // Stop/replace occurred while playback was starting — prevent leaked audio.
        if (_mode == CallToneMode.none) {
          try {
            await _player.stopAndRelease();
          } catch (_) {}
        }
      }
    } catch (e) {
      // Browser autoplay policies or platform audio focus constraints may block playback before interaction
      debugPrint('[CallRingtoneService] Unable to start ${mode.name}: $e');
      if (_generation == gen) {
        _mode = CallToneMode.none;
        _activeCallId = null;
        _ringbackUseSpeaker = false;
      }
    }
  }

  /// Stops whichever call tone (incoming ringtone or outgoing ringback) is currently active
  /// and releases native player resources so WebRTC audio focus is not contested.
  Future<void> stopRinging([String? callId]) async {
    if (callId != null && _activeCallId != null && _activeCallId != callId) {
      return;
    }
    final wasPlaying = _mode != CallToneMode.none || _activeCallId != null;
    _generation++;
    _mode = CallToneMode.none;
    _activeCallId = null;
    _ringbackUseSpeaker = false;
    if (!wasPlaying) {
      return;
    }
    try {
      await _player.stopAndRelease();
    } catch (e) {
      debugPrint('[CallRingtoneService] Error stopping call tone: $e');
    }
  }

  /// Convenience helper to stop playback only if an outgoing ringback tone is active.
  Future<void> stopRingback([String? callId]) async {
    if (_mode != CallToneMode.ringback) return;
    await stopRinging(callId);
  }

  Future<void> dispose() async {
    await stopRinging();
    try {
      await _player.dispose();
    } catch (_) {}
  }
}

final callRingtoneService = CallRingtoneService.instance;
