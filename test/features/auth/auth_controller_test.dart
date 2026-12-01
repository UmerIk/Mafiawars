import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_flutter_app/features/auth/domain/entities/user_entity.dart';
import 'package:my_flutter_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:my_flutter_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:my_flutter_app/features/auth/presentation/providers/profile_form_provider.dart';

class FakeAuthRepository implements AuthRepository {
  UserEntity? mockUser;
  UserEntity? googleProfile;
  UserEntity? appleProfile;
  Object? appleError;
  Completer<UserEntity?>? appleGate;
  int appleSignIns = 0;

  @override
  Future<UserEntity?> signInWithApple() async {
    appleSignIns++;
    if (appleError != null) throw appleError!;
    return mockUser = await (appleGate?.future ?? Future.value(appleProfile));
  }

  @override
  Future<UserEntity?> signInWithGoogle() async => mockUser = googleProfile;

  @override
  Stream<UserEntity?> get authStateChanges => Stream.value(mockUser);

  @override
  UserEntity? get currentUser => mockUser;

  @override
  Future<UserEntity> signInAnonymously({required String displayName}) async {
    mockUser = UserEntity(
      uid: 'fake_uid',
      displayName: displayName,
      avatarUrl: '',
      createdAt: DateTime.now(),
    );
    return mockUser!;
  }

  @override
  Future<void> updateProfile(
      {required String displayName, required String avatarUrl}) async {
    if (mockUser != null) {
      mockUser =
          mockUser!.copyWith(displayName: displayName, avatarUrl: avatarUrl);
    }
  }

  @override
  Future<void> signOut() async {
    mockUser = null;
  }

  @override
  Future<UserEntity?> getUserProfile(String uid) async {
    return mockUser;
  }
}

void main() {
  late ProviderContainer container;
  late FakeAuthRepository fakeRepo;

  setUp(() {
    fakeRepo = FakeAuthRepository();
    container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(fakeRepo),
      ],
    );
  });

  tearDown(() {
    container.dispose();
  });

  test('signInAnonymously sets state loading then data', () async {
    final controller = container.read(authControllerProvider.notifier);
    expect(container.read(authControllerProvider).hasError, false);

    await controller.signInAnonymously(displayName: 'TestAgent');
    expect(container.read(authControllerProvider).hasError, false);
    expect(fakeRepo.currentUser?.displayName, 'TestAgent');
  });

  test('updateProfile updates repo and invalidates authStateChangesProvider',
      () async {
    final controller = container.read(authControllerProvider.notifier);
    await controller.signInAnonymously(displayName: 'OriginalName');

    await controller.updateProfile(
        displayName: 'NewName', avatarUrl: 'new_url');
    expect(fakeRepo.currentUser?.displayName, 'NewName');
    expect(fakeRepo.currentUser?.avatarUrl, 'new_url');
  });
  test('Google sign-in returns the saved profile after signing out', () async {
    fakeRepo.googleProfile = UserEntity(
      uid: 'stable-google-uid',
      displayName: 'Existing Agent',
      avatarUrl: 'avatar_16',
      createdAt: DateTime.utc(2026),
      gamesPlayed: 12,
      wins: 4,
      profileSetupComplete: true,
    );
    final controller = container.read(authControllerProvider.notifier);
    final first = await controller.signInWithGoogle();
    await controller.signOut();
    final returning = await controller.signInWithGoogle();

    expect(returning?.uid, first?.uid);
    expect(returning?.displayName, 'Existing Agent');
    expect(returning?.gamesPlayed, 12);
    expect(returning?.profileSetupComplete, true);
  });

  test('cancelling Google sign-in leaves the controller idle', () async {
    final controller = container.read(authControllerProvider.notifier);
    expect(await controller.signInWithGoogle(), isNull);
    expect(container.read(authControllerProvider).hasError, isFalse);
    expect(container.read(authControllerProvider).isLoading, isFalse);
  });

  test('Apple restores the saved profile and refreshes the auth stream',
      () async {
    fakeRepo.appleProfile = UserEntity(
      uid: 'apple-uid',
      displayName: 'Apple Agent',
      avatarUrl: 'avatar_16',
      createdAt: DateTime.utc(2026),
      gamesPlayed: 9,
      profileSetupComplete: true,
    );
    final subscription = container.listen(authStateChangesProvider, (_, __) {});
    addTearDown(subscription.close);
    expect(await container.read(authStateChangesProvider.future), isNull);
    container.read(profileSetupPendingProvider.notifier).state = true;
    final controller = container.read(authControllerProvider.notifier);
    final profile = await controller.signInWithApple();
    expect(await container.read(authStateChangesProvider.future), profile);
    expect(container.read(profileSetupPendingProvider), isFalse);
    await controller.signOut();
    final returning = await controller.signInWithApple();
    expect(returning?.uid, profile?.uid);
    expect(returning?.gamesPlayed, 9);
    expect(returning?.profileSetupComplete, isTrue);
  });

  test('cancelling the native Apple sheet leaves the controller idle',
      () async {
    fakeRepo.appleError = FirebaseAuthException(code: 'canceled');
    expect(
        await container.read(authControllerProvider.notifier).signInWithApple(),
        isNull);
    expect(container.read(authControllerProvider).hasError, isFalse);
    expect(container.read(authControllerProvider).isLoading, isFalse);
    expect(fakeRepo.currentUser, isNull);
  });

  test('Apple failures are exposed and can be retried', () async {
    fakeRepo.appleError = FirebaseAuthException(code: 'network-request-failed');
    final controller = container.read(authControllerProvider.notifier);
    await controller.signInWithApple();
    expect(container.read(authControllerProvider).error, fakeRepo.appleError);
    fakeRepo.appleError = null;
    await controller.signInWithApple();
    expect(container.read(authControllerProvider).hasError, isFalse);
  });

  test('only one provider can sign in while Apple is pending', () async {
    fakeRepo.appleGate = Completer<UserEntity?>();
    final controller = container.read(authControllerProvider.notifier);
    final pending = controller.signInWithApple();
    expect(container.read(authControllerProvider).isLoading, isTrue);
    expect(await controller.signInWithApple(), isNull);
    expect(await controller.signInWithGoogle(), isNull);
    expect(fakeRepo.appleSignIns, 1);
    fakeRepo.appleGate!.complete(null);
    await pending;
    expect(container.read(authControllerProvider).isLoading, isFalse);
  });
}
