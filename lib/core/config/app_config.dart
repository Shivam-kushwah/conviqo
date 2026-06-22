import 'app_secrets.dart';

class AppConfig {
  AppConfig._();

  static const String appName = 'Conviqo';

  static const bool useRemoteServer = true;

  static const String _remoteHost = AppSecrets.remoteHost;

  static const String _localHost = AppSecrets.localHost;
  static const String _localPort = AppSecrets.localPort;

  static String get baseUrl => useRemoteServer
      ? 'https://$_remoteHost'
      : 'http://$_localHost:$_localPort';

  static String get apiBaseUrl => '$baseUrl/api';

  static String get wsUrl => useRemoteServer
      ? 'wss://$_remoteHost/ws/websocket'
      : 'ws://$_localHost:$_localPort/ws/websocket';

  static Duration get connectTimeout => useRemoteServer
      ? const Duration(seconds: 60)
      : const Duration(seconds: 15);

  static Duration get receiveTimeout => useRemoteServer
      ? const Duration(seconds: 60)
      : const Duration(seconds: 20);
}
