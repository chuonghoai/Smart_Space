import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/features/call/data/call_api_service.dart';
import 'package:mobile_shared/features/call/models/call_models.dart';
import 'package:mobile_shared/features/call/providers/call_controller.dart';
import 'package:mobile_shared/features/call/services/call_ringtone_service.dart';
import 'package:mobile_shared/features/call/services/call_webrtc_engine.dart';
import 'package:mobile_shared/features/call/services/call_ws_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    FlutterSecureStorage.setMockInitialValues({});
    const permissionChannel =
        MethodChannel('flutter.baseflow.com/permissions/methods');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(permissionChannel, (call) async {
      if (call.method == 'checkPermissionStatus') {
        return 1; // PermissionStatus.granted
      }
      if (call.method == 'requestPermissions') {
        return <int, int>{7: 1}; // microphone granted
      }
      return 1;
    });
  });

  group('I-SMP-020 Ringback audio asset integrity', () {
    // Test Case ID: SMP-745
    // Description: Tệp call_ringback.wav tồn tại, đúng định dạng WAV, khác nhạc chuông và đã khai báo (I-SMP-020).
    test('call_ringback.wav exists, is valid PCM WAV, distinct from ringtone, and declared', () {
      final ringbackFile = File('assets/audio/call_ringback.wav');
      final ringtoneFile = File('assets/audio/call_ringtone.wav');
      expect(ringbackFile.existsSync(), isTrue);
      expect(ringtoneFile.existsSync(), isTrue);

      final bytes = ringbackFile.readAsBytesSync();
      expect(bytes.length, greaterThan(44));
      expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF');
      expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE');
      // Ensure distinct audio from incoming ringtone
      expect(bytes.length, isNot(ringtoneFile.readAsBytesSync().length));

      final pubspec = File('pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('assets/audio/call_ringback.wav'));

      final licenseDoc = File('assets/audio/LICENSE-AUDIO.md').readAsStringSync();
      expect(licenseDoc, contains('call_ringback.wav'));
      expect(licenseDoc, contains('CC0'));
    });
  });

  group('I-SMP-020 CallRingtoneService ringback behavior', () {
    // Test Case ID: SMP-746
    // Description: Phát ringback một instance duy nhất và bỏ qua lời gọi lặp (I-SMP-020).
    test('plays ringback asset in single instance and deduplicates repeated calls', () async {
      final player = _FakeCallTonePlayer();
      final service = CallRingtoneService.forTesting(player);

      await service.startRingback('call-1');
      expect(service.isRingback, isTrue);
      expect(service.isRinging, isFalse);
      expect(service.isPlaying, isTrue);
      expect(service.activeCallId, 'call-1');
      expect(player.playCalls.length, 1);
      expect(player.playCalls.first.assetPath, CallRingtoneService.ringbackAsset);
      expect(player.playCalls.first.volume, CallRingtoneService.ringbackVolume);
      expect(
        player.playCalls.first.audioContext?.android.isSpeakerphoneOn,
        isFalse,
      );

      // Duplicate call for same callId should not start another playback instance
      await service.startRingback('call-1');
      expect(player.playCalls.length, 1);

      // Updating speaker routing updates AudioContext without double playback
      await service.setRingbackSpeaker(true);
      expect(player.playCalls.length, 1);
      expect(player.contextUpdates.length, 1);
      expect(player.contextUpdates.first.android.isSpeakerphoneOn, isTrue);

      await service.dispose();
    });

    // Test Case ID: SMP-747
    // Description: stopRinging() dừng ringback đang phát cho các nơi gọi chung (I-SMP-020).
    test('stopRinging() stops active ringback for AuthService / AdminSosAlertService callers', () async {
      final player = _FakeCallTonePlayer();
      final service = CallRingtoneService.forTesting(player);

      await service.startRingback('call-1');
      expect(service.isRingback, isTrue);

      // Mismatched callId must not stop active ringback
      await service.stopRinging('other-call');
      expect(service.isRingback, isTrue);

      // Wildcard stopRinging() (no callId) stops ringback too
      await service.stopRinging();
      expect(service.isRingback, isFalse);
      expect(service.isPlaying, isFalse);
      expect(service.activeCallId, isNull);
      expect(player.stopCount, 1);

      // Calling stopRinging again while already idle must NOT invoke player.stopAndRelease()
      // so an ongoing WebRTC call's audio focus / speakerphone is never disturbed.
      await service.stopRinging();
      expect(player.stopCount, 1);

      await service.dispose();
    });

    // Test Case ID: SMP-748
    // Description: startRingback giữ trạng thái loa ngoài, stopRinging không ghi đè (I-SMP-020).
    test('startRingback preserves useSpeaker=true without stopRinging overwriting speaker state', () async {
      final player = _FakeCallTonePlayer();
      final service = CallRingtoneService.forTesting(player);

      await service.startRingback('call-spk-1', useSpeaker: true);
      expect(service.isRingback, isTrue);
      expect(service.isRingbackSpeakerOn, isTrue);
      expect(
        player.playCalls.single.audioContext?.android.isSpeakerphoneOn,
        isTrue,
      );

      // Re-invoking with the same useSpeaker=true must be a clean no-op
      await service.startRingback('call-spk-1', useSpeaker: true);
      expect(player.playCalls.length, 1);
      expect(player.contextUpdates, isEmpty);

      // Switching back to earpiece (useSpeaker=false) MUST detect state change and update context
      await service.startRingback('call-spk-1', useSpeaker: false);
      expect(service.isRingbackSpeakerOn, isFalse);
      expect(player.contextUpdates.length, 1);
      expect(player.contextUpdates.single.android.isSpeakerphoneOn, isFalse);

      await service.dispose();
    });

    // Test Case ID: SMP-749
    // Description: Chuyển từ nhạc chuông sang ringback không bị phát chồng (I-SMP-020).
    test('switches cleanly from ringtone to ringback without overlapping instances', () async {
      final player = _FakeCallTonePlayer();
      final service = CallRingtoneService.forTesting(player);

      await service.startRinging('incoming-1');
      expect(service.isRinging, isTrue);
      expect(player.playCalls.last.assetPath, CallRingtoneService.ringtoneAsset);

      final stopsBeforeSwitch = player.stopCount;
      await service.startRingback('outgoing-2');
      expect(player.stopCount, greaterThan(stopsBeforeSwitch));
      expect(service.isRingback, isTrue);
      expect(service.isRinging, isFalse);
      expect(service.activeCallId, 'outgoing-2');
      expect(player.playCalls.last.assetPath, CallRingtoneService.ringbackAsset);

      await service.dispose();
    });

    // Test Case ID: SMP-750
    // Description: stopRinging chạy đua với startRingback đang thực hiện không làm rò rỉ âm thanh (I-SMP-020).
    test('handles stopRinging racing with in-flight startRingback without leaking playback', () async {
      final playCompleter = Completer<void>();
      final player = _FakeCallTonePlayer(playCompleter: playCompleter);
      final service = CallRingtoneService.forTesting(player);

      final startFuture = service.startRingback('call-race');
      await Future<void>.delayed(Duration.zero);

      // Stop arrives before platform play() finishes
      await service.stopRinging('call-race');
      final stopsAfterCancel = player.stopCount;

      playCompleter.complete();
      await startFuture;

      expect(service.isRingback, isFalse);
      expect(service.isPlaying, isFalse);
      expect(player.stopCount, greaterThan(stopsAfterCancel));

      await service.dispose();
    });

    // Test Case ID: SMP-751
    // Description: Khôi phục an toàn khi nền tảng hoặc trình duyệt chặn tự phát âm thanh (I-SMP-020).
    test('recovers safely when platform/web autoplay blocks playback', () async {
      final player = _FakeCallTonePlayer(
        playError: StateError('NotAllowedError: play() blocked by autoplay policy'),
      );
      final service = CallRingtoneService.forTesting(player);

      await service.startRingback('call-web-blocked');
      expect(service.isRingback, isFalse);
      expect(service.isPlaying, isFalse);
      expect(service.activeCallId, isNull);

      await service.dispose();
    });
  });

  group('I-SMP-020 CallController outgoing ringback lifecycle', () {
    // Test Case ID: SMP-752
    // Description: Không phát ringback khi đang kết nối, phát khi CALL_RINGING và dừng trước khi khởi tạo WebRTC lúc CALL_ACCEPTED (I-SMP-020).
    test('does not play ringback in connecting, plays on CALL_RINGING, stops strictly before WebRTC init on CALL_ACCEPTED', () async {
      final timeline = <String>[];
      final fakeWs = _FakeCallWsService();
      final fakeApi = _FakeCallApiService(callId: 'call-accept-1');
      final fakePlayer = _FakeCallTonePlayer(timeline: timeline);
      final ringtoneService = CallRingtoneService.forTesting(fakePlayer);
      final fakeEngine = _FakeCallWebRtcEngine(timeline: timeline);

      final controller = CallController(
        wsService: fakeWs,
        apiService: fakeApi,
        engineFactory: () => fakeEngine,
        ringtoneService: ringtoneService,
        isWsConnected: () => true,
        setupSyncInterval: const Duration(seconds: 30),
      );

      final started = await controller.startCall(
        targetUserId: 'u-receiver',
        peerName: 'Receiver',
      );
      expect(started, isTrue);
      expect(controller.state.status, CallStatus.connecting);
      expect(ringtoneService.isRingback, isFalse);
      expect(fakePlayer.playCalls, isEmpty);

      // Receiver confirms ringing -> start ringback once
      fakeWs.emit({'eventType': 'CALL_RINGING', 'callId': 'call-accept-1'});
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(controller.state.status, CallStatus.ringing);
      expect(ringtoneService.isRingback, isTrue);
      expect(fakePlayer.playCalls.length, 1);
      expect(fakePlayer.playCalls.first.assetPath, CallRingtoneService.ringbackAsset);

      // Duplicate CALL_RINGING should not trigger second playback
      fakeWs.emit({'eventType': 'CALL_RINGING', 'callId': 'call-accept-1'});
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(fakePlayer.playCalls.length, 1);

      // Receiver accepts -> ringback stops BEFORE WebRTC engine initializes
      fakeWs.emit({'eventType': 'CALL_ACCEPTED', 'callId': 'call-accept-1'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(controller.state.status, CallStatus.accepted);
      expect(ringtoneService.isRingback, isFalse);
      expect(ringtoneService.isPlaying, isFalse);
      expect(fakeEngine.initializeCalled, isTrue);

      final lastStopBeforeEngine = timeline.lastIndexOf('stop');
      final engineInitIndex = timeline.indexOf('engine_init');
      expect(lastStopBeforeEngine, isNonNegative);
      expect(engineInitIndex, greaterThan(lastStopBeforeEngine));

      controller.dispose();
      fakeWs.close();
    });

    // Test Case ID: SMP-753
    // Description: Phát ringback khi sự kiện CALL_RINGING đến sớm trước khi initiateCall trả về (I-SMP-020).
    test('starts ringback when early CALL_RINGING was buffered before initiateCall returned', () async {
      final fakeWs = _FakeCallWsService();
      final initiateCompleter = Completer<ApiResponse<CallSessionModel>>();
      final fakeApi = _FakeCallApiService(
        callId: 'call-early-rb',
        initiateCompleter: initiateCompleter,
      );
      final fakePlayer = _FakeCallTonePlayer();
      final ringtoneService = CallRingtoneService.forTesting(fakePlayer);

      final controller = CallController(
        wsService: fakeWs,
        apiService: fakeApi,
        engineFactory: () => _FakeCallWebRtcEngine(),
        ringtoneService: ringtoneService,
        isWsConnected: () => true,
        setupSyncInterval: const Duration(seconds: 30),
      );

      final startFuture = controller.startCall(
        targetUserId: 'u-receiver',
        peerName: 'Receiver',
      );
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(ringtoneService.isRingback, isFalse);

      // Early CALL_RINGING arrives while pending
      fakeWs.emit({'eventType': 'CALL_RINGING', 'callId': 'call-early-rb'});
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(ringtoneService.isRingback, isFalse);

      initiateCompleter.complete(
        ApiResponse(
          success: true,
          message: 'ok',
          data: const CallSessionModel(
            callId: 'call-early-rb',
            callerId: 'u-caller',
            receiverId: 'u-receiver',
            status: CallStatus.connecting,
          ),
        ),
      );

      expect(await startFuture, isTrue);
      expect(controller.state.status, CallStatus.ringing);
      expect(ringtoneService.isRingback, isTrue);
      expect(fakePlayer.playCalls.length, 1);

      controller.dispose();
      fakeWs.close();
    });

    // Test Case ID: SMP-754
    // Description: Phát ringback khi watchdog đồng bộ phát hiện phía nhận đang đổ chuông (I-SMP-020).
    test('starts ringback when watchdog sync detects remote ringing status', () async {
      final fakeWs = _FakeCallWsService();
      final fakeApi = _FakeCallApiService(
        callId: 'call-watchdog-rb',
        pollStatusBuilder: (callId) => CallSessionModel(
          callId: callId,
          callerId: 'u-caller',
          receiverId: 'u-receiver',
          status: CallStatus.ringing,
        ),
      );
      final fakePlayer = _FakeCallTonePlayer();
      final ringtoneService = CallRingtoneService.forTesting(fakePlayer);

      final controller = CallController(
        wsService: fakeWs,
        apiService: fakeApi,
        engineFactory: () => _FakeCallWebRtcEngine(),
        ringtoneService: ringtoneService,
        isWsConnected: () => true,
        setupSyncInterval: const Duration(milliseconds: 25),
      );

      expect(
        await controller.startCall(
          targetUserId: 'u-receiver',
          peerName: 'Receiver',
        ),
        isTrue,
      );
      expect(ringtoneService.isRingback, isFalse);

      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(controller.state.status, CallStatus.ringing);
      expect(ringtoneService.isRingback, isTrue);
      expect(fakePlayer.playCalls.length, 1);

      // Disposing stops ringback cleanly
      controller.dispose();
      expect(ringtoneService.isRingback, isFalse);
      fakeWs.close();
    });

    // Test Case ID: SMP-755
    // Description: Dừng ringback ngay khi hủy, từ chối, nhỡ, lỗi, kết thúc, bắt đầu đàm thoại hoặc đăng xuất (I-SMP-020).
    test('stops ringback immediately on cancel, reject, missed, failed, ended, ongoing, and logout', () async {
      for (final scenario in [
        'cancel',
        'endActive',
        'CALL_REJECTED',
        'CALL_MISSED',
        'CALL_FAILED',
        'CALL_CANCELLED',
        'CALL_ENDED',
        'CALL_ONGOING',
        'logout',
      ]) {
        final fakeWs = _FakeCallWsService();
        final callId = 'call-$scenario';
        final fakeApi = _FakeCallApiService(callId: callId);
        final fakePlayer = _FakeCallTonePlayer();
        final ringtoneService = CallRingtoneService.forTesting(fakePlayer);

        final controller = CallController(
          wsService: fakeWs,
          apiService: fakeApi,
          engineFactory: () => _FakeCallWebRtcEngine(),
          ringtoneService: ringtoneService,
          isWsConnected: () => true,
          setupSyncInterval: const Duration(seconds: 30),
        );

        await controller.startCall(
          targetUserId: 'u-receiver',
          peerName: 'Receiver',
        );
        fakeWs.emit({'eventType': 'CALL_RINGING', 'callId': callId});
        await Future<void>.delayed(const Duration(milliseconds: 10));
        expect(ringtoneService.isRingback, isTrue, reason: 'scenario=$scenario');

        if (scenario == 'cancel') {
          await controller.cancelOutgoingCall();
        } else if (scenario == 'endActive') {
          await controller.endActiveCall();
        } else if (scenario == 'logout') {
          await controller.cleanupOnLogout();
        } else {
          fakeWs.emit({'eventType': scenario, 'callId': callId});
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }

        expect(ringtoneService.isRingback, isFalse, reason: 'scenario=$scenario');
        expect(ringtoneService.isPlaying, isFalse, reason: 'scenario=$scenario');

        controller.dispose();
        fakeWs.close();
      }
    });

    // Test Case ID: SMP-756
    // Description: Bật loa ngoài khi đang đổ chuông cập nhật audio context của ringback và chuyển sang WebRTC (I-SMP-020).
    test('toggling speaker during ringing updates ringback audio context and carries over to WebRTC', () async {
      final fakeWs = _FakeCallWsService();
      final fakeApi = _FakeCallApiService(callId: 'call-speaker-1');
      final fakePlayer = _FakeCallTonePlayer();
      final ringtoneService = CallRingtoneService.forTesting(fakePlayer);
      final fakeEngine = _FakeCallWebRtcEngine();

      final controller = CallController(
        wsService: fakeWs,
        apiService: fakeApi,
        engineFactory: () => fakeEngine,
        ringtoneService: ringtoneService,
        isWsConnected: () => true,
        setupSyncInterval: const Duration(seconds: 30),
      );

      await controller.startCall(
        targetUserId: 'u-receiver',
        peerName: 'Receiver',
      );
      fakeWs.emit({'eventType': 'CALL_RINGING', 'callId': 'call-speaker-1'});
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(controller.state.activeAudioRoute, AudioOutputRoute.earpiece);
      expect(
        fakePlayer.playCalls.first.audioContext?.android.isSpeakerphoneOn,
        isFalse,
      );

      await controller.selectAudioOutput(AudioOutputRoute.speaker);
      expect(controller.state.activeAudioRoute, AudioOutputRoute.speaker);
      expect(fakePlayer.contextUpdates.last.android.isSpeakerphoneOn, isTrue);

      fakeWs.emit({'eventType': 'CALL_ACCEPTED', 'callId': 'call-speaker-1'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ringtoneService.isRingback, isFalse);
      expect(fakeEngine.appliedAudioRoute, AudioOutputRoute.speaker);

      controller.dispose();
      fakeWs.close();
    });

    // Test Case ID: SMP-757
    // Description: Bật loa ngoài khi đang kết nối được giữ khi ringback bắt đầu và khi vào đàm thoại (I-SMP-020).
    test('enabling speaker during connecting preserves speaker state when ringback starts and ongoing begins', () async {
      final fakeWs = _FakeCallWsService();
      final fakeApi = _FakeCallApiService(callId: 'call-speaker-pre');
      final fakePlayer = _FakeCallTonePlayer();
      final ringtoneService = CallRingtoneService.forTesting(fakePlayer);
      final fakeEngine = _FakeCallWebRtcEngine();

      final controller = CallController(
        wsService: fakeWs,
        apiService: fakeApi,
        engineFactory: () => fakeEngine,
        ringtoneService: ringtoneService,
        isWsConnected: () => true,
        setupSyncInterval: const Duration(seconds: 30),
      );

      await controller.startCall(
        targetUserId: 'u-receiver',
        peerName: 'Receiver',
      );
      // Enable speaker BEFORE CALL_RINGING arrives
      await controller.selectAudioOutput(AudioOutputRoute.speaker);
      expect(controller.state.activeAudioRoute, AudioOutputRoute.speaker);

      fakeWs.emit({'eventType': 'CALL_RINGING', 'callId': 'call-speaker-pre'});
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(ringtoneService.isRingback, isTrue);
      expect(ringtoneService.isRingbackSpeakerOn, isTrue);
      expect(
        fakePlayer.playCalls.single.audioContext?.android.isSpeakerphoneOn,
        isTrue,
      );

      // Accept stops ringback once and preserves speaker into WebRTC
      fakeWs.emit({'eventType': 'CALL_ACCEPTED', 'callId': 'call-speaker-pre'});
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(ringtoneService.isRingback, isFalse);
      expect(fakeEngine.appliedAudioRoute, AudioOutputRoute.speaker);
      final stopsAfterAccept = fakePlayer.stopCount;

      // Transitioning to ONGOING must not touch player again (keeps WebRTC audio routing intact)
      fakeWs.emit({'eventType': 'CALL_ONGOING', 'callId': 'call-speaker-pre'});
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(controller.state.status, CallStatus.ongoing);
      expect(controller.state.activeAudioRoute, AudioOutputRoute.speaker);
      expect(fakePlayer.stopCount, stopsAfterAccept);

      controller.dispose();
      fakeWs.close();
    });

    // Test Case ID: SMP-758
    // Description: Cuộc gọi đến vẫn phát nhạc chuông, không phát ringback (I-SMP-020).
    test('incoming call continues to play incoming ringtone and never ringback', () async {
      final fakeWs = _FakeCallWsService();
      final fakeApi = _FakeCallApiService(callId: 'call-in-1');
      final fakePlayer = _FakeCallTonePlayer();
      final ringtoneService = CallRingtoneService.forTesting(fakePlayer);

      final controller = CallController(
        wsService: fakeWs,
        apiService: fakeApi,
        engineFactory: () => _FakeCallWebRtcEngine(),
        ringtoneService: ringtoneService,
        isWsConnected: () => true,
        setupSyncInterval: const Duration(seconds: 30),
      );

      fakeWs.emit({
        'eventType': 'CALL_INCOMING',
        'callId': 'call-in-1',
        'callerId': 'u-caller',
        'peer': {'id': 'u-caller', 'fullName': 'Caller'},
      });
      await Future<void>.delayed(const Duration(milliseconds: 10));

      await controller.confirmIncomingUiReady('call-in-1');
      expect(ringtoneService.isRinging, isTrue);
      expect(ringtoneService.isRingback, isFalse);
      expect(fakePlayer.playCalls.length, 1);
      expect(fakePlayer.playCalls.first.assetPath, CallRingtoneService.ringtoneAsset);

      controller.dispose();
      fakeWs.close();
    });
  });
}

class _RecordedPlayCall {
  final String assetPath;
  final double volume;
  final AudioContext? audioContext;

  _RecordedPlayCall({
    required this.assetPath,
    required this.volume,
    required this.audioContext,
  });
}

class _FakeCallTonePlayer implements CallTonePlayer {
  _FakeCallTonePlayer({
    this.playCompleter,
    this.playError,
    this.timeline,
  });

  final Completer<void>? playCompleter;
  final Object? playError;
  final List<String>? timeline;

  final List<_RecordedPlayCall> playCalls = [];
  final List<AudioContext> contextUpdates = [];
  int stopCount = 0;
  int disposeCount = 0;

  @override
  Future<void> playLoopAsset({
    required String assetPath,
    required double volume,
    AudioContext? audioContext,
  }) async {
    timeline?.add('play:$assetPath');
    playCalls.add(
      _RecordedPlayCall(
        assetPath: assetPath,
        volume: volume,
        audioContext: audioContext,
      ),
    );
    if (playError != null) {
      throw playError!;
    }
    if (playCompleter != null) {
      await playCompleter!.future;
    }
  }

  @override
  Future<void> setAudioContext(AudioContext audioContext) async {
    contextUpdates.add(audioContext);
  }

  @override
  Future<void> stopAndRelease() async {
    timeline?.add('stop');
    stopCount++;
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
  }
}

class _FakeCallWsService extends CallWsService {
  final StreamController<Map<String, dynamic>> _controller =
      StreamController<Map<String, dynamic>>.broadcast();
  bool subscribed = false;

  @override
  Stream<Map<String, dynamic>> get events => _controller.stream;

  @override
  bool get isSubscribed => subscribed;

  @override
  bool ensureSubscribed() {
    subscribed = true;
    return true;
  }

  void emit(Map<String, dynamic> event) {
    _controller.add(event);
  }

  @override
  bool sendRinging(String callId) => true;

  @override
  bool sendCancel(String callId) => true;

  @override
  bool sendEnd(String callId, {String? reason}) => true;

  @override
  bool sendSignal({
    required String callId,
    required String signalType,
    String? sdp,
    String? candidate,
    String? sdpMid,
    int? sdpMLineIndex,
  }) =>
      true;

  void close() {
    _controller.close();
  }
}

class _FakeCallApiService extends CallApiService {
  _FakeCallApiService({
    required this.callId,
    this.pollStatusBuilder,
    this.initiateCompleter,
  });

  final String callId;
  final CallSessionModel Function(String callId)? pollStatusBuilder;
  final Completer<ApiResponse<CallSessionModel>>? initiateCompleter;

  @override
  Future<ApiResponse<CallSessionModel>> initiateCall({
    required String receiverId,
    String? conversationId,
    bool? isAnonymous,
  }) async {
    if (initiateCompleter != null) {
      return initiateCompleter!.future;
    }
    return ApiResponse(
      success: true,
      message: 'ok',
      data: CallSessionModel(
        callId: callId,
        callerId: 'u-caller',
        receiverId: receiverId,
        conversationId: conversationId,
        status: CallStatus.connecting,
      ),
    );
  }

  @override
  Future<ApiResponse<CallSessionModel>> getCallStatus(String id) async {
    final model = pollStatusBuilder != null
        ? pollStatusBuilder!(id)
        : CallSessionModel(
            callId: id,
            callerId: 'u-caller',
            receiverId: 'u-receiver',
            status: CallStatus.connecting,
          );
    return ApiResponse(success: true, message: 'ok', data: model);
  }
}

class _FakeCallWebRtcEngine extends CallWebRtcEngine {
  _FakeCallWebRtcEngine({this.timeline});

  final List<String>? timeline;
  bool initializeCalled = false;
  bool _ready = false;
  AudioOutputRoute? appliedAudioRoute;

  @override
  bool get isInitialized => _ready;

  @override
  Future<void> initialize({required List<IceServerModel> iceServers}) async {
    timeline?.add('engine_init');
    initializeCalled = true;
    _ready = true;
  }

  @override
  Future<AudioOutputRoute> setAudioOutput(AudioOutputRoute route) async {
    appliedAudioRoute = route;
    return route;
  }

  @override
  Future<RTCSessionDescription> createOffer() async {
    return RTCSessionDescription('fake-offer-sdp', 'offer');
  }

  @override
  Future<void> dispose() async {
    _ready = false;
  }
}
