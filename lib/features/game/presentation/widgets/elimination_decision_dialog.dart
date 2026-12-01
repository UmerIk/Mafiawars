// Created by Hamza Ali on 2026-11-30.
import 'package:flutter/material.dart';

import '../../../../core/widgets/design/design_components.dart';
import '../../domain/entities/game_room_entity.dart';
import 'player_state_avatar.dart';

/// Every client displays the same published decision during the room countdown.
class EliminationDecisionDialog extends StatelessWidget {
  const EliminationDecisionDialog({
    super.key,
    required this.decision,
    required this.players,
  });

  final VoteElimination decision;
  final List<RoomPlayerEntity> players;

  @override
  Widget build(BuildContext context) {
    final byId = {for (final player in players) player.userId: player};
    final eliminated = byId[decision.playerId];
    final voteCount = decision.voterIds.length;

    return AppDialog(
      child: AppSurface(
        radius: 20,
        gradient: AppGradients.phasePanel,
        borderGradient: const LinearGradient(
          colors: [AppColors.figmaYellow, AppColors.figmaYellow],
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 573),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('Final Decision',
                    textAlign: TextAlign.center, style: AppTypography.uiTitle),
                const SizedBox(height: 40),
                if (eliminated != null)
                  PlayerStateAvatar(
                    // The room result can arrive before the player update.
                    player: eliminated.copyWith(
                        isAlive: false, eliminationType: 'eliminated'),
                    size: 100,
                  )
                else
                  const AgentAvatar(size: 100),
                const SizedBox(height: 8),
                Text(eliminated?.displayName ?? 'Eliminated Agent',
                    textAlign: TextAlign.center,
                    style: AppTypography.uiTitle
                        .copyWith(fontSize: 20, color: AppColors.neonCrimson)),
                const SizedBox(height: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 240),
                  child: Text(
                    'Has been eliminated due to $voteCount '
                    '${voteCount == 1 ? 'vote' : 'votes'} against them',
                    textAlign: TextAlign.center,
                    style: AppTypography.uiBody,
                  ),
                ),
                const SizedBox(height: 40),
                Text('Voters against them',
                    style: AppTypography.uiBody.copyWith(
                        color: AppColors.figmaPink,
                        fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 10,
                  children: [
                    for (final id in decision.voterIds)
                      _DecisionVoter(key: ValueKey(id), player: byId[id]),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DecisionVoter extends StatelessWidget {
  const _DecisionVoter({super.key, required this.player});

  final RoomPlayerEntity? player;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 54,
        child: Column(
          children: [
            AgentAvatar(value: player?.avatarUrl ?? '', size: 48),
            const SizedBox(height: 3),
            Text(player?.displayName ?? 'Agent',
                textAlign: TextAlign.center,
                style: AppTypography.uiCaption.copyWith(fontSize: 10)),
          ],
        ),
      );
}
