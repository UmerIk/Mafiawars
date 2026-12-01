import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/domain/entities/user_entity.dart';
import '../../data/repositories/social_repository_impl.dart';
import '../../domain/entities/friend_entity.dart';
import '../../domain/entities/agent_presence.dart';
import '../../domain/entities/friend_request_entity.dart';
import '../../domain/repositories/social_repository.dart';

final socialRepositoryProvider = Provider<SocialRepository>((ref) {
  return SocialRepositoryImpl();
});

final friendsStreamProvider = StreamProvider<List<FriendEntity>>((ref) {
  final socialRepo = ref.watch(socialRepositoryProvider);
  return socialRepo.getFriendsStream();
});

/// Subscribe only while an Agents Network row displays this profile.
final agentPresenceProvider =
    StreamProvider.autoDispose.family<AgentPresence, String>((ref, uid) {
  final profiles = ref.watch(socialRepositoryProvider).getUserStream(uid);
  return Stream<AgentPresence>.multi((output) {
    Timer? expiry;
    final subscription = profiles.listen((user) {
      expiry?.cancel();
      final now = DateTime.now();
      final lastActive = user?.lastActive;
      final status = AgentPresence.resolve(user?.userStatus, lastActive, now);
      output.add(status);
      if (status != AgentPresence.offline && lastActive != null) {
        // An abrupt shutdown produces no Firestore event. Expire locally.
        expiry = Timer(lastActive.add(AgentPresence.lease).difference(now),
            () => output.add(AgentPresence.offline));
      }
    }, onError: (Object error, StackTrace stack) {
      expiry?.cancel();
      debugPrint('Could not read agent presence: $error\n$stack');
      output.add(AgentPresence.offline);
    });
    output.onCancel = () {
      expiry?.cancel();
      return subscription.cancel();
    };
  }).distinct();
});

final pendingRequestsStreamProvider = StreamProvider<List<FriendRequestEntity>>((ref) {
  final socialRepo = ref.watch(socialRepositoryProvider);
  return socialRepo.getPendingRequestsStream();
});

class SocialController extends StateNotifier<AsyncValue<void>> {
  final SocialRepository _socialRepository;

  SocialController(this._socialRepository) : super(const AsyncValue.data(null));

  Future<List<UserEntity>> searchUsers(String query) async {
    return await _socialRepository.searchUsers(query);
  }

  Future<void> sendFriendRequest(UserEntity targetUser) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _socialRepository.sendFriendRequest(targetUser));
  }

  Future<void> acceptFriendRequest(FriendRequestEntity request) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _socialRepository.acceptFriendRequest(request));
  }

  Future<void> rejectFriendRequest(String requestId) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _socialRepository.rejectFriendRequest(requestId));
  }

  Future<void> removeFriend(String friendId) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _socialRepository.removeFriend(friendId));
  }
}

final socialControllerProvider = StateNotifierProvider<SocialController, AsyncValue<void>>((ref) {
  return SocialController(ref.watch(socialRepositoryProvider));
});
