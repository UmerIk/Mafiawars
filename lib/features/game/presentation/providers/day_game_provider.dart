// Created by Hamza Ali on 2026-11-25.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/repositories/game_repository.dart';
import 'game_providers.dart';
import 'night_action_provider.dart';

class DayActionController extends StateNotifier<AsyncValue<String?>> {
  DayActionController(this.repository, this.roomId)
      : super(const AsyncData(null));
  final GameRepository repository;
  final String roomId;
  Future<void> vote(String target) => _perform(
      () => repository.submitDayVote(roomId: roomId, targetUserId: target),
      target);
  Future<void> ready() =>
      _perform(() => repository.toggleReadyToVote(roomId), state.valueOrNull);
  Future<void> _perform(Future<void> Function() action, String? target) async {
    if (state.isLoading) return;
    final previous = state;
    state = const AsyncLoading<String?>().copyWithPrevious(previous);
    try {
      await action();
      if (mounted) state = AsyncData(target);
    } catch (error, stack) {
      if (mounted) {
        state = AsyncError<String?>(error, stack).copyWithPrevious(previous);
      }
    }
  }
}

final dayActionProvider = StateNotifierProvider.autoDispose
    .family<DayActionController, AsyncValue<String?>, NightActionSession>((ref,
            session) =>
        DayActionController(ref.watch(gameRepositoryProvider), session.roomId));
