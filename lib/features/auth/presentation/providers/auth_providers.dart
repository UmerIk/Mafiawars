import 'dart:developer' as developer;

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'profile_form_provider.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/entities/user_entity.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl();
});

final authStateChangesProvider = StreamProvider<UserEntity?>((ref) {
  final authRepo = ref.watch(authRepositoryProvider);
  return authRepo.authStateChanges;
});

class AuthController extends StateNotifier<AsyncValue<void>> {
  final AuthRepository _authRepository;
  final Ref _ref;

  AuthController(this._authRepository, this._ref)
      : super(const AsyncValue.data(null));

  Future<UserEntity?> signInWithGoogle() =>
      _signIn(_authRepository.signInWithGoogle, 'Google');

  Future<UserEntity?> signInWithApple() =>
      _signIn(_authRepository.signInWithApple, 'Apple');

  Future<UserEntity?> _signIn(
      Future<UserEntity?> Function() authenticate, String provider) async {
    if (state.isLoading) return null;
    state = const AsyncValue.loading();
    try {
      final profile = await authenticate();
      if (profile != null) {
        _ref.read(profileSetupPendingProvider.notifier).state = false;
        // Linking updates the account without firing an auth-state change.
        _ref.invalidate(authStateChangesProvider);
      }
      state = const AsyncValue.data(null);
      return profile;
    } catch (error, stackTrace) {
      if (error
          case FirebaseAuthException(
                code: 'canceled' ||
                    'popup-closed-by-user' ||
                    'cancelled-popup-request' ||
                    'web-context-canceled'
              ) ||
              PlatformException(
                code: 'sign_in_canceled' || 'sign_in_cancelled'
              )) {
        state = const AsyncValue.data(null);
        return null;
      }
      developer.log('$provider sign-in or profile restoration failed',
          name: 'Authentication', error: error, stackTrace: stackTrace);
      state = AsyncValue.error(error, stackTrace);
      return null;
    }
  }

  Future<void> signInAnonymously({required String displayName}) async {
    _ref.read(profileSetupPendingProvider.notifier).state = true;
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(
        () => _authRepository.signInAnonymously(displayName: displayName));
    if (state.hasError) {
      _ref.read(profileSetupPendingProvider.notifier).state = false;
    }
  }

  Future<void> updateProfile(
      {required String displayName, required String avatarUrl}) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      await _authRepository.updateProfile(
          displayName: displayName, avatarUrl: avatarUrl);
      _ref.invalidate(authStateChangesProvider);
      await _ref.read(authStateChangesProvider.future);
      _ref.read(profileSetupPendingProvider.notifier).state = false;
    });
  }

  Future<void> signOut() async {
    if (state.isLoading) return;
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _authRepository.signOut());
    if (!state.hasError) {
      _ref.read(profileSetupPendingProvider.notifier).state = false;
    }
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<void>>((ref) {
  return AuthController(ref.watch(authRepositoryProvider), ref);
});
