import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

class GoogleSignInFailure implements Exception {
  final String message;
  const GoogleSignInFailure(this.message);
  @override
  String toString() => 'GoogleSignInFailure: $message';
}

class GoogleAuthService {
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  Future<String?> signIn() async {
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;

      final googleAuth = await googleUser.authentication;
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final result = await FirebaseAuth.instance.signInWithCredential(
        credential,
      );
      final idToken = await result.user?.getIdToken();
      if (idToken == null) {
        throw const GoogleSignInFailure(
          'Could not obtain a Google sign-in token.',
        );
      }
      return idToken;
    } on GoogleSignInFailure {
      rethrow;
    } on FirebaseAuthException catch (e) {
      throw GoogleSignInFailure(e.message ?? 'Google sign-in failed.');
    } catch (e) {
      debugPrint('[google] sign-in error: $e');
      throw const GoogleSignInFailure(
        'Google sign-in is not available right now. Please try again later.',
      );
    }
  }

  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
      await FirebaseAuth.instance.signOut();
    } catch (_) {}
  }
}
