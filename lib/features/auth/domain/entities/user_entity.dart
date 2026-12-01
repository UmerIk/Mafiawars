class UserEntity {
  final String uid;
  final String displayName;
  final String avatarUrl;
  final DateTime createdAt;
  final int gamesPlayed;
  final int wins;
  final int winsAsMafia;
  final int winsAsCitizen;
  final bool? profileSetupComplete;
  final bool isAnonymous;
  final DateTime? lastActive;
  final String userStatus; // 'online', 'in_game', 'offline'

  const UserEntity({
    required this.uid,
    required this.displayName,
    required this.avatarUrl,
    required this.createdAt,
    this.gamesPlayed = 0,
    this.wins = 0,
    this.winsAsMafia = 0,
    this.winsAsCitizen = 0,
    this.userStatus = 'offline',
    this.lastActive,
    this.profileSetupComplete,
    this.isAnonymous = false,
  });

  UserEntity copyWith({
    String? displayName,
    String? avatarUrl,
    int? gamesPlayed,
    int? wins,
    int? winsAsMafia,
    int? winsAsCitizen,
    String? userStatus,
    bool? profileSetupComplete,
    bool? isAnonymous,
  }) {
    return UserEntity(
      uid: uid,
      displayName: displayName ?? this.displayName,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      createdAt: createdAt,
      gamesPlayed: gamesPlayed ?? this.gamesPlayed,
      wins: wins ?? this.wins,
      winsAsMafia: winsAsMafia ?? this.winsAsMafia,
      winsAsCitizen: winsAsCitizen ?? this.winsAsCitizen,
      userStatus: userStatus ?? this.userStatus,
      lastActive: lastActive,
      profileSetupComplete: profileSetupComplete ?? this.profileSetupComplete,
      isAnonymous: isAnonymous ?? this.isAnonymous,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'uid': uid,
      'displayName': displayName,
      'avatarUrl': avatarUrl,
      'createdAt': createdAt.toIso8601String(),
      'gamesPlayed': gamesPlayed,
      'wins': wins,
      'winsAsMafia': winsAsMafia,
      'winsAsCitizen': winsAsCitizen,
      'status': userStatus,
      if (lastActive != null) 'lastActive': lastActive!.toIso8601String(),
      if (profileSetupComplete != null)
        'profileSetupComplete': profileSetupComplete,
    };
  }

  factory UserEntity.fromJson(Map<String, dynamic> json) {
    return UserEntity(
      uid: json['uid'] ?? '',
      displayName: json['displayName'] ?? 'Agent',
      avatarUrl: json['avatarUrl'] ?? '',
      createdAt: json['createdAt'] != null
          ? DateTime.parse(json['createdAt'])
          : DateTime.now(),
      gamesPlayed: json['gamesPlayed'] ?? 0,
      wins: json['wins'] ?? 0,
      winsAsMafia: json['winsAsMafia'] ?? 0,
      winsAsCitizen: json['winsAsCitizen'] ?? 0,
      userStatus: json['status'] ?? 'offline',
      lastActive: DateTime.tryParse(json['lastActive']?.toString() ?? ''),
      profileSetupComplete: json['profileSetupComplete'] as bool?,
    );
  }
}
