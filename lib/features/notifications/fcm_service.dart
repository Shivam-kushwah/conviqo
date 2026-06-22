import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../call/data/callkit_service.dart';
import 'data/device_repository.dart';
import 'local_notifications.dart';

@pragma('vm:entry-point')
Future<void> firebaseBackgroundHandler(RemoteMessage message) async {
  final type = message.data['type'];
  if (type == 'CALL') {
    await CallKitService.showIncoming(message.data);
    return;
  }
  if (type == 'CALL_END') {
    await CallKitService.endIncoming('${message.data['callId'] ?? ''}');
    return;
  }
  if (message.notification != null) return;
  await Firebase.initializeApp();
  await LocalNotifications.instance.showFromMessage(message);
}

class FcmService {
  final DeviceRepository _devices;

  FcmService(this._devices);

  bool _available = false;
  String? _token;

  bool get available => _available;

  void Function(int conversationId)? onOpenConversation;

  Future<void> init() async {
    try {
      await Firebase.initializeApp();
      FirebaseMessaging.onBackgroundMessage(firebaseBackgroundHandler);
      await LocalNotifications.instance.init();
      _available = true;
      debugPrint('[fcm] Firebase initialized');
    } catch (e) {
      _available = false;
      debugPrint('[fcm] Firebase not configured — push disabled ($e)');
    }
  }

  Future<void> start() async {
    if (!_available) {
      debugPrint('[fcm] start skipped — Firebase not available');
      return;
    }
    final messaging = FirebaseMessaging.instance;
    try {
      LocalNotifications.instance.onTap = (id) => onOpenConversation?.call(id);

      final settings = await messaging.requestPermission();
      debugPrint('[fcm] permission: ${settings.authorizationStatus}');

      _token = await messaging.getToken();
      debugPrint(
        '[fcm] token: ${_token == null ? "NULL" : "${_token!.substring(0, 20)}…"}',
      );
      if (_token != null) {
        try {
          await _devices.register(_token!, _platform());
          debugPrint('[fcm] token registered with backend ✓');
        } catch (e) {
          debugPrint('[fcm] token register FAILED: $e');
        }
      }

      messaging.onTokenRefresh.listen((t) async {
        _token = t;
        try {
          await _devices.register(t, _platform());
        } catch (_) {}
      });

      FirebaseMessaging.onMessage.listen((m) {
        final type = m.data['type'];
        if (type == 'CALL') return;
        if (type == 'CALL_END') {
          CallKitService.endIncoming('${m.data['callId'] ?? ''}');
          return;
        }
        debugPrint(
          '[fcm] FOREGROUND message: notif=${m.notification?.title} data=${m.data}',
        );
        LocalNotifications.instance.showFromMessage(m);
      });
      FirebaseMessaging.onMessageOpenedApp.listen(_handleTap);
      final initial = await messaging.getInitialMessage();
      if (initial != null) _handleTap(initial);
      final localId = await LocalNotifications.instance
          .consumeLaunchConversationId();
      if (localId != null) onOpenConversation?.call(localId);
    } catch (e) {
      debugPrint('[fcm] start failed: $e');
    }
  }

  Future<Map<String, dynamic>> runDiagnostics() async {
    final result = <String, dynamic>{};
    result['firebaseAvailable'] = _available;
    if (!_available) {
      result['error'] = 'Firebase is not configured in this build.';
      return result;
    }

    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission();
    result['permission'] = settings.authorizationStatus.name;

    final token = await messaging.getToken();
    result['hasToken'] = token != null;

    if (token != null) {
      try {
        await _devices.register(token, _platform());
        result['registered'] = true;
      } catch (e) {
        result['registered'] = false;
        result['registerError'] = e.toString();
      }
    }

    try {
      result['serverTest'] = await _devices.testPush();
    } catch (e) {
      result['serverTestError'] = e.toString();
    }
    return result;
  }

  Future<void> stop() async {
    if (!_available || _token == null) return;
    try {
      await _devices.unregister(_token!);
    } catch (_) {}
    _token = null;
  }

  void _handleTap(RemoteMessage message) {
    final raw = message.data['conversationId'];
    final id = raw is int ? raw : int.tryParse('$raw');
    if (id != null) onOpenConversation?.call(id);
  }

  String _platform() {
    if (Platform.isAndroid) return 'ANDROID';
    if (Platform.isIOS) return 'IOS';
    return 'WEB';
  }
}
