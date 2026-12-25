
import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
// import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../gui/languages/l10n/app_localizations.dart';
import '../gui/languages/language_constants.dart';
import 'app_theme.dart';

class AuthFailureException implements Exception {
  final String code;
  final String message;

  const AuthFailureException(this.code, this.message);

  @override
  String toString() => message;
}

class Auth {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;

  static Future<String> mapFirebaseAuthError(FirebaseAuthException e) async {
    AppLocalizations? l10n;
    try {
      final locale = await getLocale();
      l10n = lookupAppLocalizations(locale);
    } catch (_) {
      l10n = null;
    }

    switch (e.code) {
      case 'wrong-password':
      case 'user-not-found':
      case 'invalid-credential':
        return l10n?.invalidEmailOrPassword ?? 'Invalid email or password';
      case 'too-many-requests':
        return l10n?.tooManyRequests ??
            'Too many attempts. Please try again later.';
      case 'email-already-in-use':
        return l10n?.emailAlreadyRegistered ??
            'This email is already registered. Sign in, or reset your password if you forgot it.';
      case 'invalid-email':
        return l10n?.pleaseEnterValidEmail ?? 'Please enter a valid email';
      case 'weak-password':
        return l10n?.weakPasswordError ??
            'This password is too weak. Choose a stronger one.';
      case 'user-disabled':
        return l10n?.userDisabled ?? 'This account has been disabled.';
      case 'network-request-failed':
        return l10n?.networkRequestFailed ??
            'Network error. Please check your connection.';
      default:
        return l10n?.invalidEmailOrPassword ?? 'Invalid email or password';
    }
  }

  Future<String?> signIn(String email, String password) async {
    try {
      UserCredential userCredential = await _firebaseAuth
          .signInWithEmailAndPassword(
              email: AppTheme.cleanEmail(email), password: password);
      String? token = await userCredential.user?.getIdToken(true);
      return token;
    } on FirebaseAuthException catch (e) {
      throw AuthFailureException(e.code, await mapFirebaseAuthError(e));
    }
  }

  Future<String?> createUser(String? email, String? password) async {
    try {
      UserCredential userCredential = await _firebaseAuth
          .createUserWithEmailAndPassword(
              email: AppTheme.cleanEmail(email), password: password!);
      return await userCredential.user?.getIdToken(true);
    } on FirebaseAuthException catch (e) {
      throw AuthFailureException(e.code, await mapFirebaseAuthError(e));
    }
  }

  Future<String?> currentUser() async {
    User? userCredential = _firebaseAuth.currentUser;

    String? token = await userCredential?.getIdToken(true);

    if (kDebugMode) {
      print("token : ${token!}");
    }
    return (userCredential != null)
        ? userCredential.uid
        : null;
  }

  Future<void> signOut() async {
    return _firebaseAuth.signOut();
  }

  Future<UserCredential?> signInWithGoogle() async {
    // Trigger the authentication flow
    final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();

    if (googleUser == null) return null;
    // Obtain the auth details from the request
    final GoogleSignInAuthentication googleAuth =
        await googleUser.authentication;

    if (googleAuth.accessToken != null && googleAuth.idToken != null) {
      // Create a new credential
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Once signed in, return the UserCredential
      return await FirebaseAuth.instance.signInWithCredential(credential);
    } else {
      return null;
    }
  }

  Future<UserCredential?> signInWithFacebook() async {
    return null;
  }


  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _firebaseAuth.sendPasswordResetEmail(email: AppTheme.cleanEmail(email));
    } on FirebaseAuthException catch (e) {
      throw AuthFailureException(e.code, await mapFirebaseAuthError(e));
    }
  }

}
