import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/db/local_store.dart';
import '../../../realtime/realtime_client.dart';
import '../../../realtime/realtime_events.dart';
import '../data/call_repository.dart';
import '../domain/call_log.dart';

enum CallState { idle, outgoing, incoming, connecting, connected, ended }

class CallProvider extends ChangeNotifier {
  final RealtimeClient _realtime;
  final LocalStore _store;
  final CallRepository _calls;
  final int? Function() _ownerId;

  CallProvider(this._realtime, this._store, this._calls, this._ownerId) {
    _signalSub = _realtime.callSignals.listen(_onSignal);
  }

  StreamSubscription<CallSignal>? _signalSub;
  Timer? _ringTimeout;
  Timer? _durationTimer;

  static const Map<String, dynamic> _iceConfig = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
      {'urls': 'stun:stun1.l.google.com:19302'},
    ],
    'sdpSemantics': 'unified-plan',
  };

  CallState _state = CallState.idle;
  CallState get state => _state;
  bool get isActive => _state != CallState.idle && _state != CallState.ended;

  bool _minimized = false;
  bool get minimized => _minimized;

  void minimize() {
    if (_minimized) return;
    _minimized = true;
    notifyListeners();
  }

  void maximize() {
    if (!_minimized) return;
    _minimized = false;
    notifyListeners();
  }

  String? _callId;
  int? _conversationId;
  int? _peerId;
  String _peerName = '';
  bool _video = false;
  bool _isCaller = false;

  DateTime? _startedAt;
  DateTime? _connectedAt;
  bool _connected = false;
  bool _declinedByMe = false;
  bool _rejectedByPeer = false;
  bool _logged = false;

  String get peerName => _peerName;
  bool get isVideo => _video;
  bool get isCaller => _isCaller;

  Duration get callDuration => _connectedAt == null
      ? Duration.zero
      : DateTime.now().difference(_connectedAt!);

  RTCPeerConnection? _pc;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  final RTCVideoRenderer localRenderer = RTCVideoRenderer();
  final RTCVideoRenderer remoteRenderer = RTCVideoRenderer();
  bool _renderersReady = false;

  RTCSessionDescription? _localOffer;
  final List<RTCIceCandidate> _pendingCandidates = [];
  bool _remoteDescriptionSet = false;

  bool _micEnabled = true;
  bool _camEnabled = false;
  bool _speakerOn = true;
  bool get micEnabled => _micEnabled;
  bool get camEnabled => _camEnabled;
  bool get speakerOn => _speakerOn;
  bool get hasRemoteVideo =>
      _remoteStream != null && _remoteStream!.getVideoTracks().isNotEmpty;
  bool get hasLocalVideo =>
      _localStream != null && _localStream!.getVideoTracks().isNotEmpty;

  Future<void> startCall({
    required int conversationId,
    required int peerId,
    required String peerName,
    required bool video,
  }) async {
    if (isActive) return;
    _isCaller = true;
    _video = video;
    _conversationId = conversationId;
    _peerId = peerId;
    _peerName = peerName;
    _callId = _newCallId();
    _startedAt = DateTime.now();
    _setState(CallState.outgoing);

    if (!await _requestPermissions(video)) {
      _endLocally();
      return;
    }
    await _ensureRenderers();
    await _createPeerConnection();
    await _openLocalMedia(video);

    final offer = await _pc!.createOffer();
    await _pc!.setLocalDescription(offer);
    _localOffer = offer;

    _send('INVITE', extra: {'video': video});
    _ringTimeout = Timer(const Duration(seconds: 45), () {
      if (_state == CallState.outgoing) hangup();
    });
  }

  void handleIncomingInvite({
    required String callId,
    required int conversationId,
    required int peerId,
    required String peerName,
    required bool video,
  }) {
    if (isActive && _callId != callId) return;
    if (_callId == callId && _state == CallState.incoming) return;
    _isCaller = false;
    _callId = callId;
    _conversationId = conversationId;
    _peerId = peerId;
    _peerName = peerName;
    _video = video;
    _startedAt = DateTime.now();
    _setState(CallState.incoming);
  }

  Future<void> acceptCall() async {
    if (_state != CallState.incoming) return;
    _setState(CallState.connecting);
    if (!await _requestPermissions(_video)) {
      rejectCall();
      return;
    }
    await _ensureRenderers();
    await _createPeerConnection();
    await _openLocalMedia(_video);
    await _waitForConnection();
    _send('ACCEPT');
    _ringTimeout?.cancel();
    _ringTimeout = Timer(const Duration(seconds: 45), () {
      if (_state == CallState.connecting) hangup();
    });
  }

  Future<void> _waitForConnection() async {
    _realtime.connect();
    for (var i = 0; i < 120 && !_realtime.isConnected; i++) {
      await Future.delayed(const Duration(milliseconds: 100));
    }
    debugPrint(
      '[call] _waitForConnection done — connected=${_realtime.isConnected}',
    );
  }

  void rejectCall() {
    _declinedByMe = true;
    _send('REJECT');
    _endLocally();
  }

  void hangup() {
    _send('HANGUP');
    _endLocally();
  }

  void toggleMute() {
    _micEnabled = !_micEnabled;
    for (final t in _localStream?.getAudioTracks() ?? const []) {
      t.enabled = _micEnabled;
    }
    notifyListeners();
  }

  void toggleCamera() {
    _camEnabled = !_camEnabled;
    for (final t in _localStream?.getVideoTracks() ?? const []) {
      t.enabled = _camEnabled;
    }
    notifyListeners();
  }

  Future<void> switchCamera() async {
    final tracks = _localStream?.getVideoTracks() ?? const [];
    if (tracks.isNotEmpty) await Helper.switchCamera(tracks.first);
  }

  Future<void> toggleSpeaker() async {
    _speakerOn = !_speakerOn;
    await Helper.setSpeakerphoneOn(_speakerOn);
    notifyListeners();
  }

  void _onSignal(CallSignal s) async {
    switch (s.type.toUpperCase()) {
      case 'INVITE':
        if (isActive && _callId != s.callId) {
          _realtime.sendCallSignal(s.conversationId, {
            'type': 'REJECT',
            'callId': s.callId,
          });
          return;
        }
        handleIncomingInvite(
          callId: s.callId,
          conversationId: s.conversationId,
          peerId: s.fromUserId,
          peerName: s.fromUsername,
          video: s.video,
        );
        break;

      case 'ACCEPT':
        if (_isCaller && s.callId == _callId && _localOffer != null) {
          _setState(CallState.connecting);
          _send('OFFER', extra: {'sdp': _localOffer!.sdp});
        }
        break;

      case 'OFFER':
        if (!_isCaller && s.callId == _callId && s.sdp != null && _pc != null) {
          await _pc!.setRemoteDescription(
            RTCSessionDescription(s.sdp, 'offer'),
          );
          _remoteDescriptionSet = true;
          await _drainCandidates();
          final answer = await _pc!.createAnswer();
          await _pc!.setLocalDescription(answer);
          _send('ANSWER', extra: {'sdp': answer.sdp});
        }
        break;

      case 'ANSWER':
        if (_isCaller && s.callId == _callId && s.sdp != null && _pc != null) {
          await _pc!.setRemoteDescription(
            RTCSessionDescription(s.sdp, 'answer'),
          );
          _remoteDescriptionSet = true;
          await _drainCandidates();
        }
        break;

      case 'ICE':
        if (s.callId == _callId && s.candidate != null) {
          final candidate = RTCIceCandidate(
            s.candidate,
            s.sdpMid,
            s.sdpMLineIndex,
          );
          if (_remoteDescriptionSet && _pc != null) {
            await _pc!.addCandidate(candidate);
          } else {
            _pendingCandidates.add(candidate);
          }
        }
        break;

      case 'HANGUP':
      case 'REJECT':
        if (s.callId == _callId) {
          if (s.type.toUpperCase() == 'REJECT') _rejectedByPeer = true;
          _endLocally();
        }
        break;
    }
  }

  void _send(String type, {Map<String, dynamic> extra = const {}}) {
    final cid = _conversationId;
    if (cid == null) return;
    if (_realtime.isConnected) {
      _realtime.sendCallSignal(cid, {
        'type': type,
        'callId': _callId,
        ...extra,
      });
      return;
    }
    const restRelayable = {'INVITE', 'ACCEPT', 'REJECT', 'HANGUP'};
    if (restRelayable.contains(type)) {
      debugPrint('[call] WS down — relaying $type over REST');
      _calls.signal(cid, type: type, callId: _callId).catchError((_) {});
    } else {
      debugPrint('[call] WS down — dropping $type (needs WS)');
    }
  }

  Future<void> _drainCandidates() async {
    for (final c in _pendingCandidates) {
      await _pc?.addCandidate(c);
    }
    _pendingCandidates.clear();
  }

  Future<void> _ensureRenderers() async {
    if (_renderersReady) return;
    await localRenderer.initialize();
    await remoteRenderer.initialize();
    _renderersReady = true;
  }

  Future<void> _createPeerConnection() async {
    final pc = await createPeerConnection(_iceConfig);
    pc.onIceCandidate = (c) {
      if (c.candidate == null) return;
      _send(
        'ICE',
        extra: {
          'candidate': c.candidate,
          'sdpMid': c.sdpMid,
          'sdpMLineIndex': c.sdpMLineIndex,
        },
      );
    };
    pc.onTrack = (event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams.first;
        remoteRenderer.srcObject = _remoteStream;
        notifyListeners();
      }
    };
    pc.onConnectionState = (st) {
      if (st == RTCPeerConnectionState.RTCPeerConnectionStateConnected) {
        _setState(CallState.connected);
      } else if (st == RTCPeerConnectionState.RTCPeerConnectionStateFailed ||
          st == RTCPeerConnectionState.RTCPeerConnectionStateClosed) {
        if (isActive) _endLocally();
      }
    };
    _pc = pc;
  }

  Future<void> _openLocalMedia(bool video) async {
    final constraints = <String, dynamic>{
      'audio': true,
      'video': video ? {'facingMode': 'user'} : false,
    };
    final stream = await navigator.mediaDevices.getUserMedia(constraints);
    _localStream = stream;
    localRenderer.srcObject = stream;
    for (final track in stream.getTracks()) {
      await _pc!.addTrack(track, stream);
    }
    _micEnabled = true;
    _camEnabled = video;
    notifyListeners();
  }

  Future<bool> _requestPermissions(bool video) async {
    if (!(await Permission.microphone.request()).isGranted) return false;
    if (video && !(await Permission.camera.request()).isGranted) return false;
    return true;
  }

  void _endLocally() {
    _ringTimeout?.cancel();
    _ringTimeout = null;
    _durationTimer?.cancel();
    _durationTimer = null;
    _logCall();
    _setState(CallState.ended);
    _disposeMedia();
    Timer(const Duration(milliseconds: 400), () {
      _resetCall();
      _setState(CallState.idle);
    });
  }

  Future<void> _disposeMedia() async {
    try {
      for (final t in _localStream?.getTracks() ?? const []) {
        await t.stop();
      }
      await _localStream?.dispose();
      await _pc?.close();
    } catch (_) {}
    _localStream = null;
    _remoteStream = null;
    _pc = null;
    localRenderer.srcObject = null;
    remoteRenderer.srcObject = null;
  }

  void _resetCall() {
    _callId = null;
    _conversationId = null;
    _peerId = null;
    _peerName = '';
    _video = false;
    _isCaller = false;
    _localOffer = null;
    _remoteDescriptionSet = false;
    _pendingCandidates.clear();
    _micEnabled = true;
    _camEnabled = false;
    _speakerOn = true;
    _startedAt = null;
    _connectedAt = null;
    _connected = false;
    _declinedByMe = false;
    _rejectedByPeer = false;
    _logged = false;
    _minimized = false;
  }

  void _setState(CallState s) {
    if (_state == s) return;
    if (s == CallState.connected && !_connected) {
      _connected = true;
      _connectedAt = DateTime.now();
      _durationTimer ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => notifyListeners(),
      );
    }
    _state = s;
    notifyListeners();
  }

  void _logCall() {
    final owner = _ownerId();
    final cid = _conversationId;
    final started = _startedAt;
    if (_logged || owner == null || cid == null || started == null) return;
    _logged = true;

    final CallLogStatus status;
    if (_connected) {
      status = CallLogStatus.answered;
    } else if (!_isCaller && _declinedByMe) {
      status = CallLogStatus.declined;
    } else if (!_isCaller) {
      status = CallLogStatus.missed;
    } else if (_rejectedByPeer) {
      status = CallLogStatus.declined;
    } else {
      status = CallLogStatus.canceled;
    }
    final duration = (_connected && _connectedAt != null)
        ? DateTime.now().difference(_connectedAt!).inSeconds
        : 0;

    _store.addCallLog(
      owner,
      CallLog(
        peerId: _peerId ?? 0,
        conversationId: cid,
        peerName: _peerName,
        direction: _isCaller ? CallDirection.outgoing : CallDirection.incoming,
        video: _video,
        status: status,
        startedAt: started,
        durationSec: duration,
      ),
    );
  }

  String _newCallId() =>
      '${DateTime.now().millisecondsSinceEpoch}-${Random().nextInt(1 << 32)}';

  @override
  void dispose() {
    _signalSub?.cancel();
    _ringTimeout?.cancel();
    _durationTimer?.cancel();
    _disposeMedia();
    localRenderer.dispose();
    remoteRenderer.dispose();
    super.dispose();
  }
}
