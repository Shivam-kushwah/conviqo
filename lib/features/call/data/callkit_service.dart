import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_callkit_incoming/entities/entities.dart';
import 'package:flutter_callkit_incoming/flutter_callkit_incoming.dart';

import '../../../core/db/local_store.dart';
import '../domain/call_log.dart';
import '../state/call_provider.dart';
import 'call_repository.dart';

class CallKitService {
  final CallProvider _call;
  final LocalStore _store;
  final CallRepository _calls;
  final int? Function() _ownerId;

  CallKitService(this._call, this._store, this._calls, this._ownerId);

  StreamSubscription<CallEvent?>? _sub;

  final Map<String, ({CallKitParams params, DateTime at})> _ringing = {};

  bool _wasActive = false;

  void init() {
    _call.addListener(_onCallStateChanged);

    _recoverColdStartAccept();

    _sub = FlutterCallkitIncoming.onEvent.listen((event) {
      if (event == null) return;
      debugPrint('[callkit] event=${event.eventName}');
      if (event is CallEventActionCallIncoming) {
        _ringing[event.callKitParams.id] = (
          params: event.callKitParams,
          at: DateTime.now(),
        );
      } else if (event is CallEventActionCallAccept) {
        _ringing.remove(event.callKitParams.id);
        _onAccept(event.callKitParams);
      } else if (event is CallEventActionCallDecline) {
        final p = _ringing.remove(event.callKitParams.id);
        _log(
          event.callKitParams,
          p?.at ?? DateTime.now(),
          CallLogStatus.declined,
        );
        _sendReject(event.callKitParams);
        if (_call.state == CallState.incoming) _call.rejectCall();
      } else if (event is CallEventActionCallTimeout) {
        final p = _ringing.remove(event.id);
        final answered =
            _call.state == CallState.connected ||
            _call.state == CallState.connecting;
        if (p != null && !answered) {
          _log(p.params, p.at, CallLogStatus.missed);
        }
        if (_call.state == CallState.incoming) _call.rejectCall();
      } else if (event is CallEventActionCallEnded) {
        _ringing.remove(event.callKitParams.id);
        if (_call.state == CallState.incoming) _call.rejectCall();
      }
    });
  }

  void _log(CallKitParams params, DateTime startedAt, CallLogStatus status) {
    final owner = _ownerId();
    if (owner == null) return;
    final extra = params.extra ?? const {};
    final cid = int.tryParse('${extra['conversationId']}') ?? 0;
    if (cid == 0) return;
    _store.addCallLog(
      owner,
      CallLog(
        peerId: int.tryParse('${extra['callerId']}') ?? 0,
        conversationId: cid,
        peerName: '${extra['callerName'] ?? ''}',
        direction: CallDirection.incoming,
        video: '${extra['video']}' == 'true',
        status: status,
        startedAt: startedAt,
      ),
    );
  }

  void _sendReject(CallKitParams params) {
    final extra = params.extra ?? const {};
    final cid = int.tryParse('${extra['conversationId']}') ?? 0;
    if (cid == 0) return;
    final callId = '${extra['callId'] ?? params.id ?? ''}';
    debugPrint('[callkit] sending REST REJECT cid=$cid callId=$callId');
    _calls
        .signal(cid, type: 'REJECT', callId: callId)
        .then((_) {
          debugPrint('[callkit] REST REJECT sent ✓');
        })
        .catchError((e) {
          debugPrint('[callkit] REST REJECT failed: $e');
        });
  }

  Future<void> _recoverColdStartAccept() async {
    try {
      final calls = await FlutterCallkitIncoming.activeCalls();
      if (calls.isEmpty || _call.isActive) return;
      debugPrint('[callkit] cold-start recovery → resuming accepted call');
      _onAccept(calls.first);
    } catch (e) {
      debugPrint('[callkit] cold-start recovery failed: $e');
    }
  }

  void _onCallStateChanged() {
    final active = _call.isActive;
    if (_wasActive && !active) {
      endAll();
    }
    _wasActive = active;
  }

  void _onAccept(CallKitParams params) {
    if (_call.isActive) {
      debugPrint('[callkit] accept ignored — already handling a call');
      return;
    }
    final extra = params.extra ?? const {};
    final conversationId = int.tryParse('${extra['conversationId']}') ?? 0;
    debugPrint(
      '[callkit] accept → cid=$conversationId callId=${extra['callId']}',
    );
    if (conversationId == 0) return;
    _call.handleIncomingInvite(
      callId: '${extra['callId'] ?? params.id ?? ''}',
      conversationId: conversationId,
      peerId: int.tryParse('${extra['callerId']}') ?? 0,
      peerName: '${extra['callerName'] ?? ''}',
      video: '${extra['video']}' == 'true',
    );
    _call.acceptCall();
  }

  static Future<void> showIncoming(Map<String, dynamic> data) async {
    final callId = '${data['callId'] ?? ''}';
    final video = '${data['video']}' == 'true';
    final params = CallKitParams(
      id: callId.isEmpty
          ? DateTime.now().millisecondsSinceEpoch.toString()
          : callId,
      nameCaller: '${data['callerName'] ?? 'Conviqo'}',
      appName: 'Conviqo',
      type: video ? 1 : 0,
      duration: 45000,
      extra: <String, dynamic>{
        'callId': data['callId'],
        'conversationId': data['conversationId'],
        'callerId': data['callerId'],
        'callerName': data['callerName'],
        'video': data['video'],
      },
      android: const AndroidParams(
        isCustomNotification: true,
        isShowFullLockedScreen: true,
        isShowCallID: false,
        ringtonePath: 'system_ringtone_default',
        backgroundColor: '#0E1116',
        actionColor: '#2BB673',
        textAccept: 'Accept',
        textDecline: 'Decline',
        incomingCallNotificationChannelName: 'Incoming calls',
      ),
      ios: const IOSParams(handleType: 'generic', supportsVideo: true),
    );
    try {
      await FlutterCallkitIncoming.showCallkitIncoming(params);
    } catch (e) {
      debugPrint('[callkit] showIncoming failed: $e');
    }
  }

  static Future<void> endAll() => FlutterCallkitIncoming.endAllCalls();

  static Future<void> endIncoming(String callId) async {
    try {
      if (callId.isEmpty) {
        await FlutterCallkitIncoming.endAllCalls();
      } else {
        await FlutterCallkitIncoming.endCall(callId);
      }
    } catch (e) {
      debugPrint('[callkit] endIncoming failed: $e');
    }
  }

  void dispose() {
    _call.removeListener(_onCallStateChanged);
    _sub?.cancel();
  }
}
