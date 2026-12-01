// Created by Hamza Ali on 2026-11-28.
import 'package:flutter/material.dart';

import '../../../../core/widgets/design/design_components.dart';
import '../../domain/entities/game_room_entity.dart';

/// One role presentation supplies both entry and manually opened dialogs.
class GameRoleCard extends StatelessWidget {
  const GameRoleCard({
    super.key,
    required this.role,
    this.mafiaTeammates = const [],
  });

  final PlayerRole role;
  final List<MafiaTeammate> mafiaTeammates;

  static Color colorFor(PlayerRole role) => switch (role) {
        PlayerRole.mafia => AppColors.neonCrimson,
        PlayerRole.snitch => AppColors.figmaPaletteGreen,
        PlayerRole.doctor || PlayerRole.detective => AppColors.publicBlue,
        PlayerRole.civilian => AppColors.figmaYellow,
      };

  @override
  Widget build(BuildContext context) => AgentRoleCard(
        title: role == PlayerRole.civilian ? 'Citizen' : role.title,
        artwork: switch (role) {
          PlayerRole.mafia => AppAssets.mafia,
          PlayerRole.doctor => AppAssets.doctor,
          PlayerRole.detective => AppAssets.detective,
          PlayerRole.snitch => AppAssets.snitch,
          PlayerRole.civilian => AppAssets.civilian,
        },
        color: colorFor(role),
        teammates: [
          if (role == PlayerRole.snitch)
            _SnitchMafiaRoster(agents: mafiaTeammates),
        ],
        mission: switch (role) {
          PlayerRole.mafia => [
              'Agree on a target during Secret Attack.',
              'Keep your identity secret.'
            ],
          PlayerRole.doctor => [
              'Choose one agent to protect during Agent Protection.'
            ],
          PlayerRole.detective => [
              'Investigate a player’s identity during the night.'
            ],
          PlayerRole.snitch => [
              'Help the Mafia while keeping your identity hidden.'
            ],
          PlayerRole.civilian => [
              'Discuss suspicious behavior with the other agents.',
              'Vote to eliminate the Mafia during the day.'
            ],
        },
        victory: [
          role.faction == 'MAFIA'
              ? 'Help the Mafia win.'
              : 'Eliminate every Mafia agent.'
        ],
      );
}

// The roster comes from the current agent's private role document.
class _SnitchMafiaRoster extends StatelessWidget {
  const _SnitchMafiaRoster({required this.agents});

  final List<MafiaTeammate> agents;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Mafia teammates',
              style: AppTypography.uiBody.copyWith(
                  color: AppColors.neonCrimson, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          if (agents.isEmpty)
            const Text('Mafia identities are unavailable for this round.',
                style: AppTypography.uiCaption)
          else
            for (final agent in agents)
              _MafiaTeammateRow(key: ValueKey(agent.userId), agent: agent),
        ],
      );
}

class _MafiaTeammateRow extends StatelessWidget {
  const _MafiaTeammateRow({super.key, required this.agent});

  final MafiaTeammate agent;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            AgentAvatar(value: agent.avatarUrl, size: 36),
            const SizedBox(width: 8),
            Expanded(
                child: Text(agent.displayName, style: AppTypography.uiBody)),
          ],
        ),
      );
}
