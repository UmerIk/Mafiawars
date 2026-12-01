// Created by Hamza Ali on 2026-11-28.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/design/design_components.dart';
import '../../domain/entities/game_room_entity.dart';
import '../providers/briefing_providers.dart';
import '../providers/game_providers.dart';
import 'game_role_card.dart';

/// The toolbar opens the same two-sided card as the scheduled briefing.
class RoomRoleDialog extends ConsumerWidget {
  const RoomRoleDialog({super.key, required this.roomId});

  final String roomId;

  static Future<void> show(BuildContext context, String roomId) =>
      AppDialog.show<void>(context,
          minHeight: 150, builder: (_) => RoomRoleDialog(roomId: roomId));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(activeRoomStreamProvider(roomId)).valueOrNull;
    final showRole = ref.watch(briefingDialogRoleSideProvider(roomId));
    return RoomAgentBriefingCard(
      roomId: roomId,
      room: room,
      showRole: showRole,
      onFlip: () => ref
          .read(briefingDialogRoleSideProvider(roomId).notifier)
          .state = !showRole,
    );
  }
}

class RoomAgentBriefingCard extends ConsumerWidget {
  const RoomAgentBriefingCard({
    super.key,
    required this.roomId,
    required this.room,
    required this.showRole,
    this.onFlip,
  });

  final String roomId;
  final GameRoomEntity? room;
  final bool showRole;
  final VoidCallback? onFlip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rosterSize = room == null
        ? 0
        : room!.alivePlayerIds.length + room!.eliminatedPlayerIds.length;
    final counts = room?.roleCounts.isNotEmpty == true
        ? {
            for (final role in PlayerRole.values)
              role: room!.roleCounts[role.name] ?? 0
          }
        : ref.watch(briefingRoleCountsProvider(
            rosterSize > 0 ? rosterSize : room?.playerCount ?? 0));

    Widget roleFace() => ref.watch(myRoleStreamProvider(roomId)).when(
          loading: () => const Padding(
            padding: EdgeInsets.all(36),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, _) => AsyncFeedback(
            message: switch (error) {
              FormatException() => 'Your secret role data could not be read.',
              FirebaseException(code: 'permission-denied') =>
                'You do not have access to this secret role.',
              FirebaseException(code: 'unavailable' || 'deadline-exceeded') =>
                'Could not connect to load your secret role.',
              _ => 'Your secret role is unavailable.',
            },
            onRetry: () => ref.invalidate(myRoleStreamProvider(roomId)),
          ),
          data: (entry) => entry == null
              ? const Padding(
                  padding: EdgeInsets.all(36),
                  child:
                      AsyncFeedback(message: 'Your role has not arrived yet.'),
                )
              : GameRoleCard(
                  role: entry.role, mafiaTeammates: entry.mafiaTeammates),
        );

    return AgentBriefingCard(
      revealed: showRole,
      onFlip: onFlip,
      roleCard: showRole ? roleFace() : const SizedBox.shrink(),
      counts: [
        for (final role in const [
          PlayerRole.mafia,
          PlayerRole.snitch,
          PlayerRole.doctor,
          PlayerRole.detective,
          PlayerRole.civilian,
        ])
          (
            label: switch (role) {
              PlayerRole.mafia => counts[role] == 1 ? 'Mafia' : 'Mafias',
              PlayerRole.civilian => counts[role] == 1 ? 'Citizen' : 'Citizens',
              _ => role.name[0].toUpperCase() + role.name.substring(1),
            },
            count: counts[role] ?? 0,
            color: GameRoleCard.colorFor(role),
          ),
      ],
    );
  }
}
