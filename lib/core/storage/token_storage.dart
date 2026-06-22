import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'call_auth_cache.dart';

class TokenStorage {
  static const _kAccess = 'access_token';
  static const _kRefresh = 'refresh_token';
  static const _kUser = 'cached_user';

  final FlutterSecureStorage _storage;

  TokenStorage([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  Future<void> save({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _kAccess, value: accessToken);
    await _storage.write(key: _kRefresh, value: refreshToken);
    await CallAuthCache.save(accessToken);
  }

  Future<void> saveAccessToken(String accessToken) async {
    await _storage.write(key: _kAccess, value: accessToken);
    await CallAuthCache.save(accessToken);
  }

  Future<String?> get accessToken => _storage.read(key: _kAccess);
  Future<String?> get refreshToken => _storage.read(key: _kRefresh);

  Future<bool> get hasSession async => (await accessToken) != null;

  Future<void> saveUser(String json) =>
      _storage.write(key: _kUser, value: json);
  Future<String?> get cachedUser => _storage.read(key: _kUser);

  Future<void> clear() async {
    await _storage.delete(key: _kAccess);
    await _storage.delete(key: _kRefresh);
    await _storage.delete(key: _kUser);
    await CallAuthCache.clear();
  }
}
