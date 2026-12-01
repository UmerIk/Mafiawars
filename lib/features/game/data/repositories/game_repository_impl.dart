import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../../auth/data/models/user_model.dart';
import '../../domain/entities/chat_message_entity.dart';
import '../../domain/entities/game_room_entity.dart';
import '../../domain/repositories/game_repository.dart';
import '../../domain/room_access_error.dart';
import '../../domain/game_phase_timing.dart';
import '../logic/game_state_machine.dart';
import '../logic/role_allocator.dart';
import '../models/game_room_model.dart';

class GameRepositoryImpl implements GameRepository {
  final FirebaseAuth? _authOverride;
  final FirebaseFirestore? _firestoreOverride;

  GameRepositoryImpl({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _authOverride = auth,
        _firestoreOverride = firestore;

  FirebaseAuth get _auth {
    if (_authOverride != null) return _authOverride;
    if (Firebase.apps.isEmpty) throw Exception('Firebase App not initialized');
    return FirebaseAuth.instance;
  }

  FirebaseFirestore get _firestore {
    if (_firestoreOverride != null) return _firestoreOverride;
    if (Firebase.apps.isEmpty) throw Exception('Firebase App not initialized');
    return FirebaseFirestore.instance;
  }

  String get _currentUserId {
    final user = _auth.currentUser;
    if (user == null) throw Exception('User not authenticated');
    return user.uid;
  }

  String _generateRoomCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final random = Random();
    return List.generate(6, (index) => chars[random.nextInt(chars.length)]).join();
  }

  String _getSubcollectionName(String channel) {
    switch (channel.toLowerCase()) {
      case 'mafia':
        return 'mafia_chat';
      case 'ghost':
        return 'ghost_chat';
      case 'public':
      default:
        return 'public_chat';
    }
  }

  static const _activeRoomField = 'activeRoomId';
  static const _memberSlotsField = 'memberSlots';

  Future<void> _switchFromActiveRoom(
    Transaction transaction,
    DocumentSnapshot<Map<String, dynamic>> user,
    String nextRoomId,
    ({String roomId, Map<String, int>? legacy, Map<String, PlayerRole> roles})? departure, {
    String? confirmedDepartureRoomId,
  }) async {
    final activeId = user.data()?[_activeRoomField];
    if (activeId is! String || activeId.isEmpty || activeId == nextRoomId) return;
    if (departure?.roomId != activeId) throw RoomAccessError.changed;
    final active = await transaction.get(_firestore.collection('rooms').doc(activeId));
    if (!active.exists) return;
    final slots = _roomSlots(active, departure!.legacy);
    if (!slots.containsKey(user.id)) return;
    final room = GameRoomModel.fromFirestore(active);
    if (room.status == GameRoomStatus.inGame && confirmedDepartureRoomId != activeId) {
      throw RoomAccessError.alreadyJoined(activeId);
    }
    _writeDeparture(transaction, active.reference, room, slots, user.id, departure.roles);
  }

  Future<({String roomId, Map<String, int>? legacy, Map<String, PlayerRole> roles})?>
      _prepareActiveDeparture(DocumentReference<Map<String, dynamic>> userRef) async {
    final user = await userRef.get(const GetOptions(source: Source.server));
    final id = user.data()?[_activeRoomField];
    if (id is! String || id.isEmpty) return null;
    final source = await _firestore.collection('rooms').doc(id)
        .get(const GetOptions(source: Source.server));
    return (roomId: id, legacy: await _legacySlots(source), roles: await _departureRoles(source));
  }

  Future<Map<String, PlayerRole>> _departureRoles(
      DocumentSnapshot<Map<String, dynamic>> room) async {
    if (room.data()?['status'] != GameRoomStatus.inGame.name) return {};
    try {
      return await _readRoles(room.reference);
    } on FirebaseException catch (error, stackTrace) {
      if (error.code != 'permission-denied') rethrow;
      debugPrint('The host will resolve victory after departure: $error\n$stackTrace');
      return {};
    }
  }

  @override
  Future<void> leaveActiveRoom() async {
    final user = await _firestore.collection('users').doc(_currentUserId)
        .get(const GetOptions(source: Source.server));
    final roomId = user.data()?[_activeRoomField];
    if (roomId is String && roomId.isNotEmpty) await leaveRoom(roomId);
  }

  // Older rooms lack a root roster. Bootstrap from their existing player docs
  // and reject if a legacy write changes the count before the transaction.
  Future<Map<String, int>?> _legacySlots(
    DocumentSnapshot<Map<String, dynamic>> room,
  ) async {
    if (!room.exists || room.data()?[_memberSlotsField] is Map) return null;
    final players = await room.reference
        .collection('public_players')
        .get(const GetOptions(source: Source.server));
    return {
      for (final player in players.docs)
        player.id: RoomPlayerModel.fromFirestore(player).slotIndex,
    };
  }

  Map<String, int> _roomSlots(
    DocumentSnapshot<Map<String, dynamic>> room,
    Map<String, int>? legacy,
  ) {
    final stored = room.data()?[_memberSlotsField];
    if (stored is Map) {
      if (stored.isNotEmpty && stored.length != room.data()?['playerCount']) {
        throw RoomAccessError.changed;
      }
      return Map<String, int>.from(stored);
    }
    if (legacy == null) throw RoomAccessError.changed;
    if (legacy.isNotEmpty && legacy.length != room.data()?['playerCount']) {
      throw RoomAccessError.changed;
    }
    return Map.of(legacy);
  }

  @override
  Future<GameRoomEntity> createRoom({int maxPlayers = 12}) async {
    final uid = _currentUserId;
    final userRef = _firestore.collection('users').doc(uid);
    final roomRef = _firestore.collection('rooms').doc();
    final room = GameRoomModel(
      roomId: roomRef.id,
      code: _generateRoomCode(),
      hostId: uid,
      status: GameRoomStatus.lobby,
      phase: GamePhase.lobby,
      maxPlayers: maxPlayers,
      playerCount: 1,
      createdAt: DateTime.now(),
    );

    final departure = await _prepareActiveDeparture(userRef);
    return _firestore.runTransaction((transaction) async {
      final user = await transaction.get(userRef);
      await _switchFromActiveRoom(transaction, user, roomRef.id, departure);
      final profile = UserModel.fromFirestore(user);
      final player = RoomPlayerModel(
        userId: uid,
        displayName: profile.displayName,
        avatarUrl: profile.avatarUrl,
        slotIndex: 0,
        isHost: true,
        isReady: true,
        joinedAt: room.createdAt,
      );
      transaction.set(roomRef, {
        ...room.toFirestore(),
        _memberSlotsField: {uid: 0},
      });
      transaction.set(
        roomRef.collection('public_players').doc(uid),
        player.toFirestore(),
      );
      transaction.set(userRef, {_activeRoomField: roomRef.id},
          SetOptions(merge: true));
      return room;
    });
  }

  @override
  Future<GameRoomEntity> joinRoomByCode(String code, {String? expectedRoomId, String? confirmedDepartureRoomId}) async {
    final trimmedCode = code.trim().toUpperCase();
    if (trimmedCode.length != 6) {
      throw const RoomAccessError('Enter a valid 6-character room code.');
    }

    final rooms = _firestore.collection('rooms');
    final DocumentSnapshot<Map<String, dynamic>> candidate;
    if (expectedRoomId != null && expectedRoomId.isNotEmpty) {
      // A saved invitation must never join a different room with a reused code.
      candidate = await rooms.doc(expectedRoomId)
          .get(const GetOptions(source: Source.server));
    } else {
      final query = await rooms
          .where('code', isEqualTo: trimmedCode)
          .where('status', isEqualTo: GameRoomStatus.lobby.name)
          .limit(1)
          .get(const GetOptions(source: Source.server));
      if (query.docs.isEmpty) throw RoomAccessError.missing;
      candidate = query.docs.first;
    }
    if (!candidate.exists || candidate.data()?['code'] != trimmedCode) {
      throw RoomAccessError.missing;
    }

    final legacy = await _legacySlots(candidate);
    final roomRef = candidate.reference;
    final uid = _currentUserId;
    final userRef = _firestore.collection('users').doc(uid);
    final playerRef = roomRef.collection('public_players').doc(uid);
    final departure = await _prepareActiveDeparture(userRef);
    return _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(roomRef);
      if (!snapshot.exists || snapshot.data()?['code'] != trimmedCode) {
        throw RoomAccessError.missing;
      }
      final room = GameRoomModel.fromFirestore(snapshot);
      if (room.status != GameRoomStatus.lobby) throw RoomAccessError.started;
      final slots = _roomSlots(snapshot, legacy);
      if (slots.isEmpty || !slots.containsKey(room.hostId)) {
        throw RoomAccessError.missing;
      }
      final host = await transaction.get(
        roomRef.collection('public_players').doc(room.hostId),
      );
      if (!host.exists) throw RoomAccessError.missing;

      final user = await transaction.get(userRef);
      if (!slots.containsKey(uid) && slots.length >= room.maxPlayers) {
        throw RoomAccessError('Room is full (maximum ${room.maxPlayers} players).');
      }
      // Validate the destination before releasing the old seat in this transaction.
      await _switchFromActiveRoom(transaction, user, roomRef.id, departure,
          confirmedDepartureRoomId: confirmedDepartureRoomId);
      if (!slots.containsKey(uid)) {
        final used = slots.values.toSet();
        var slot = 0;
        while (used.contains(slot)) {
          slot++;
        }
        final profile = UserModel.fromFirestore(user);
        final player = RoomPlayerModel(
          userId: uid,
          displayName: profile.displayName,
          avatarUrl: profile.avatarUrl,
          slotIndex: slot,
          isReady: false,
          joinedAt: DateTime.now(),
        );
        slots[uid] = slot;
        transaction.set(playerRef, player.toFirestore());
      }
      transaction.update(roomRef, {
        _memberSlotsField: slots,
        'playerCount': slots.length,
      });
      transaction.set(userRef, {_activeRoomField: roomRef.id},
          SetOptions(merge: true));
      return room.copyWith(playerCount: slots.length);
    });
  }

  @override
  Future<void> leaveRoom(String roomId) async {
    final uid = _currentUserId;
    final roomRef = _firestore.collection('rooms').doc(roomId);
    final userRef = _firestore.collection('users').doc(uid);
    final candidate = await roomRef.get(const GetOptions(source: Source.server));
    final legacy = await _legacySlots(candidate);

    final playerRoles = await _departureRoles(candidate);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(roomRef);
      final user = await transaction.get(userRef);
      if (snapshot.exists) {
        final room = GameRoomModel.fromFirestore(snapshot);
        final slots = _roomSlots(snapshot, legacy);
        _writeDeparture(transaction, roomRef, room, slots, uid, playerRoles);
      }
      // Clearing an old room must not release membership in a newer one.
      if (user.data()?[_activeRoomField] == roomId) {
        transaction.update(userRef, {_activeRoomField: FieldValue.delete()});
      }
    });
  }

  // Apply the same departure rules for leaving, dashboard entry, or switching.
  void _writeDeparture(
    Transaction transaction,
    DocumentReference<Map<String, dynamic>> roomRef,
    GameRoomModel room,
    Map<String, int> slots,
    String uid,
    Map<String, PlayerRole> playerRoles,
  ) {
    if (slots.remove(uid) == null) return;
    final playerRef = roomRef.collection('public_players').doc(uid);
    final activeGame = room.status == GameRoomStatus.inGame;
    if (activeGame) {
      // Keep the player visible in the current match after releasing their seat.
      transaction.update(playerRef, {
        'isAlive': false,
        'isHost': false,
        'eliminationType': 'disconnected',
      });
    } else if (room.status == GameRoomStatus.lobby) {
      transaction.delete(playerRef);
    }

    if (slots.isEmpty) {
      transaction.delete(roomRef);
    } else {
      final updates = <String, dynamic>{
        _memberSlotsField: slots,
        'playerCount': slots.length,
      };
      if (activeGame) {
        final alive = room.alivePlayerIds.where((id) => id != uid).toList();
        final eliminated = {...room.eliminatedPlayerIds, uid};
        final ready = room.readyToVoteUserIds.where((id) => id != uid);
        updates.addAll({
          'alivePlayerIds': alive,
          'eliminatedPlayerIds': eliminated.toList(),
          'readyToVoteUserIds': ready.toList(),
        });
        final winner = playerRoles.isEmpty ? null : GameStateMachine.checkVictory(
          playerRoles: playerRoles, alivePlayerIds: alive,
        );
        if (winner != null && !room.isSunrisePending) {
          updates.addAll(_completedGame(winner, playerRoles));
        } else if (winner != null) {
          updates['winningFaction'] = winner;
        }
      }
      if (room.hostId == uid) {
        final nextHost = slots.keys.first;
        transaction.update(
          roomRef.collection('public_players').doc(nextHost),
          {'isHost': true, 'isReady': true},
        );
        updates['hostId'] = nextHost;
      }
      transaction.update(roomRef, updates);
    }
  }

  @override
  Future<void> markLobbyReady(String roomId) async {
    final uid = _currentUserId;
    final roomRef = _firestore.collection('rooms').doc(roomId);
    final playerRef = roomRef.collection('public_players').doc(uid);

    // A retry sets the same value, and a concurrent start closes readiness.
    await _firestore.runTransaction((transaction) async {
      final room = await transaction.get(roomRef);
      if (!room.exists) throw RoomAccessError.missing;
      if (room.data()?['status'] != GameRoomStatus.lobby.name) {
        throw RoomAccessError.started;
      }
      final player = await transaction.get(playerRef);
      if (!player.exists) throw RoomAccessError.notMember;
      if (player.data()?['isReady'] != true) {
        transaction.update(playerRef, {'isReady': true});
      }
    });
  }

  @override
  Future<void> startGame(String roomId) async {
    final uid = _currentUserId;
    final roomRef = _firestore.collection('rooms').doc(roomId);
    final candidate = await roomRef.get(const GetOptions(source: Source.server));
    final legacy = await _legacySlots(candidate);
    await _firestore.runTransaction((transaction) async {
      final roomDoc = await transaction.get(roomRef);
      if (!roomDoc.exists) throw RoomAccessError.missing;
      final room = GameRoomModel.fromFirestore(roomDoc);
      if (room.status != GameRoomStatus.lobby) throw RoomAccessError.started;
      if (room.hostId != uid) throw RoomAccessError.hostOnly;

      // Validate the current roster and each ready flag in the same transaction
      // that publishes the round, so concurrent joins and leaves trigger a retry.
      final slots = _roomSlots(roomDoc, legacy);
      if (slots.length < GameRoomEntity.minimumPlayers) {
        throw RoomAccessError.notEnoughPlayers;
      }
      final playerDocs = await Future.wait([
        for (final playerId in slots.keys)
          transaction.get(roomRef.collection('public_players').doc(playerId)),
      ]);
      if (playerDocs.any((player) => !player.exists)) {
        throw RoomAccessError.changed;
      }
      final players = playerDocs.map(RoomPlayerModel.fromFirestore).toList();
      if (!room.allGuestsReady(players)) throw RoomAccessError.guestsNotReady;

      // Room IDs are reused for rematches, so each game needs its own identity.
      final matchId = roomRef.collection('matchIds').doc().id;
      final playerIds = players.map((p) => p.userId).toList();
      final roleAssignments = RoleAllocator.allocateRoles(playerIds);
      final roleCounts = <String, int>{};
      final mafiaTeam = <MafiaTeammate>[];
      // Count by role and capture only actual Mafia for the private roster.
      for (final player in players) {
        final role = roleAssignments[player.userId]!;
        roleCounts.update(role.name, (current) => current + 1, ifAbsent: () => 1);
        if (role == PlayerRole.mafia) {
          mafiaTeam.add(MafiaTeammate(
            userId: player.userId,
            displayName: player.displayName,
            avatarUrl: player.avatarUrl,
          ));
        }
      }

      final now = DateTime.now();
      final nightEnd = now.add(GamePhaseTiming.agentBriefing + GameStateMachine.nightPhaseDuration);

      transaction.update(roomRef, {
        'status': GameRoomStatus.inGame.name,
        'phase': GamePhase.nightMafia.name,
        'phaseEndTime': Timestamp.fromDate(nightEnd),
        'alivePlayerIds': playerIds,
        'matchId': matchId,
        'matchPlayerIds': playerIds,
        'roleCounts': roleCounts,
        'revealedRoles': FieldValue.delete(),
        'eliminatedPlayerIds': [],
        'readyToVoteUserIds': [],
      });

      roleAssignments.forEach((userId, role) {
        final roleEntity = PlayerRoleEntity(
          userId: userId,
          role: role,
          faction: role.faction,
          mafiaTeammates: role == PlayerRole.snitch || role == PlayerRole.mafia
              ? mafiaTeam
              : const [],
        );

        final privateRoleRef = roomRef.collection('private_roles').doc(userId);
        transaction.set(privateRoleRef, roleEntity.toJson());
      });

      for (final agent in mafiaTeam) {
        final mafiaTeamRef = roomRef.collection('mafia_team').doc(agent.userId);
        transaction.set(mafiaTeamRef, agent.toJson());
      }
    });
  }

  @override
  Stream<GameRoomEntity?> getRoomStream(String roomId) {
    try {
      if (Firebase.apps.isEmpty) return Stream.value(null);
      return _firestore
          .collection('rooms')
          .doc(roomId)
          .snapshots()
          .map((doc) => doc.exists ? GameRoomModel.fromFirestore(doc) : null);
    } catch (_) {
      return Stream.value(null);
    }
  }

  @override
  Stream<List<RoomPlayerEntity>> getRoomPlayersStream(String roomId) {
    try {
      if (Firebase.apps.isEmpty) return Stream.value([]);
      return _firestore
          .collection('rooms')
          .doc(roomId)
          .collection('public_players')
          .orderBy('slotIndex')
          .snapshots()
          .map((snapshot) =>
              snapshot.docs.map((doc) => RoomPlayerModel.fromFirestore(doc)).toList());
    } catch (_) {
      return Stream.value([]);
    }
  }

  @override
  Future<PlayerRoleEntity?> getMyRole(String roomId) async {
    final uid = _currentUserId;
    final doc = await _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('private_roles')
        .doc(uid)
        .get();

    if (!doc.exists) return null;
    return PlayerRoleEntity.fromJson(doc.data()!);
  }

  @override
  Stream<PlayerRoleEntity?> getMyRoleStream(String roomId) {
    try {
      if (Firebase.apps.isEmpty) return Stream.value(null);
      final uid = _auth.currentUser?.uid;
      if (uid == null) return Stream.value(null);

      return _firestore
          .collection('rooms')
          .doc(roomId)
          .collection('private_roles')
          .doc(uid)
          .snapshots()
          .map((doc) => doc.exists ? PlayerRoleEntity.fromJson(doc.data()!) : null);
    } catch (_) {
      return Stream.value(null);
    }
  }

  @override
  Future<void> submitPhaseAction({
    required String roomId,
    required String targetUserId,
  }) async {
    final uid = _currentUserId;
    final roomDoc = await _firestore.collection('rooms').doc(roomId).get();
    if (!roomDoc.exists) return;

    final room = GameRoomModel.fromFirestore(roomDoc);
    final briefingEnds = room.phaseEndTime?.subtract(GamePhaseTiming.nightAction);
    if (room.status != GameRoomStatus.inGame ||
        !room.alivePlayerIds.contains(uid) ||
        !room.alivePlayerIds.contains(targetUserId) ||
        (room.phase == GamePhase.nightMafia &&
            GamePhaseTiming.secondsUntil(briefingEnds, DateTime.now()) > 0)) {
      throw const RoomAccessError('This night action is no longer available.');
    }
    debugPrint('👉 [GameRepository] submitPhaseAction called: actor=$uid -> target=$targetUserId in phase: ${room.phase.name}');

    if (room.phase == GamePhase.dayVoting) {
      await submitDayVote(roomId: roomId, targetUserId: targetUserId);
    } else {
      final actionDocId = (room.phase == GamePhase.nightMafia)
          ? 'nightMafia_$uid'
          : room.phase.name;

      await _firestore
          .collection('rooms')
          .doc(roomId)
          .collection('actions')
          .doc(actionDocId)
          .set({'actorId': uid, 'targetId': targetUserId, 'timestamp': FieldValue.serverTimestamp()});
    }
  }

  @override
  Future<void> submitDayVote({
    required String roomId,
    required String targetUserId,
  }) async {
    final uid = _currentUserId;
    debugPrint('🗳️ [GameRepository] Submitting Day Vote: voter=$uid -> target=$targetUserId in room $roomId');

    await _firestore
        .collection('rooms')
        .doc(roomId)
        .collection('votes')
        .doc(uid)
        .set({
      'voterId': uid,
      'targetId': targetUserId,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> toggleReadyToVote(String roomId) async {
    final uid = _currentUserId;
    final roomRef = _firestore.collection('rooms').doc(roomId);

    await _firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(roomRef);
      if (!snapshot.exists) return;

      final room = GameRoomModel.fromFirestore(snapshot);
      if (room.phase != GamePhase.dayDiscussion || room.isSunrisePending ||
          !room.alivePlayerIds.contains(uid) ||
          GamePhaseTiming.secondsUntil(room.sunriseEndTime, DateTime.now()) > 0) return;

      final currentList = List<String>.from(room.readyToVoteUserIds);
      if (currentList.contains(uid)) {
        currentList.remove(uid);
      } else {
        currentList.add(uid);
      }

      transaction.update(roomRef, {'readyToVoteUserIds': currentList});

      if (currentList.length >= room.alivePlayerIds.length && room.alivePlayerIds.isNotEmpty) {
        final now = DateTime.now();
        final votingEnd = now.add(GameStateMachine.dayVotingDuration);
        transaction.update(roomRef, {
          'phase': GamePhase.dayVoting.name,
          'phaseEndTime': Timestamp.fromDate(votingEnd),
          'sunriseEndTime': FieldValue.delete(),
          'readyToVoteUserIds': [],
        });
      }
    });
  }

  @override
  Future<void> sendMafiaChatMessage({
    required String roomId,
    required String message,
  }) async {
    await sendMultiChannelChatMessage(
      roomId: roomId,
      message: message,
      channel: 'mafia',
    );
  }

  @override
  Stream<List<MafiaChatMessageEntity>> getMafiaChatStream(String roomId) {
    return getMultiChannelChatStream(roomId: roomId, channel: 'mafia').map(
      (messages) => messages
          .map((m) => MafiaChatMessageEntity(
                id: m.id,
                senderId: m.senderId,
                senderDisplayName: m.senderDisplayName,
                message: m.message,
                timestamp: m.timestamp,
              ))
          .toList(),
    );
  }

  @override
  Future<void> sendMultiChannelChatMessage({
    required String roomId,
    required String message,
    required String channel,
  }) async {
    final uid = _currentUserId;
    final trimmed = message.trim();
    if (trimmed.isEmpty) return;

    final room = _firestore.collection('rooms').doc(roomId);
    final membership = await room.collection('public_players').doc(uid).get();
    final player = membership.data();
    final alive = player?['isAlive'] != false;
    final role = channel == 'mafia' ? await getMyRole(roomId) : null;
    final writable = switch (channel) {
      'public' => alive,
      'mafia' => alive && role?.role == PlayerRole.mafia,
      'ghost' => !alive,
      _ => false,
    };
    if (player == null || player['eliminationType'] == 'disconnected' || !writable) {
      throw const RoomAccessError('This chat is read only or unavailable.');
    }

    final userDoc = await _firestore.collection('users').doc(uid).get();
    final userModel = UserModel.fromFirestore(userDoc);

    final subcollection = _getSubcollectionName(channel);
    final chatRef = _firestore
        .collection('rooms')
        .doc(roomId)
        .collection(subcollection)
        .doc();

    final chatMsg = ChatMessageEntity(
      id: chatRef.id,
      senderId: uid,
      senderDisplayName: userModel.displayName,
      senderAvatarUrl: userModel.avatarUrl,
      message: trimmed,
      channelType: channel,
      timestamp: DateTime.now(),
    );

    await chatRef.set(chatMsg.toJson());
  }

  @override
  Stream<List<ChatMessageEntity>> getMultiChannelChatStream({
    required String roomId,
    required String channel,
  }) {
    try {
      if (Firebase.apps.isEmpty) return Stream.value([]);
      final subcollection = _getSubcollectionName(channel);

      return _firestore
          .collection('rooms')
          .doc(roomId)
          .collection(subcollection)
          .orderBy('timestamp', descending: false)
          .snapshots()
          .map((snapshot) => snapshot.docs
              .map((doc) => ChatMessageEntity.fromJson(doc.data()))
              .toList());
    } catch (_) {
      return Stream.value([]);
    }
  }

  @override
  Stream<Map<String, String>> getRoomVotesStream(String roomId) {
    try {
      if (Firebase.apps.isEmpty) return Stream.value({});
      return _firestore
          .collection('rooms')
          .doc(roomId)
          .collection('votes')
          .snapshots()
          .map((snapshot) {
        final Map<String, String> votes = {};
        for (final doc in snapshot.docs) {
          votes[doc.id] = doc.data()['targetId'] ?? '';
        }
        return votes;
      });
    } catch (_) {
      return Stream.value({});
    }
  }

  @override
  Stream<Map<String, String>> getRoomActionsStream(String roomId) {
    try {
      if (Firebase.apps.isEmpty) return Stream.value({});
      return _firestore
          .collection('rooms')
          .doc(roomId)
          .collection('actions')
          .snapshots()
          .map((snapshot) {
        final Map<String, String> actions = {};
        for (final doc in snapshot.docs) {
          actions[doc.id] = doc.data()['targetId'] ?? '';
        }
        return actions;
      });
    } catch (_) {
      return Stream.value({});
    }
  }

  Future<Map<String, PlayerRole>> _readRoles(
      DocumentReference<Map<String, dynamic>> room) async {
    final roles = await room.collection('private_roles').get();
    return {
      for (final doc in roles.docs)
        doc.id: PlayerRole.fromStoredName(doc.data()['role']),
    };
  }

  Map<String, dynamic> _completedGame(
      String winner, Map<String, PlayerRole> roles) => {
    'phase': GamePhase.gameOver.name,
    'status': GameRoomStatus.completed.name,
    'completedAt': FieldValue.serverTimestamp(),
    'winningFaction': winner,
    'revealedRoles': {for (final entry in roles.entries) entry.key: entry.value.name},
    'phaseEndTime': FieldValue.delete(),
    'sunriseEndTime': FieldValue.delete(),
  };

  @override
  Future<void> advanceGamePhase(String roomId) async {
    try {
      final roomRef = _firestore.collection('rooms').doc(roomId);
      final roomDoc = await roomRef.get();
      if (!roomDoc.exists) return;

      final room = GameRoomModel.fromFirestore(roomDoc);
      final now = DateTime.now();
      if (room.status != GameRoomStatus.inGame || room.hostId != _currentUserId) return;
      if (room.phase == GamePhase.nightMafia &&
          GamePhaseTiming.secondsUntil(room.phaseEndTime?.subtract(GamePhaseTiming.nightAction), now) > 0) return;
      if (room.phase == GamePhase.dayDiscussion &&
          GamePhaseTiming.secondsUntil(room.sunriseEndTime, now) > 0) return;

      final playerRoles = await _readRoles(roomRef);
      if (room.isSunrisePending) {
        await _firestore.runTransaction((transaction) async {
          final current = GameRoomModel.fromFirestore(await transaction.get(roomRef));
          if (!current.isSunrisePending ||
              current.hostId != _currentUserId ||
              current.phaseEndTime != room.phaseEndTime) return;
          if (current.phaseEndTime == null) {
            // Recover rooms that were waiting for audio before the app update.
            final deadline = Timestamp.fromDate(DateTime.now().add(GamePhaseTiming.sunriseBriefing));
            transaction.update(roomRef, {'sunriseEndTime': deadline, 'phaseEndTime': deadline});
            return;
          }
          final winner = current.winningFaction;
          final endedAt = current.phaseEndTime!;
          transaction.update(roomRef, winner != null ? _completedGame(winner, playerRoles) : {
            'sunriseEndTime': Timestamp.fromDate(endedAt),
            'phaseEndTime': Timestamp.fromDate(endedAt.add(GamePhaseTiming.discussion)),
          });
        });
        return;
      }

      final actionsSnapshot = await roomRef.collection('actions').get();


      final Map<String, String> phaseActions = {};
      for (final doc in actionsSnapshot.docs) {
        final actor = doc.data()['actorId'];
        if (actor == null || room.alivePlayerIds.contains(actor)) {
          phaseActions[doc.id] = doc.data()['targetId'] ?? '';
        }
      }

      final votesSnapshot = await roomRef.collection('votes').get();
      final Map<String, String> dayVotes = {};
      for (final doc in votesSnapshot.docs) {
        final target = doc.data()['targetId'];
        if (room.alivePlayerIds.contains(doc.id) && room.alivePlayerIds.contains(target)) {
          dayVotes[doc.id] = target;
        }
      }

      final result = GameStateMachine.advancePhase(
        currentPhase: room.phase,
        playerRoles: playerRoles,
        currentAliveIds: room.alivePlayerIds,
        currentEliminatedIds: room.eliminatedPlayerIds,
        phaseActions: phaseActions,
        dayVotes: dayVotes,
      );

      final isSunrise = room.phase == GamePhase.nightDetective;
      final nextEndTime = DateTime.now().add(
        isSunrise ? GamePhaseTiming.sunriseBriefing : result.phaseDuration,
      );
      final updateData = <String, dynamic>{
        'phase': (isSunrise ? GamePhase.dayDiscussion : result.nextPhase).name,
        'phaseEndTime': Timestamp.fromDate(nextEndTime),
        'sunriseEndTime': isSunrise ? Timestamp.fromDate(nextEndTime) : FieldValue.delete(),
        // Publish the decision with the deadline before clearing the ballots.
        'voteElimination': result.voteElimination?.toJson() ?? FieldValue.delete(),
        'alivePlayerIds': result.alivePlayerIds,
        'eliminatedPlayerIds': result.eliminatedPlayerIds,
        'winningFaction': result.winningFaction,
        'status': !isSunrise && result.nextPhase == GamePhase.gameOver
            ? GameRoomStatus.completed.name
            : GameRoomStatus.inGame.name,
        'readyToVoteUserIds': [],
      };

      if (result.nextPhase == GamePhase.nightMafia) {
        updateData['nightFacts'] = FieldValue.delete();
      } else if (result.nightFacts != null) {
        updateData['nightFacts'] = result.nightFacts;
      }

      if (!isSunrise && result.winningFaction != null) {
        updateData.addAll(_completedGame(result.winningFaction!, playerRoles));
      }

      await _firestore.runTransaction((transaction) async {
        final current = GameRoomModel.fromFirestore(await transaction.get(roomRef));
        // A departure or another phase advance can supersede this resolution.
        if (current.hostId != _currentUserId ||
            current.phase != room.phase || current.phaseEndTime != room.phaseEndTime ||
            !listEquals(current.alivePlayerIds, room.alivePlayerIds) ||
            !listEquals(current.eliminatedPlayerIds, room.eliminatedPlayerIds)) return;
        transaction.update(roomRef, updateData);

        final previouslyEliminated = room.eliminatedPlayerIds.toSet();
        final eliminationType =
            room.phase == GamePhase.dayVoting ? 'eliminated' : 'killed';
        for (final uid in result.eliminatedPlayerIds) {
          if (!previouslyEliminated.contains(uid)) {
            transaction.update(roomRef.collection('public_players').doc(uid), {
              'isAlive': false,
              'eliminationType': eliminationType,
            });
          }
        }

        // Clear each ballot set at the end of its corresponding phase.
        if (room.phase == GamePhase.nightDetective) {
          for (final doc in actionsSnapshot.docs) {
            transaction.delete(doc.reference);
          }
        }
        if (room.phase == GamePhase.dayVoting) {
          for (final doc in votesSnapshot.docs) {
            transaction.delete(doc.reference);
          }
        }
      });
    } catch (error, stackTrace) {
      debugPrint('Error advancing phase: $error\n$stackTrace');
      rethrow;
    }
  }

  @override
  Future<void> resetRoomToLobby(String roomId) async {
    try {
      final roomRef = _firestore.collection('rooms').doc(roomId);
      final roomDoc = await roomRef.get();
      if (!roomDoc.exists) return;
      if (roomDoc.data()?['status'] != GameRoomStatus.completed.name) return;

      final playersSnapshot = await roomRef.collection('public_players').get();
      final legacySlots = await _legacySlots(roomDoc);
      final actionsSnapshot = await roomRef.collection('actions').get();
      final votesSnapshot = await roomRef.collection('votes').get();
      final uid = _currentUserId;
      await _firestore.runTransaction((transaction) async {
        final current = await transaction.get(roomRef);
        // Only reset the completed match, even if several members tap together.
        if (current.data()?['status'] != GameRoomStatus.completed.name ||
            current.data()?['completedAt'] != roomDoc.data()?['completedAt']) return;
        final slots = _roomSlots(current, legacySlots);
        if (!slots.containsKey(uid)) throw RoomAccessError.missing;

        transaction.update(roomRef, {
          'status': GameRoomStatus.lobby.name,
          'completedAt': FieldValue.delete(),
          'matchId': FieldValue.delete(),
          'matchPlayerIds': FieldValue.delete(),
          'phase': GamePhase.lobby.name,
          'phaseEndTime': FieldValue.delete(),
          'sunriseEndTime': FieldValue.delete(),
          'winningFaction': FieldValue.delete(),
          'revealedRoles': FieldValue.delete(),
          'roleCounts': FieldValue.delete(),
          'voteElimination': FieldValue.delete(),
          'nightFacts': FieldValue.delete(),
          'alivePlayerIds': slots.keys.toList(),
          'eliminatedPlayerIds': [],
          'readyToVoteUserIds': [],
        });
        for (final doc in playersSnapshot.docs) {
          if (slots.containsKey(doc.id)) {
            transaction.update(doc.reference, {
              'isAlive': true,
              'isReady': doc.id == current.data()?['hostId'],
              'eliminationType': FieldValue.delete(),
            });
          } else {
            transaction.delete(doc.reference);
            transaction.delete(roomRef.collection('private_roles').doc(doc.id));
          }
        }
        for (final doc in [...actionsSnapshot.docs, ...votesSnapshot.docs]) {
          transaction.delete(doc.reference);
        }
      });
    } catch (error, stackTrace) {
      debugPrint('Error resetting room to lobby: $error\n$stackTrace');
      rethrow;
    }
  }

  @override
  Future<Map<String, PlayerRole>> getAllRoomRoles(String roomId) async {
    try {
      return await _readRoles(_firestore.collection('rooms').doc(roomId));
    } catch (e) {
      debugPrint('Error fetching all room roles: $e');
      return {};
    }
  }
}
