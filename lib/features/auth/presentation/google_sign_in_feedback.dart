// Created by Hamza Ali on 2026-11-27.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

/// Preserves Google-specific feedback for account linking on the dashboard.
String googleSignInFeedback(Object? error) => _signInFeedback(error, 'Google');

String authSignInFeedback(Object? error) => _signInFeedback(error, null);

String _signInFeedback(Object? error, String? provider) {
  final signIn = provider == null ? 'Sign-in' : '$provider sign-in';
  final account = provider == null ? 'account' : '$provider account';
  return switch (error) {
    FirebaseAuthException(
      code: 'credential-already-in-use' ||
          'account-exists-with-different-credential' ||
          'email-already-in-use'
    ) =>
      'This $account is already linked to another profile.',
    FirebaseAuthException(
      code: 'operation-not-allowed' ||
          'invalid-credential' ||
          'invalid-response' ||
          'not-configured'
    ) ||
    PlatformException(code: 'sign_in_failed' || 'developer_error') =>
      '$signIn is unavailable for this app configuration.',
    MissingPluginException() => '$signIn is unavailable on this platform.',
    FirebaseAuthException(code: 'unsupported-platform') =>
      'Apple sign-in is available only on iOS.',
    FirebaseAuthException(code: 'popup-blocked') =>
      'Allow the Google sign-in popup and try again.',
    FirebaseAuthException(code: 'user-disabled') =>
      'This account has been disabled.',
    FirebaseAuthException(code: 'too-many-requests') =>
      'Too many sign-in attempts. Please try again later.',
    FirebaseException(code: 'network-request-failed' || 'unavailable') ||
    PlatformException(code: 'network_error') =>
      'Check your connection and try signing in again.',
    FirebaseException(code: 'permission-denied') =>
      'The server did not allow access to your saved profile.',
    _ => provider == null
        ? 'Couldn’t sign in. Please try again.'
        : 'Couldn’t sign in with $provider. Please try again.',
  };
}
