// Created by Hamza Ali on 2026-11-25.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/design/design_components.dart';
import '../../domain/game_phase_timing.dart';
import 'game_floating_controls.dart';
import 'game_phase_header.dart';
import '../../domain/entities/game_room_entity.dart';
import 'room_player_tile.dart';
import 'room_role_dialog.dart';

class RoomBriefingView extends ConsumerWidget {
  const RoomBriefingView(
      {super.key,
      required this.room,
      required this.players,
      required this.currentUid,
      required this.speakers,
      required this.seconds,
      required this.onLeave,
      required this.onChat,
      required this.onRetry,
      this.unreadCount = 0});
  final GameRoomEntity room;
  final AsyncValue<List<RoomPlayerEntity>> players;
  final String? currentUid;
  final Set<String> speakers;
  final int seconds, unreadCount;
  final VoidCallback onLeave, onChat, onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me =
        players.valueOrNull?.where((p) => p.userId == currentUid).firstOrNull;
    return MafiaPage(
        scrollable: false,
        padding: const EdgeInsets.fromLTRB(30, 0, 30, 30),
        child: Column(children: [
          GamePhaseHeader(
              clockFormat: true,
              title: 'Agent Briefing',
              subtitle: 'Read your secret role and mission',
              seconds: seconds,
              gradient: AppGradients.briefing),
          const SizedBox(height: 26),
          Expanded(
              child: Stack(fit: StackFit.expand, children: [
            ExcludeSemantics(
                child: IgnorePointer(
                    child: players.when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (_, __) => AsyncFeedback(
                            message: 'Could not load agents.',
                            onRetry: onRetry),
                        data: (data) => RoomPlayersGrid(
                            players: data,
                            currentUid: currentUid,
                            slotCount: data.length,
                            inGame: true,
                            speakers: speakers)))),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppDialog.maxWidth),
                child: SingleChildScrollView(
                  child: AnimatedOpacity(
                    opacity: seconds > 1 ? 1 : 0,
                    duration: const Duration(seconds: 1),
                    child: RoomAgentBriefingCard(
                      roomId: room.roomId,
                      room: room,
                      showRole: GamePhaseTiming.showAgentRole(seconds),
                    ),
                  ),
                ),
              ),
            ),
          ])),
          GameFloatingControls(
              roomId: room.roomId,
              isAlive: me?.isAlive == true,
              onLeave: onLeave,
              onChat: onChat,
              unreadCount: unreadCount)
        ]));
  }
}
