import 'package:cloud_firestore/cloud_firestore.dart';
import '../../domain/display_name_search.dart';
import '../../domain/entities/user_entity.dart';

class UserModel extends UserEntity {
  static const displayNameSearchField = 'displayNameSearch';
  static const profileSetupCompleteField = 'profileSetupComplete';

  const UserModel({
    required super.uid,
    required super.displayName,
    required super.avatarUrl,
    required super.createdAt,
    super.gamesPlayed,
    super.wins,
    super.winsAsMafia,
    super.winsAsCitizen,
    super.userStatus,
    super.lastActive,
    super.profileSetupComplete,
  });

  factory UserModel.fromEntity(UserEntity entity) {
    return UserModel(
      uid: entity.uid,
      displayName: entity.displayName,
      avatarUrl: entity.avatarUrl,
      createdAt: entity.createdAt,
      gamesPlayed: entity.gamesPlayed,
      wins: entity.wins,
      winsAsMafia: entity.winsAsMafia,
      winsAsCitizen: entity.winsAsCitizen,
      userStatus: entity.userStatus,
      lastActive: entity.lastActive,
      profileSetupComplete: entity.profileSetupComplete,
    );
  }

  factory UserModel.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final data = snapshot.data() ?? {};
    return UserModel(
      uid: snapshot.id,
      displayName: data['displayName'] ?? 'Agent',
      avatarUrl: data['avatarUrl'] ?? '',
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      gamesPlayed: data['gamesPlayed'] ?? 0,
      wins: data['wins'] ?? 0,
      winsAsMafia: data['winsAsMafia'] ?? 0,
      winsAsCitizen: data['winsAsCitizen'] ?? 0,
      userStatus: data['status'] ?? 'offline',
      lastActive: (data['lastActive'] as Timestamp?)?.toDate(),
      profileSetupComplete: data[profileSetupCompleteField] as bool?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'displayName': displayName,
      displayNameSearchField: normalizeDisplayName(displayName),
      'avatarUrl': avatarUrl,
      'createdAt': Timestamp.fromDate(createdAt),
      'gamesPlayed': gamesPlayed,
      'wins': wins,
      'winsAsMafia': winsAsMafia,
      'winsAsCitizen': winsAsCitizen,
      'status': userStatus,
      if (profileSetupComplete != null)
        profileSetupCompleteField: profileSetupComplete,
    };
  }
}
