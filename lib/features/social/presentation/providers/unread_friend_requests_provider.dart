// Created by Hamza Ali on 2026-11-27.
import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/friend_request_entity.dart';
import 'social_providers.dart';

final friendRequestInboxProvider =
    StateNotifierProvider.autoDispose<FriendRequestInbox, Set<String>>((ref) {
  final uid = ref.watch(authStateChangesProvider).valueOrNull?.uid ??
      ref.watch(authRepositoryProvider).currentUser?.uid;
  return FriendRequestInbox(uid);
});

final unreadFriendRequestsProvider = Provider.autoDispose<int>((ref) {
  final seen = ref.watch(friendRequestInboxProvider);
  final requests = ref.watch(pendingRequestsStreamProvider).valueOrNull ?? [];
  return requests
      .where((request) => !seen.contains(requestReceipt(request)))
      .length;
});

// Request documents reuse the sender ID, so a new request also needs its date.
String requestReceipt(FriendRequestEntity request) =>
    '${request.id}:${request.createdAt.microsecondsSinceEpoch}';

class FriendRequestInbox extends StateNotifier<Set<String>> {
  FriendRequestInbox(String? uid)
      : _key = uid == null ? null : 'friendRequestsSeen.$uid',
        super({}) {
    _load();
  }

  final String? _key;
  Future<SharedPreferences>? _preferences;
  Future<void> _pendingWrite = Future.value();

  Future<void> _load() async {
    final key = _key;
    if (key == null) return;
    try {
      final preferences =
          await (_preferences ??= SharedPreferences.getInstance());
      if (!mounted) return;
      final stored = preferences.getStringList(key) ?? const <String>[];
      if (stored.any((id) => !state.contains(id))) {
        state = {...stored, ...state};
      }
    } catch (error, stackTrace) {
      developer.log('Could not read friend request receipts',
          name: 'AgentNetwork', error: error, stackTrace: stackTrace);
    }
  }

  void markSeen(List<FriendRequestEntity> requests) {
    final receipts = requests.map(requestReceipt).toSet();
    if (receipts.every(state.contains)) return;
    state = {...state, ...receipts};
    final key = _key;
    if (key == null) return;
    final snapshot = state.toList(growable: false);
    // Persist in order so a slow write cannot restore an older unread count.
    _pendingWrite = _pendingWrite.then((_) async {
      try {
        final preferences =
            await (_preferences ??= SharedPreferences.getInstance());
        final saved = preferences.getStringList(key) ?? const <String>[];
        if (!await preferences.setStringList(
            key, {...saved, ...snapshot}.toList())) {
          developer.log('Could not save friend request receipts',
              name: 'AgentNetwork');
        }
      } catch (error, stackTrace) {
        developer.log('Could not save friend request receipts',
            name: 'AgentNetwork', error: error, stackTrace: stackTrace);
      }
    });
  }
}
