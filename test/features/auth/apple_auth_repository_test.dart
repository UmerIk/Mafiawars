// Created by Hamza Ali on 2026-12-01.
// Firestore's sealed interfaces are faked only at the repository test boundary.
// ignore_for_file: subtype_of_sealed_class, must_be_immutable

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_flutter_app/features/auth/data/repositories/auth_repository_impl.dart';

class _User extends Fake implements User {
  _User({this.isAnonymous = false, this.displayName = 'Apple Agent'});
  @override
  final bool isAnonymous;
  @override
  final String? displayName;
  @override
  String get uid => 'apple-uid';
  @override
  UserMetadata get metadata => UserMetadata(0, 0);
  AuthProvider? linkedProvider;
  Object? linkError;
  @override
  Future<UserCredential> linkWithProvider(AuthProvider provider) async {
    linkedProvider = provider;
    if (linkError != null) throw linkError!;
    return _Credential(_User());
  }
}

class _Credential extends Fake implements UserCredential {
  _Credential(this.user);
  @override
  final User? user;
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User? currentUser;
  User? resultUser = _User();
  AuthProvider? signedInProvider;
  @override
  Future<UserCredential> signInWithProvider(AuthProvider provider) async {
    signedInProvider = provider;
    return _Credential(resultUser);
  }
}

class _Snapshot extends Fake implements DocumentSnapshot<Map<String, dynamic>> {
  Map<String, dynamic>? fields;
  @override
  String get id => 'apple-uid';
  @override
  Map<String, dynamic>? data() => fields;
}

class _Document extends Fake
    implements DocumentReference<Map<String, dynamic>> {
  final snapshot = _Snapshot();
  @override
  Future<DocumentSnapshot<Map<String, dynamic>>> get(
          [GetOptions? options]) async =>
      snapshot;
}

class _Collection extends Fake
    implements CollectionReference<Map<String, dynamic>> {
  final document = _Document();
  String? requestedUid;
  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) {
    requestedUid = path;
    return document;
  }
}

class _Transaction extends Fake implements Transaction {
  _Transaction(this.document);
  final _Document document;
  @override
  Future<DocumentSnapshot<T>> get<T extends Object?>(
          DocumentReference<T> documentReference) async =>
      document.snapshot as DocumentSnapshot<T>;
  @override
  Transaction set<T>(DocumentReference<T> documentReference, T data,
      [SetOptions? options]) {
    document.snapshot.fields = data as Map<String, dynamic>;
    return this;
  }
}

class _Firestore extends Fake implements FirebaseFirestore {
  final users = _Collection();
  @override
  CollectionReference<Map<String, dynamic>> collection(String path) {
    expect(path, 'users');
    return users;
  }

  @override
  Future<T> runTransaction<T>(TransactionHandler<T> transactionHandler,
          {Duration timeout = const Duration(seconds: 30),
          int maxAttempts = 5}) =>
      transactionHandler(_Transaction(users.document));
}

void main() {
  late _Auth auth;
  late _Firestore firestore;
  late AuthRepositoryImpl repository;
  setUp(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    auth = _Auth();
    firestore = _Firestore();
    repository = AuthRepositoryImpl(firebaseAuth: auth, firestore: firestore);
  });
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('native Apple provider requests name/email and restores saved progress',
      () async {
    firestore.users.document.snapshot.fields = {
      'displayName': 'Saved Agent',
      'avatarUrl': 'avatar_16',
      'gamesPlayed': 12,
      'profileSetupComplete': true,
    };
    final profile = await repository.signInWithApple();
    final provider = auth.signedInProvider! as AppleAuthProvider;
    expect(provider.scopes, containsAll(['name', 'email']));
    expect(firestore.users.requestedUid, 'apple-uid');
    expect(profile?.displayName, 'Saved Agent');
    expect(profile?.gamesPlayed, 12);
    expect(profile?.profileSetupComplete, isTrue);
    expect(profile?.isAnonymous, isFalse);
  });

  for (final name in ['Apple Agent', null]) {
    test('new Apple profile handles supplied name=$name', () async {
      auth.resultUser = _User(displayName: name);
      final profile = await repository.signInWithApple();
      expect(profile?.displayName, name ?? 'Agent_appl');
      expect(profile?.profileSetupComplete, isFalse);
      expect(profile?.isAnonymous, isFalse);
      expect(firestore.users.document.snapshot.fields?['displayName'],
          profile?.displayName);
    });
  }

  test('anonymous user links Apple without starting another sign-in', () async {
    final guest = _User(isAnonymous: true);
    auth.currentUser = guest;
    await repository.signInWithApple();
    expect(guest.linkedProvider, isA<AppleAuthProvider>());
    expect(auth.signedInProvider, isNull);
  });

  test('link conflict preserves the guest without switching accounts',
      () async {
    final guest = _User(isAnonymous: true)
      ..linkError = FirebaseAuthException(code: 'credential-already-in-use');
    auth.currentUser = guest;
    await expectLater(repository.signInWithApple(), throwsA(guest.linkError));
    expect(auth.currentUser, same(guest));
    expect(auth.signedInProvider, isNull);
  });

  test('missing Firebase user is reported', () async {
    auth.resultUser = null;
    await expectLater(
        repository.signInWithApple(),
        throwsA(isA<FirebaseAuthException>()
            .having((e) => e.code, 'code', 'missing-authenticated-user')));
  });

  for (final platform
      in TargetPlatform.values.where((p) => p != TargetPlatform.iOS)) {
    test('rejects ${platform.name} before invoking Firebase', () async {
      debugDefaultTargetPlatformOverride = platform;
      await expectLater(
          repository.signInWithApple(),
          throwsA(isA<FirebaseAuthException>()
              .having((e) => e.code, 'code', 'unsupported-platform')));
      expect(auth.signedInProvider, isNull);
    });
  }
}
