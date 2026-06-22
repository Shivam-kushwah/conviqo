import 'dart:convert';

import '../../../core/models/user.dart';
import '../../../core/network/dio_client.dart';
import '../../../core/storage/token_storage.dart';

class AuthRepository {
  final DioClient _client;
  final TokenStorage _tokens;

  AuthRepository(this._client, this._tokens);

  Future<User> login({required String email, required String password}) async {
    final data = await _client.post(
      '/auth/login',
      body: {'email': email, 'password': password},
    );
    return _persistSession(data as Map<String, dynamic>);
  }

  Future<User> register({
    required String username,
    required String email,
    required String password,
  }) async {
    final data = await _client.post(
      '/auth/register',
      body: {'username': username, 'email': email, 'password': password},
    );
    return _persistSession(data as Map<String, dynamic>);
  }

  Future<User> loginWithGoogle({required String idToken}) async {
    final data = await _client.post('/auth/google', body: {'idToken': idToken});
    return _persistSession(data as Map<String, dynamic>);
  }

  Future<void> forgotPassword(String email) =>
      _client.post('/auth/forgot-password', body: {'email': email});

  Future<void> resetPassword({
    required String token,
    required String newPassword,
  }) => _client.post(
    '/auth/reset-password',
    body: {'token': token, 'newPassword': newPassword},
  );

  Future<void> verifyEmail(String token) =>
      _client.post('/auth/verify-email', body: {'token': token});

  Future<void> resendVerification(String email) =>
      _client.post('/auth/resend-verification', body: {'email': email});

  Future<bool> refresh() async {
    final rt = await _tokens.refreshToken;
    if (rt == null) return false;
    try {
      final data =
          await _client.post('/auth/refresh', body: {'refreshToken': rt})
              as Map<String, dynamic>;
      await _tokens.save(
        accessToken: data['token'] as String,
        refreshToken: data['refreshToken'] as String,
      );
      return true;
    } catch (_) {
      await _tokens.clear();
      return false;
    }
  }

  Future<void> logout() async {
    final rt = await _tokens.refreshToken;
    if (rt != null) {
      try {
        await _client.post('/auth/logout', body: {'refreshToken': rt});
      } catch (_) {}
    }
    await _tokens.clear();
  }

  Future<bool> get hasSession => _tokens.hasSession;

  Future<User?> cachedUser() async {
    final json = await _tokens.cachedUser;
    if (json == null) return null;
    try {
      return User.fromJson(jsonDecode(json) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  Future<User?> currentUserIfSession() async {
    if (!await _tokens.hasSession) return null;
    return currentUser();
  }

  Future<User> currentUser() async {
    final data = await _client.get('/users/me') as Map<String, dynamic>;
    final user = User.fromJson(data);
    await _tokens.saveUser(jsonEncode(user.toJson()));
    return user;
  }

  Future<User> updateProfile({String? username, String? bio}) async {
    await _client.patch(
      '/users/me',
      body: {
        if (username != null) 'username': username,
        if (bio != null) 'bio': bio,
      },
    );
    return currentUser();
  }

  Future<User> setAvatar(int attachmentId) async {
    await _client.put('/users/me/avatar', body: {'attachmentId': attachmentId});
    return currentUser();
  }

  Future<User> setNotifications(bool enabled) async {
    await _client.patch('/users/me/notifications', body: {'enabled': enabled});
    return currentUser();
  }

  Future<User> _persistSession(Map<String, dynamic> data) async {
    await _tokens.save(
      accessToken: data['token'] as String,
      refreshToken: data['refreshToken'] as String,
    );
    final user = User.fromJson(data['user'] as Map<String, dynamic>);
    await _tokens.saveUser(jsonEncode(user.toJson()));
    return user;
  }
}
