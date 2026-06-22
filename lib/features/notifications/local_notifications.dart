import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

const AndroidNotificationChannel _channel = AndroidNotificationChannel(
  'messages',
  'Messages',
  description: 'New chat messages',
  importance: Importance.high,
);

final FlutterLocalNotificationsPlugin _plugin =
    FlutterLocalNotificationsPlugin();

@pragma('vm:entry-point')
void localNotificationBackgroundTap(NotificationResponse response) {}

class LocalNotifications {
  LocalNotifications._();

  static final LocalNotifications instance = LocalNotifications._();

  static bool soundEnabled = true;
  static bool vibrationEnabled = true;

  static int? activeConversationId;

  bool _ready = false;

  void Function(int conversationId)? onTap;

  Future<void> init() async {
    if (_ready) return;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const ios = DarwinInitializationSettings();
    await _plugin.initialize(
      const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: _onForegroundTap,
      onDidReceiveBackgroundNotificationResponse:
          localNotificationBackgroundTap,
    );
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(_channel);
    _ready = true;
  }

  void _onForegroundTap(NotificationResponse response) {
    final id = int.tryParse(response.payload ?? '');
    if (id != null) onTap?.call(id);
  }

  Future<int?> consumeLaunchConversationId() async {
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    return int.tryParse(details!.notificationResponse?.payload ?? '');
  }

  Future<void> showFromMessage(RemoteMessage message) async {
    final notif = message.notification;
    final data = message.data;
    final title =
        notif?.title ??
        (data['title'] ?? data['senderName'] ?? 'New message').toString();
    final body =
        notif?.body ?? (data['body'] ?? data['content'] ?? '').toString();
    final convId = int.tryParse('${data['conversationId']}');

    if (convId != null && convId == activeConversationId) return;

    await show(conversationId: convId, title: title, body: body);
  }

  Future<void> show({
    required int? conversationId,
    required String title,
    required String body,
  }) async {
    await init();
    await _plugin.show(
      _notificationId(conversationId),
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.id,
          _channel.name,
          channelDescription: _channel.description,
          importance: Importance.high,
          priority: Priority.high,
          playSound: soundEnabled,
          enableVibration: vibrationEnabled,
        ),
        iOS: DarwinNotificationDetails(presentSound: soundEnabled),
      ),
      payload: conversationId?.toString(),
    );
    debugPrint('[notif] shown (conversation=$conversationId)');
  }

  int _notificationId(Object? conversationId) {
    final id = int.tryParse('$conversationId');
    return id ?? DateTime.now().millisecondsSinceEpoch ~/ 1000;
  }
}
