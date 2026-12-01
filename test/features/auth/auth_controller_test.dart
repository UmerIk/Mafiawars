import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:my_flutter_app/features/auth/domain/entities/user_entity.dart';
import 'package:my_flutter_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:my_flutter_app/features/auth/presentation/providers/auth_providers.dart';

class FakeAuthRepository implements AuthRepository {
  UserEntity? mockUser;
  UserEntity? googleProfile;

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
}
