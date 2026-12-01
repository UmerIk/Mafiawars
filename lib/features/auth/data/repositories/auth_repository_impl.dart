import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../domain/display_name_search.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../models/user_model.dart';

class AuthRepositoryImpl implements AuthRepository {
  final fb_auth.FirebaseAuth? _firebaseAuthOverride;
  final FirebaseFirestore? _firestoreOverride;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  AuthRepositoryImpl({
    fb_auth.FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
  })  : _firebaseAuthOverride = firebaseAuth,
        _firestoreOverride = firestore;

  fb_auth.FirebaseAuth get _firebaseAuth {
    if (_firebaseAuthOverride != null) return _firebaseAuthOverride;
    if (Firebase.apps.isEmpty) {
      throw Exception('Firebase App not initialized');
    }
    return fb_auth.FirebaseAuth.instance;
  }

  FirebaseFirestore get _firestore {
    if (_firestoreOverride != null) return _firestoreOverride;
    if (Firebase.apps.isEmpty) {
      throw Exception('Firebase App not initialized');
    }
    return FirebaseFirestore.instance;
  }

  @override
  Stream<UserEntity?> get authStateChanges {
    if (_firebaseAuthOverride == null && Firebase.apps.isEmpty) {
      return Stream.value(null);
    }
    return _firebaseAuth.authStateChanges().asyncMap(
          (user) async => user == null ? null : _loadOrCreateProfile(user),
        );
  }

  @override
  UserEntity? get currentUser {
    try {
      if (_firebaseAuthOverride == null && Firebase.apps.isEmpty) return null;
      final fbUser = _firebaseAuth.currentUser;
      if (fbUser == null) return null;
      return UserEntity(
        uid: fbUser.uid,
        displayName: fbUser.displayName ?? 'Agent',
        avatarUrl: fbUser.photoURL ?? '',
        isAnonymous: fbUser.isAnonymous,
        createdAt: fbUser.metadata.creationTime ?? DateTime.now(),
      );
    } catch (_) {
      return null;
    }
  }

  @override
  Future<UserEntity?> signInWithGoogle() async {
    final auth = _firebaseAuth;
    final guest = auth.currentUser;
    final linkGuest = guest?.isAnonymous == true;
    final fb_auth.UserCredential result;
    if (kIsWeb) {
      final provider = fb_auth.GoogleAuthProvider()
        ..setCustomParameters({'prompt': 'select_account'});
      result = linkGuest
          ? await guest!.linkWithPopup(provider)
          : await auth.signInWithPopup(provider);
    } else {
      final account = await _googleSignIn.signIn();
      if (account == null) return null;
      final tokens = await account.authentication;
      final credential = fb_auth.GoogleAuthProvider.credential(
        idToken: tokens.idToken,
        accessToken: tokens.accessToken,
      );
      result = linkGuest
          ? await guest!.linkWithCredential(credential)
          : await auth.signInWithCredential(credential);
    }
    final user = result.user;
    if (user == null) {
      throw fb_auth.FirebaseAuthException(code: 'missing-authenticated-user');
    }
    return _loadOrCreateProfile(user);
  }

  @override
  Future<UserEntity?> signInWithApple() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.iOS) {
      throw fb_auth.FirebaseAuthException(code: 'unsupported-platform');
    }
    final auth = _firebaseAuth;
    final guest = auth.currentUser;
    final provider = fb_auth.AppleAuthProvider()
      ..addScope('name')
      ..addScope('email');
    // FlutterFire presents Apple's native sheet and handles the nonce, token
    // exchange, and first-authorization full name securely in the iOS SDK.
    final result = guest?.isAnonymous == true
        ? await guest!.linkWithProvider(provider)
        : await auth.signInWithProvider(provider);
    final user = result.user;
    if (user == null) {
      throw fb_auth.FirebaseAuthException(code: 'missing-authenticated-user');
    }
    return _loadOrCreateProfile(user);
  }

  @override
  Future<UserEntity> signInAnonymously({required String displayName}) async {
    final credential = await _firebaseAuth.signInAnonymously();
    final user = credential.user;
    if (user == null) {
      throw fb_auth.FirebaseAuthException(code: 'missing-authenticated-user');
    }
    return _loadOrCreateProfile(user, suggestedName: displayName);
  }

  Future<UserEntity> _loadOrCreateProfile(fb_auth.User user,
      {String? suggestedName}) async {
    final userRef = _firestore.collection('users').doc(user.uid);
    final existing = await userRef.get();
    final model = _savedProfile(existing);
    if (model != null) return model.copyWith(isAnonymous: user.isAnonymous);

    // Auth state and the sign-in action may load a new profile simultaneously.
    // Recheck inside the write transaction to preserve the existing Firebase UID.
    return _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(userRef);
      final saved = _savedProfile(snapshot);
      if (saved != null) return saved.copyWith(isAnonymous: user.isAnonymous);
      final supplied = (suggestedName ?? user.displayName ?? '').trim();
      final name = supplied.isEmpty
          ? 'Agent_${user.uid.length < 4 ? user.uid : user.uid.substring(0, 4)}'
          : String.fromCharCodes(supplied.runes.take(30));
      final existingFields = UserModel.fromFirestore(snapshot);
      final newUser = UserEntity(
        uid: user.uid,
        displayName: name,
        avatarUrl: 'https://api.dicebear.com/7.x/bottts/svg?seed=${user.uid}',
        createdAt: user.metadata.creationTime ?? existingFields.createdAt,
        gamesPlayed: existingFields.gamesPlayed,
        wins: existingFields.wins,
        winsAsMafia: existingFields.winsAsMafia,
        winsAsCitizen: existingFields.winsAsCitizen,
        userStatus: existingFields.userStatus,
        profileSetupComplete: false,
        isAnonymous: user.isAnonymous,
      );
      transaction.set(userRef, UserModel.fromEntity(newUser).toFirestore(),
          SetOptions(merge: true));
      return newUser;
    });
  }

  UserModel? _savedProfile(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final name = snapshot.data()?['displayName'];
    return name is String && name.trim().isNotEmpty
        ? UserModel.fromFirestore(snapshot)
        : null;
  }

  @override
  Future<void> updateProfile(
      {required String displayName, required String avatarUrl}) async {
    final fbUser = _firebaseAuth.currentUser;
    if (fbUser == null) throw Exception('No authenticated user found.');

    final userRef = _firestore.collection('users').doc(fbUser.uid);
    await userRef.update({
      'displayName': displayName.trim(),
      UserModel.displayNameSearchField: normalizeDisplayName(displayName),
      'avatarUrl': avatarUrl,
      UserModel.profileSetupCompleteField: true,
    });
  }

  @override
  Future<void> signOut() async {
    final usedGoogle = _firebaseAuth.currentUser?.providerData
            .any((provider) => provider.providerId == 'google.com') ??
        false;
    await _firebaseAuth.signOut();
    if (!kIsWeb && usedGoogle) {
      try {
        await _googleSignIn.signOut();
      } catch (error, stackTrace) {
        developer.log('Could not clear the native Google sign-in session',
            name: 'Authentication', error: error, stackTrace: stackTrace);
      }
    }
  }

  @override
  Future<UserEntity?> getUserProfile(String uid) async {
    final current = _firebaseAuth.currentUser;
    if (current?.uid == uid) return _loadOrCreateProfile(current!);
    final doc = await _firestore.collection('users').doc(uid).get();
    return doc.exists ? UserModel.fromFirestore(doc) : null;
  }
}
