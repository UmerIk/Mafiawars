enum GameRoomStatus { lobby, inGame, completed }

enum GamePhase {
  lobby,
  nightMafia,
  nightDoctor,
  nightDetective,
  dayDiscussion,
  dayVoting,
  gameOver,
}

enum PlayerRole {
  mafia,
  doctor,
  detective,
  civilian,
  snitch;

  static PlayerRole fromStoredName(Object? name) =>
      values.firstWhere((role) => role.name == name, orElse: () => civilian);

  String get faction {
    switch (this) {
      case PlayerRole.mafia:
      case PlayerRole.snitch:
        return 'MAFIA';
      case PlayerRole.doctor:
      case PlayerRole.detective:
      case PlayerRole.civilian:
        return 'TOWN';
    }
  }

  String get title {
    switch (this) {
      case PlayerRole.mafia:
        return 'MAFIA';
      case PlayerRole.doctor:
        return 'DOCTOR';
      case PlayerRole.detective:
        return 'DETECTIVE';
      case PlayerRole.civilian:
        return 'CIVILIAN';
      case PlayerRole.snitch:
        return 'SNITCH';
    }
  }
}

/// Profile captured when the Mafia roles are assigned for the round.
class MafiaTeammate {
  final String userId;
  final String displayName;
  final String avatarUrl;

  const MafiaTeammate({
    required this.userId,
    required this.displayName,
    required this.avatarUrl,
  });

  Map<String, String> toJson() => {
        'userId': userId,
        'displayName': displayName,
        'avatarUrl': avatarUrl,
      };

  factory MafiaTeammate.fromJson(Object? value) {
    if (value
        case {
          'userId': final String userId,
          'displayName': final String displayName,
          'avatarUrl': final String avatarUrl,
        }) {
      return MafiaTeammate(
          userId: userId, displayName: displayName, avatarUrl: avatarUrl);
    }
    throw const FormatException('Invalid Mafia teammate profile.');
  }
}

class PlayerRoleEntity {
  final String userId;
  final PlayerRole role;
  final String faction;
  final List<MafiaTeammate> mafiaTeammates;

  const PlayerRoleEntity({
    required this.userId,
    required this.role,
    required this.faction,
    this.mafiaTeammates = const [],
  });

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'role': role.name,
      'faction': faction,
      if ((role == PlayerRole.snitch || role == PlayerRole.mafia) &&
          mafiaTeammates.isNotEmpty)
        'mafiaTeammates':
            mafiaTeammates.map((agent) => agent.toJson()).toList(),
    };
  }

  factory PlayerRoleEntity.fromJson(Map<String, dynamic> json) {
    final role = PlayerRole.fromStoredName(json['role']);
    // Older private role documents do not have a teammate snapshot.
    final roster = role == PlayerRole.snitch || role == PlayerRole.mafia
        ? json['mafiaTeammates']
        : null;
    if (roster != null && roster is! List) {
      throw const FormatException('Invalid Mafia teammate list.');
    }
    return PlayerRoleEntity(
      userId: json['userId'] ?? '',
      role: role,
      faction: json['faction'] ?? 'TOWN',
      mafiaTeammates: roster is List
          ? List.unmodifiable(roster.map(MafiaTeammate.fromJson))
          : const [],
    );
  }
}

class MafiaChatMessageEntity {
  final String id;
  final String senderId;
  final String senderDisplayName;
  final String message;
  final DateTime timestamp;

  const MafiaChatMessageEntity({
    required this.id,
    required this.senderId,
    required this.senderDisplayName,
    required this.message,
    required this.timestamp,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'senderId': senderId,
      'senderDisplayName': senderDisplayName,
      'message': message,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory MafiaChatMessageEntity.fromJson(Map<String, dynamic> json) {
    return MafiaChatMessageEntity(
      id: json['id'] ?? '',
      senderId: json['senderId'] ?? '',
      senderDisplayName: json['senderDisplayName'] ?? 'Agent',
      message: json['message'] ?? '',
      timestamp: json['timestamp'] != null
          ? DateTime.parse(json['timestamp'])
          : DateTime.now(),
    );
  }
}

class RoomPlayerEntity {
  final String userId;
  final String displayName;
  final String avatarUrl;
  final int slotIndex;
  final bool isHost;
  final bool isReady;
  final bool isAlive;
  final String eliminationType; // 'killed', 'eliminated', or 'disconnected'
  final DateTime joinedAt;

  const RoomPlayerEntity({
    required this.userId,
    required this.displayName,
    required this.avatarUrl,
    required this.slotIndex,
    this.isHost = false,
    this.isReady = false,
    this.isAlive = true,
    this.eliminationType = 'killed',
    required this.joinedAt,
  });

  /// A departed agent has no voice access. Only match eliminations use Ghost.
  bool get canSpeakInGhostVoice =>
      !isAlive &&
      (eliminationType == 'killed' || eliminationType == 'eliminated');

  RoomPlayerEntity copyWith({
    String? displayName,
    String? avatarUrl,
    int? slotIndex,
    bool? isHost,
    bool? isReady,
    bool? isAlive,
    String? eliminationType,
  }) {
    return RoomPlayerEntity(
      userId: userId,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      slotIndex: slotIndex ?? this.slotIndex,
      isHost: isHost ?? this.isHost,
      isReady: isReady ?? this.isReady,
      isAlive: isAlive ?? this.isAlive,
      eliminationType: eliminationType ?? this.eliminationType,
      joinedAt: joinedAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'userId': userId,
      'displayName': displayName,
      'avatarUrl': avatarUrl,
      'slotIndex': slotIndex,
      'isHost': isHost,
      'isReady': isReady,
      'isAlive': isAlive,
      'eliminationType': eliminationType,
      'joinedAt': joinedAt.toIso8601String(),
    };
  }

  factory RoomPlayerEntity.fromJson(Map<String, dynamic> json) {
    return RoomPlayerEntity(
      userId: json['userId'] ?? '',
      displayName: json['displayName'] ?? 'Agent',
      avatarUrl: json['avatarUrl'] ?? '',
      slotIndex: json['slotIndex'] ?? 0,
      isHost: json['isHost'] ?? false,
      isReady: json['isReady'] ?? false,
      isAlive: json['isAlive'] ?? true,
      eliminationType: json['eliminationType'] ?? 'killed',
      joinedAt: json['joinedAt'] != null
          ? DateTime.parse(json['joinedAt'])
          : DateTime.now(),
    );
  }
}

/// Public vote outcome captured before the ballot documents are cleared.
class VoteElimination {
  const VoteElimination({required this.playerId, required this.voterIds});

  final String playerId;
  final List<String> voterIds;

  Map<String, dynamic> toJson() => {'playerId': playerId, 'voterIds': voterIds};

  static VoteElimination? fromJson(Object? value) {
    if (value
        case {'playerId': final String id, 'voterIds': final List voters}) {
      if (id.isNotEmpty &&
          voters.isNotEmpty &&
          voters.every((v) => v is String)) {
        return VoteElimination(
            playerId: id, voterIds: List.unmodifiable(voters));
      }
    }
    return null;
  }
}

class GameRoomEntity {
  static const minimumPlayers = 5;

  bool allGuestsReady(Iterable<RoomPlayerEntity> players) =>
      players.every((player) => player.userId == hostId || player.isReady);

  final String roomId;
  final String code;
  final String hostId;
  final GameRoomStatus status;
  final GamePhase phase;
  final DateTime? phaseEndTime;
  final DateTime? sunriseEndTime;
  final VoteElimination? voteElimination;
  final String? winningFaction;
  final List<String> alivePlayerIds;
  final List<String> eliminatedPlayerIds;
  final List<String> readyToVoteUserIds;
  final Map<String, String>? nightFacts;
  final Map<String, String> revealedRoles;
  final Map<String, int> roleCounts;
  final int maxPlayers;
  final int playerCount;
  final DateTime createdAt;

  const GameRoomEntity({
    required this.roomId,
    required this.code,
    required this.hostId,
    this.status = GameRoomStatus.lobby,
    this.phase = GamePhase.lobby,
    this.phaseEndTime,
    this.sunriseEndTime,
    this.voteElimination,
    this.winningFaction,
    this.nightFacts,
    this.revealedRoles = const {},
    this.roleCounts = const {},
    this.alivePlayerIds = const [],
    this.eliminatedPlayerIds = const [],
    this.readyToVoteUserIds = const [],
    this.maxPlayers = 12,
    this.playerCount = 1,
    required this.createdAt,
  });

  /// A pending Sunrise owns the phase timer until the host opens discussion.
  /// Rooms created before timed Sunrise can still have no deadline.
  bool get isSunrisePending =>
      phase == GamePhase.dayDiscussion &&
      (phaseEndTime == null || phaseEndTime == sunriseEndTime);

  PlayerRole? revealedRoleFor(String userId) {
    final roleName = revealedRoles[userId];
    return PlayerRole.values.where((role) => role.name == roleName).firstOrNull;
  }

  GameRoomEntity copyWith({
    String? hostId,
    GameRoomStatus? status,
    GamePhase? phase,
    DateTime? phaseEndTime,
    DateTime? sunriseEndTime,
    String? winningFaction,
    Map<String, String>? nightFacts,
    List<String>? alivePlayerIds,
    List<String>? eliminatedPlayerIds,
    List<String>? readyToVoteUserIds,
    int? maxPlayers,
    int? playerCount,
  }) {
    return GameRoomEntity(
      roomId: roomId,
      code: code,
      hostId: hostId ?? this.hostId,
      status: status ?? this.status,
      phase: phase ?? this.phase,
      phaseEndTime: phaseEndTime ?? this.phaseEndTime,
      sunriseEndTime: sunriseEndTime ?? this.sunriseEndTime,
      voteElimination: voteElimination,
      winningFaction: winningFaction ?? this.winningFaction,
      nightFacts: nightFacts ?? this.nightFacts,
      revealedRoles: revealedRoles,
      roleCounts: roleCounts,
      alivePlayerIds: alivePlayerIds ?? this.alivePlayerIds,
      eliminatedPlayerIds: eliminatedPlayerIds ?? this.eliminatedPlayerIds,
      readyToVoteUserIds: readyToVoteUserIds ?? this.readyToVoteUserIds,
      maxPlayers: maxPlayers ?? this.maxPlayers,
      playerCount: playerCount ?? this.playerCount,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'roomId': roomId,
      'code': code,
      'hostId': hostId,
      'status': status.name,
      'phase': phase.name,
      'phaseEndTime': phaseEndTime?.toIso8601String(),
      'sunriseEndTime': sunriseEndTime?.toIso8601String(),
      if (voteElimination != null) 'voteElimination': voteElimination!.toJson(),
      'winningFaction': winningFaction,
      'nightFacts': nightFacts,
      'revealedRoles': revealedRoles,
      'roleCounts': roleCounts,
      'alivePlayerIds': alivePlayerIds,
      'eliminatedPlayerIds': eliminatedPlayerIds,
      'readyToVoteUserIds': readyToVoteUserIds,
      'maxPlayers': maxPlayers,
      'playerCount': playerCount,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory GameRoomEntity.fromJson(Map<String, dynamic> json) {
    return GameRoomEntity(
      roomId: json['roomId'] ?? '',
      code: json['code'] ?? '',
      hostId: json['hostId'] ?? '',
      status: GameRoomStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => GameRoomStatus.lobby,
      ),
      phase: GamePhase.values.firstWhere(
        (e) => e.name == json['phase'],
        orElse: () => GamePhase.lobby,
      ),
      phaseEndTime: json['phaseEndTime'] != null
          ? DateTime.parse(json['phaseEndTime'])
          : null,
      sunriseEndTime: json['sunriseEndTime'] != null
          ? DateTime.parse(json['sunriseEndTime'])
          : null,
      winningFaction: json['winningFaction'],
      voteElimination: VoteElimination.fromJson(json['voteElimination']),
      revealedRoles:
          Map<String, String>.from(json['revealedRoles'] ?? const {}),
      roleCounts: Map<String, int>.from(json['roleCounts'] ?? const {}),
      nightFacts: json['nightFacts'] != null
          ? Map<String, String>.from(json['nightFacts'])
          : null,
      alivePlayerIds: List<String>.from(json['alivePlayerIds'] ?? []),
      eliminatedPlayerIds: List<String>.from(json['eliminatedPlayerIds'] ?? []),
      readyToVoteUserIds: List<String>.from(json['readyToVoteUserIds'] ?? []),
      maxPlayers: json['maxPlayers'] ?? 12,
      playerCount: json['playerCount'] ?? 1,
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
    );
  }
}
