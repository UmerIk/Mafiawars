import 'package:flutter_test/flutter_test.dart';
import 'package:my_flutter_app/features/game/domain/entities/game_room_entity.dart';

void main() {
  test('Mafia and Snitch private roles serialize Mafia identities', () {
    const agent = MafiaTeammate(
        userId: 'mafia', displayName: 'Rayven', avatarUrl: 'avatar_11');
    const snitch = PlayerRoleEntity(
      userId: 'snitch',
      role: PlayerRole.snitch,
      faction: 'MAFIA',
      mafiaTeammates: [agent],
    );
    final decoded = PlayerRoleEntity.fromJson(snitch.toJson());
    expect(decoded.mafiaTeammates.single.toJson(), agent.toJson());

    const mafia = PlayerRoleEntity(
      userId: 'other-mafia',
      role: PlayerRole.mafia,
      faction: 'MAFIA',
      mafiaTeammates: [agent],
    );
    expect(
        PlayerRoleEntity.fromJson(mafia.toJson())
            .mafiaTeammates
            .single
            .toJson(),
        agent.toJson());

    final legacy = snitch.toJson()..remove('mafiaTeammates');
    expect(PlayerRoleEntity.fromJson(legacy).mafiaTeammates, isEmpty);

    final town = PlayerRoleEntity.fromJson(
        {...snitch.toJson(), 'role': 'civilian', 'faction': 'TOWN'});
    expect(town.mafiaTeammates, isEmpty);
    expect(
      const PlayerRoleEntity(
        userId: 'town',
        role: PlayerRole.civilian,
        faction: 'TOWN',
        mafiaTeammates: [agent],
      ).toJson(),
      isNot(contains('mafiaTeammates')),
    );
  });

  test('rooms round-trip their published elimination decision', () {
    final room = GameRoomEntity(
      roomId: 'room',
      code: 'ABCDEF',
      hostId: 'host',
      createdAt: DateTime(2026, 11, 30),
      voteElimination: const VoteElimination(
        playerId: 'eliminated',
        voterIds: ['first', 'second'],
      ),
    );

    final data = room.toJson();
    final decision = GameRoomEntity.fromJson(data).voteElimination;
    expect(decision?.playerId, 'eliminated');
    expect(decision?.voterIds, ['first', 'second']);

    data.remove('voteElimination');
    expect(GameRoomEntity.fromJson(data).voteElimination, isNull);
  });

  group('GameRoomEntity & RoomPlayerEntity', () {
    final now = DateTime.now();

    test('GameRoomEntity JSON serialization & deserialization', () {
      final room = GameRoomEntity(
        roomId: 'room_123',
        code: 'MAFIA7',
        hostId: 'host_456',
        status: GameRoomStatus.lobby,
        maxPlayers: 12,
        playerCount: 4,
        createdAt: now,
      );

      final json = room.toJson();
      expect(json['roomId'], 'room_123');
      expect(json['code'], 'MAFIA7');
      expect(json['status'], 'lobby');

      final deserialized = GameRoomEntity.fromJson(json);
      expect(deserialized.roomId, 'room_123');
      expect(deserialized.code, 'MAFIA7');
      expect(deserialized.status, GameRoomStatus.lobby);
    });

    test('RoomPlayerEntity JSON serialization & deserialization', () {
      final player = RoomPlayerEntity(
        userId: 'user_789',
        displayName: 'Agent Spectre',
        avatarUrl: 'https://example.com/avatar.png',
        slotIndex: 2,
        isHost: true,
        isReady: true,
        joinedAt: now,
      );

      final json = player.toJson();
      expect(json['userId'], 'user_789');
      expect(json['slotIndex'], 2);
      expect(json['isHost'], true);

      final deserialized = RoomPlayerEntity.fromJson(json);
      expect(deserialized.userId, 'user_789');
      expect(deserialized.slotIndex, 2);
      expect(deserialized.isReady, true);
    });
  });
}
