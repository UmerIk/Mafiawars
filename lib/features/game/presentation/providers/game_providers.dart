import 'dart:developer' as developer;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/game_repository_impl.dart';
import '../../domain/entities/game_room_entity.dart';
import '../../domain/room_access_error.dart';
import '../../domain/repositories/game_repository.dart';

// One clock subscription updates all countdown surfaces in the room.
final gameClockProvider = StreamProvider.autoDispose<DateTime>((ref) async* {
  yield DateTime.now();
  yield* Stream.periodic(const Duration(seconds: 1), (_) => DateTime.now());
});

final roomInlineFeedbackProvider =
    StateProvider.autoDispose.family<String?, String>((ref, roomId) => null);

final gameRepositoryProvider = Provider<GameRepository>((ref) {
  return GameRepositoryImpl();
});

final activeRoomStreamProvider =
    StreamProvider.family<GameRoomEntity?, String>((ref, roomId) {
  final gameRepo = ref.watch(gameRepositoryProvider);
  return gameRepo.getRoomStream(roomId);
});

final roomPlayersStreamProvider =
    StreamProvider.family<List<RoomPlayerEntity>, String>((ref, roomId) {
  final gameRepo = ref.watch(gameRepositoryProvider);
  return gameRepo.getRoomPlayersStream(roomId);
});

final myRoleStreamProvider =
    StreamProvider.family<PlayerRoleEntity?, String>((ref, roomId) {
  final gameRepo = ref.watch(gameRepositoryProvider);
  return gameRepo.getMyRoleStream(roomId).handleError(
    (Object error, StackTrace stack) {
      developer.log('Could not load the private role',
          name: 'Game', error: error, stackTrace: stack);
      Error.throwWithStackTrace(error, stack);
    },
  );
});

final mafiaChatStreamProvider =
    StreamProvider.family<List<MafiaChatMessageEntity>, String>((ref, roomId) {
  final gameRepo = ref.watch(gameRepositoryProvider);
  return gameRepo.getMafiaChatStream(roomId);
});

final roomVotesStreamProvider =
    StreamProvider.family<Map<String, String>, String>((ref, roomId) {
  final gameRepo = ref.watch(gameRepositoryProvider);
  return gameRepo.getRoomVotesStream(roomId);
});

final roomActionsStreamProvider =
    StreamProvider.family<Map<String, String>, String>((ref, roomId) {
  final gameRepo = ref.watch(gameRepositoryProvider);
  return gameRepo.getRoomActionsStream(roomId);
});

class GameController extends StateNotifier<AsyncValue<void>> {
  final GameRepository _gameRepository;

  GameController(this._gameRepository) : super(const AsyncValue.data(null));

  Future<T?> _roomOperation<T>(
    String operation,
    Future<T> Function() perform,
  ) async {
    if (state.isLoading) return null;
    state = const AsyncValue.loading();
    try {
      final result = await perform();
      state = const AsyncValue.data(null);
      return result;
    } catch (error, stackTrace) {
      developer.log('Could not $operation room',
          name: 'RoomMembership', error: error, stackTrace: stackTrace);
      state = AsyncValue.error(error, stackTrace);
      return null;
    }
  }

  Future<GameRoomEntity?> createRoom({int maxPlayers = 12}) =>
      _roomOperation('create', () => _gameRepository.createRoom(maxPlayers: maxPlayers));

  Future<GameRoomEntity?> joinRoomByCode(String code, {String? expectedRoomId, String? confirmedDepartureRoomId}) =>
      _roomOperation('join', () => _gameRepository.joinRoomByCode(
            code, expectedRoomId: expectedRoomId,
            confirmedDepartureRoomId: confirmedDepartureRoomId,
          ));

  void clearRoomSwitchConfirmation(String roomId) {
    final error = state.error;
    if (error is RoomAccessError && error.activeRoomId == roomId) {
      state = const AsyncValue.data(null);
    }
  }

  Future<void> leaveActiveRoom() async {
    await _roomOperation('leave active', _gameRepository.leaveActiveRoom);
  }

  Future<void> leaveRoom(String roomId) async {
    await _roomOperation('leave', () => _gameRepository.leaveRoom(roomId));
  }

  Future<void> markLobbyReady(String roomId) async {
    await _roomOperation(
        'mark ready in', () => _gameRepository.markLobbyReady(roomId));
  }

  Future<void> startGame(String roomId) async {
    await _roomOperation('start', () => _gameRepository.startGame(roomId));
  }

  Future<void> submitPhaseAction({
    required String roomId,
    required String targetUserId,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() =>
        _gameRepository.submitPhaseAction(roomId: roomId, targetUserId: targetUserId));
  }

  Future<void> submitDayVote({
    required String roomId,
    required String targetUserId,
  }) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() =>
        _gameRepository.submitDayVote(roomId: roomId, targetUserId: targetUserId));
  }

  Future<void> toggleReadyToVote(String roomId) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _gameRepository.toggleReadyToVote(roomId));
  }

  Future<void> sendMafiaChatMessage({
    required String roomId,
    required String message,
  }) async {
    state = await AsyncValue.guard(() =>
        _gameRepository.sendMafiaChatMessage(roomId: roomId, message: message));
  }

  Future<void> advanceGamePhase(String roomId) async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => _gameRepository.advanceGamePhase(roomId));
  }

  Future<void> resetRoomToLobby(String roomId) async {
    await _roomOperation('reopen', () => _gameRepository.resetRoomToLobby(roomId));
  }
}

final gameControllerProvider =
    StateNotifierProvider<GameController, AsyncValue<void>>((ref) {
  return GameController(ref.watch(gameRepositoryProvider));
});
