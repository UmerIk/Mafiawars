// Created by Hamza Ali on 2026-11-27.
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';

/// Keeps actionable Google and profile errors distinct from a cancelled picker.
String googleSignInFeedback(Object? error) => switch (error) {
      FirebaseAuthException(
        code: 'credential-already-in-use' ||
            'account-exists-with-different-credential' ||
            'email-already-in-use'
      ) =>
        'This Google account is already linked to another profile.',
      FirebaseAuthException(
        code: 'operation-not-allowed' || 'invalid-credential'
      ) ||
      PlatformException(code: 'sign_in_failed' || 'developer_error') =>
        'Google sign-in is unavailable for this app configuration.',
      MissingPluginException() =>
        'Google sign-in is unavailable on this platform.',
      FirebaseAuthException(code: 'popup-blocked') =>
        'Allow the Google sign-in popup and try again.',
      FirebaseAuthException(code: 'user-disabled') =>
        'This account has been disabled.',
      FirebaseException(code: 'network-request-failed' || 'unavailable') ||
      PlatformException(code: 'network_error') =>
        'Check your connection and try signing in again.',
      FirebaseException(code: 'permission-denied') =>
        'The server did not allow access to your saved profile.',
      _ => 'Couldn’t sign in with Google. Please try again.',
    };
