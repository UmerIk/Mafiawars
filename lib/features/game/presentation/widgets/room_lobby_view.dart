// Created by Hamza Ali on 2026-11-25.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/design/design_components.dart';
import '../../domain/entities/game_room_entity.dart';
import '../../domain/room_access_error.dart';
import 'game_floating_controls.dart';
import 'room_player_tile.dart';

class RoomLobbyView extends StatelessWidget {
  const RoomLobbyView(
      {super.key,
      required this.room,
      required this.players,
      required this.currentUid,
      required this.action,
      required this.onLeave,
      required this.onCopy,
      required this.onInvite,
      required this.onChat,
      required this.onStart,
      required this.onMarkReady,
      required this.onRetry,
      required this.onPlayerTap,
      this.unreadCount = 0});
  final GameRoomEntity room;
  final AsyncValue<List<RoomPlayerEntity>> players;
  final String? currentUid;
  final AsyncValue<void> action;
  final VoidCallback onLeave,
      onCopy,
      onInvite,
      onChat,
      onStart,
      onMarkReady,
      onRetry;
  final ValueChanged<RoomPlayerEntity> onPlayerTap;
  final int unreadCount;
  @override
  Widget build(BuildContext context) {
    final data = players.valueOrNull ?? [];
    final narrow = MediaQuery.sizeOf(context).width < 380;
    final isHost = room.hostId == currentUid;
    final currentPlayer =
        data.where((player) => player.userId == currentUid).firstOrNull;
    final canUpdate = players.hasValue &&
        !players.hasError &&
        !players.isLoading &&
        !action.isLoading;
    final hasMinimum = data.length >= GameRoomEntity.minimumPlayers;
    final guestsReady = room.allGuestsReady(data);
    return MafiaPage(
        scrollable: false,
        padding: const EdgeInsets.fromLTRB(30, 0, 30, 16),
        child: Column(children: [
          RoomCodePanel(
              code: room.code,
              count: data.length,
              capacity: room.maxPlayers,
              onCopy: onCopy),
          const SizedBox(height: 10),
          Row(children: [
            AppIconButton(
                icon: AppGlyph.back, label: 'Leave room', onPressed: onLeave),
            const SizedBox(width: 10),
            Expanded(
                child: AppButton(
                    text: narrow ? 'Invite' : 'Invite Friends',
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    variant: AppButtonVariant.secondary,
                    icon: AppGlyph.invite,
                    onPressed: onInvite)),
            const SizedBox(width: 10),
            AppIconButton(
                icon: AppGlyph.chat,
                label:
                    'Game chat${unreadCount > 0 ? ', $unreadCount unread' : ''}',
                onPressed: onChat,
                child: Badge(
                    isLabelVisible: unreadCount > 0,
                    label: Text('$unreadCount'),
                    child: const AppIcon(AppGlyph.chat,
                        color: AppColors.figmaWhite, size: 30)))
          ]),
          const SizedBox(height: 20),
          Expanded(
              child: players.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, __) => AsyncFeedback(
                      message: 'Could not load the room agents.',
                      onRetry: onRetry),
                  data: (data) => RoomPlayersGrid(
                      players: data,
                      currentUid: currentUid,
                      slotCount: room.maxPlayers,
                      onPlayerTap: onPlayerTap))),
          if (action.hasError)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                switch (action.error) {
                  RoomAccessError(:final message) => message,
                  FirebaseException(code: 'permission-denied') =>
                    'You do not have permission to update this room.',
                  FirebaseException(
                    code: 'unavailable' || 'deadline-exceeded'
                  ) =>
                    'Could not connect to the room. Please try again.',
                  _ => 'Could not update the room. Please try again.',
                },
                textAlign: TextAlign.center,
                style: AppTypography.uiCaption,
              ),
            ),
          if (isHost && players.hasValue && (!hasMinimum || !guestsReady))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                !hasMinimum
                    ? 'At least ${GameRoomEntity.minimumPlayers} agents are needed to start.'
                    : 'Waiting for all agents to mark ready.',
                textAlign: TextAlign.center,
                style: AppTypography.uiCaption,
              ),
            ),
          const SizedBox(height: 12),
          RoomVoiceToolbar(
            roomId: room.roomId,
            canUseMicrophone: currentPlayer != null,
            widthUnits: narrow ? 5 : 4,
            horizontalPadding: narrow ? 14 : 22,
            iconColor: AppColors.figmaPink,
            controls: (size, microphone, speaker) => [
              microphone,
              const SizedBox(width: 8),
              speaker,
              const SizedBox(width: 10),
              Expanded(
                child: isHost
                    ? AppButton(
                        text: 'Start Game',
                        height: size,
                        isFullWidth: true,
                        isLoading: action.isLoading,
                        onPressed: canUpdate && hasMinimum && guestsReady
                            ? onStart
                            : null,
                      )
                    : AppButton(
                        text: currentPlayer?.isReady == true
                            ? 'Ready'
                            : 'Mark As Ready',
                        height: size,
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        isFullWidth: true,
                        isLoading: action.isLoading,
                        variant: AppButtonVariant.outlined,
                        fontSize: narrow ? 12 : 16,
                        leading: const AppIcon(AppGlyph.confirm,
                            size: 16, color: AppColors.figmaPink),
                        onPressed: canUpdate && currentPlayer?.isReady == false
                            ? onMarkReady
                            : null,
                      ),
              ),
            ],
          ),
        ]));
  }
}

class RoomCodePanel extends StatelessWidget {
  const RoomCodePanel(
      {super.key,
      required this.code,
      required this.count,
      required this.capacity,
      required this.onCopy});
  final String code;
  final int count, capacity;
  final VoidCallback onCopy;
  @override
  Widget build(BuildContext context) => AppSurface(
      radius: 20,
      borderWidth: 0,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
      child: Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Room Code',
              style: AppTypography.uiCaption
                  .copyWith(fontSize: 10, color: AppColors.figmaPink)),
          FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(code,
                  style: AppTypography.uiTitle
                      .copyWith(fontSize: 30, color: AppColors.neonCrimson)))
        ])),
        IconButton(
            tooltip: 'Copy room code',
            onPressed: onCopy,
            icon: const AppIcon(AppGlyph.copy, color: AppColors.figmaWhite)),
        Container(
            height: 36,
            width: 1,
            margin: const EdgeInsets.symmetric(horizontal: 14),
            color: AppColors.figmaPurple),
        Column(children: [
          Text('$count/$capacity',
              style: AppTypography.uiBody.copyWith(
                  fontWeight: FontWeight.w700, color: AppColors.figmaPink)),
          Text('Agents',
              style: AppTypography.uiCaption
                  .copyWith(fontSize: 10, color: AppColors.figmaPink))
        ])
      ]));
}
