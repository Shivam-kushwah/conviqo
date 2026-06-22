import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../features/notifications/local_notifications.dart';

class ChatPrefsController extends ChangeNotifier {
  static const _kFontScale = 'chat_font_scale';
  static const _kWallpaper = 'chat_wallpaper_path';
  static const _kSound = 'notif_sound';
  static const _kVibration = 'notif_vibration';

  final FlutterSecureStorage _storage;

  double _fontScale = 1.0;
  String? _wallpaperPath;
  bool _sound = true;
  bool _vibration = true;

  ChatPrefsController([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  double get fontScale => _fontScale;

  String? get wallpaperPath => _wallpaperPath;

  bool get soundEnabled => _sound;
  bool get vibrationEnabled => _vibration;

  String get fontLabel => fontLabelFor(_fontScale);

  static String fontLabelFor(double scale) {
    if (scale <= 0.85) return 'Small';
    if (scale >= 1.4) return 'Extra large';
    if (scale >= 1.2) return 'Large';
    return 'Default';
  }

  static const List<double> fontScales = [0.85, 1.0, 1.2, 1.4];

  Future<void> load() async {
    try {
      final scale = await _storage.read(key: _kFontScale);
      _fontScale = double.tryParse(scale ?? '') ?? 1.0;
      _wallpaperPath = await _storage.read(key: _kWallpaper);
      _sound = (await _storage.read(key: _kSound)) != 'false';
      _vibration = (await _storage.read(key: _kVibration)) != 'false';
    } catch (_) {
      _fontScale = 1.0;
      _wallpaperPath = null;
      _sound = true;
      _vibration = true;
    }
    _syncNotificationFlags();
    notifyListeners();
  }

  Future<void> setFontScale(double scale) async {
    if (scale == _fontScale) return;
    _fontScale = scale;
    notifyListeners();
    await _write(_kFontScale, scale.toString());
  }

  Future<void> setWallpaper(String? path) async {
    if (path == _wallpaperPath) return;
    _wallpaperPath = path;
    notifyListeners();
    await _write(_kWallpaper, path);
  }

  Future<void> setSound(bool enabled) async {
    if (enabled == _sound) return;
    _sound = enabled;
    _syncNotificationFlags();
    notifyListeners();
    await _write(_kSound, enabled.toString());
  }

  Future<void> setVibration(bool enabled) async {
    if (enabled == _vibration) return;
    _vibration = enabled;
    _syncNotificationFlags();
    notifyListeners();
    await _write(_kVibration, enabled.toString());
  }

  void _syncNotificationFlags() {
    LocalNotifications.soundEnabled = _sound;
    LocalNotifications.vibrationEnabled = _vibration;
  }

  Future<void> _write(String key, String? value) async {
    try {
      if (value == null) {
        await _storage.delete(key: key);
      } else {
        await _storage.write(key: key, value: value);
      }
    } catch (_) {}
  }
}
