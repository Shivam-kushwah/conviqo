import 'package:flutter/foundation.dart';

import '../../../core/models/user.dart';
import '../../../core/network/api_exception.dart';
import '../data/auth_repository.dart';
import '../data/google_auth_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  final AuthRepository _repo;
  final GoogleAuthService _googleAuth;

  AuthStatus _status = AuthStatus.unknown;
  User? _user;
  bool _isSubmitting = false;
  String? _errorMessage;
  Map<String, String>? _fieldErrors;

  AuthProvider(this._repo, {GoogleAuthService? googleAuth})
    : _googleAuth = googleAuth ?? GoogleAuthService();

  AuthStatus get status => _status;
  User? get user => _user;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get isSubmitting => _isSubmitting;
  String? get errorMessage => _errorMessage;
  Map<String, String>? get fieldErrors => _fieldErrors;

  Future<void> bootstrap() async {
    if (!await _repo.hasSession) {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
      return;
    }

    final cached = await _repo.cachedUser();
    if (cached != null) {
      _user = cached;
      _status = AuthStatus.authenticated;
      notifyListeners();
    }

    try {
      _user = await _repo.currentUser();
      _status = AuthStatus.authenticated;
    } on ApiException catch (e) {
      final offline = e.statusCode == null;
      if (cached != null && offline) {
        _status = AuthStatus.authenticated;
      } else if (cached == null) {
        _status = AuthStatus.unauthenticated;
      }
    }
    notifyListeners();
  }

  Future<bool> login({required String email, required String password}) =>
      _submit(() => _repo.login(email: email, password: password));

  Future<bool> register({
    required String username,
    required String email,
    required String password,
  }) => _submit(
    () => _repo.register(username: username, email: email, password: password),
  );

  Future<bool> loginWithGoogle() async {
    _isSubmitting = true;
    _errorMessage = null;
    _fieldErrors = null;
    notifyListeners();
    try {
      final idToken = await _googleAuth.signIn();
      if (idToken == null) {
        _isSubmitting = false;
        notifyListeners();
        return false;
      }
      _user = await _repo.loginWithGoogle(idToken: idToken);
      _status = AuthStatus.authenticated;
      _isSubmitting = false;
      notifyListeners();
      return true;
    } on GoogleSignInFailure catch (e) {
      _isSubmitting = false;
      _errorMessage = e.message;
      notifyListeners();
      return false;
    } on ApiException catch (e) {
      _isSubmitting = false;
      _errorMessage = e.message;
      notifyListeners();
      return false;
    }
  }

  Future<void> logout() async {
    await _repo.logout();
    await _googleAuth.signOut();
    _user = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  Future<void> updateProfile({String? username, String? bio}) async {
    _user = await _repo.updateProfile(username: username, bio: bio);
    notifyListeners();
  }

  Future<void> setAvatar(int attachmentId) async {
    _user = await _repo.setAvatar(attachmentId);
    notifyListeners();
  }

  Future<void> setNotifications(bool enabled) async {
    _user = await _repo.setNotifications(enabled);
    notifyListeners();
  }

  Future<void> reloadUser() async {
    try {
      _user = await _repo.currentUser();
      notifyListeners();
    } on ApiException catch (_) {}
  }

  Future<void> onSessionExpired() async {
    _user = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  void clearErrors() {
    _errorMessage = null;
    _fieldErrors = null;
  }

  Future<bool> _submit(Future<User> Function() action) async {
    _isSubmitting = true;
    _errorMessage = null;
    _fieldErrors = null;
    notifyListeners();
    try {
      _user = await action();
      _status = AuthStatus.authenticated;
      _isSubmitting = false;
      notifyListeners();
      return true;
    } on ApiException catch (e) {
      _isSubmitting = false;
      _errorMessage = e.message;
      _fieldErrors = e.fieldErrors;
      notifyListeners();
      return false;
    }
  }
}
