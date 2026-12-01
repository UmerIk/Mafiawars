// Created by Hamza Ali on 2026-11-28.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/design/design_components.dart';
import '../../domain/entities/game_room_entity.dart';
import 'game_role_card.dart';
import 'player_role_glyph.dart';

typedef _ResultAgent = ({RoomPlayerEntity player, PlayerRole? role});

/// Displays the winner and public role reveals published by the room.
class GameResultsView extends StatelessWidget {
  const GameResultsView({
    super.key,
    required this.room,
    required this.players,
    required this.onExit,
    required this.onRetry,
    this.returningToLobby = false,
    this.lobbyError,
  });

  final GameRoomEntity room;
  final AsyncValue<List<RoomPlayerEntity>> players;
  final VoidCallback onExit, onRetry;
  final bool returningToLobby;
  final String? lobbyError;

  @override
  Widget build(BuildContext context) {
    final winner = switch (room.winningFaction) {
      'MAFIA' => 'MAFIA',
      'TOWN' => 'CIVILIANS',
      _ => null,
    };
    final heading = AppTypography.uiTitle.copyWith(
      fontFamily: 'Cinzel',
      height: 1,
    );

    // The shared page applies the system inset and scrolls the entire result.
    return MafiaPage(
      backgroundOverlay: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xD9211530), Color(0xF2140F19)],
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            label: winner == null ? 'Match complete' : '$winner won',
            excludeSemantics: true,
            child: Column(
              children: [
                if (winner != null)
                  Text(winner,
                      textAlign: TextAlign.center,
                      style: heading.copyWith(
                        fontSize: winner == 'MAFIA' ? 64 : 48,
                        color: winner == 'MAFIA'
                            ? AppColors.neonCrimson
                            : AppColors.figmaYellow,
                      )),
                Text(winner == null ? 'MATCH COMPLETE' : 'WON',
                    textAlign: TextAlign.center,
                    style: heading.copyWith(fontSize: 44)),
              ],
            ),
          ),
          const SizedBox(height: 20),
          players.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => AsyncFeedback(
                message: 'Could not load agents.', onRetry: onRetry),
            data: _buildTeams,
          ),
          if (lobbyError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(lobbyError!,
                  textAlign: TextAlign.center, style: AppTypography.uiCaption),
            ),
          AppButton(
            text: 'Back To Lobby',
            isFullWidth: true,
            isLoading: returningToLobby,
            onPressed: returningToLobby ? null : onExit,
          ),
        ],
      ),
    );
  }

  Widget _buildTeams(List<RoomPlayerEntity> roster) {
    final teams = <String?, List<_ResultAgent>>{
      'MAFIA': [],
      'TOWN': [],
      null: [],
    };
    // Group in one pass, using the same faction mapping as the game rules.
    for (final player in roster) {
      final role = room.revealedRoleFor(player.userId);
      teams[role?.faction]!.add((player: player, role: role));
    }
    final factions = room.winningFaction == 'MAFIA'
        ? const ['MAFIA', 'TOWN', null]
        : const ['TOWN', 'MAFIA', null];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final faction in factions)
          if (teams[faction]!.isNotEmpty)
            _ResultsTeam(
              title: switch (faction) {
                'MAFIA' => 'Team Mafia',
                'TOWN' => 'Team Civilians',
                _ => 'Roles unavailable',
              },
              agents: teams[faction]!,
            ),
      ],
    );
  }
}

class _ResultsTeam extends StatelessWidget {
  const _ResultsTeam({required this.title, required this.agents});

  final String title;
  final List<_ResultAgent> agents;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title,
                textAlign: TextAlign.center, style: AppTypography.uiBody),
            const SizedBox(height: 8),
            LayoutBuilder(builder: (context, constraints) {
              // Cards grow with text and keep the Figma three-column layout
              // where names and role labels have room to wrap.
              final columns = constraints.maxWidth <
                      MediaQuery.textScalerOf(context).scale(12) * 20
                  ? 2
                  : 3;
              final width =
                  (constraints.maxWidth - (columns - 1) * 10) / columns;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final agent in agents)
                    _GameResultCard(
                      key: ValueKey(agent.player.userId),
                      agent: agent,
                      width: width,
                    ),
                ],
              );
            }),
          ],
        ),
      );
}

class _GameResultCard extends StatelessWidget {
  const _GameResultCard({super.key, required this.agent, required this.width});

  final _ResultAgent agent;
  final double width;

  @override
  Widget build(BuildContext context) {
    final (:player, :role) = agent;
    final color =
        role == null ? AppColors.figmaWhite : GameRoleCard.colorFor(role);
    final size = (width - 24).clamp(24.0, 88.0);
    final glyph = role?.glyph;

    return SizedBox(
      width: width,
      child: AppSurface(
        radius: 16,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 14),
        gradient: AppGradients.phasePanel,
        borderGradient: LinearGradient(colors: [color, color.withAlpha(100)]),
        child: Column(
          children: [
            Stack(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: color.withAlpha(120)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: AgentAvatar(value: player.avatarUrl, size: size),
                  ),
                ),
                if (role != null)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: CircleAvatar(
                      radius: 10,
                      backgroundColor: AppColors.figmaWhite,
                      child: glyph == null
                          ? Icon(Icons.medical_services_outlined,
                              size: 12, color: color)
                          : AppIcon(glyph, size: 12, color: color),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(player.displayName,
                textAlign: TextAlign.center,
                style: AppTypography.uiBody
                    .copyWith(fontSize: 14, fontWeight: FontWeight.w700)),
            Text(
              switch (role) {
                PlayerRole.civilian => 'Civilian',
                null => 'Role unavailable',
                _ => role.name[0].toUpperCase() + role.name.substring(1),
              },
              textAlign: TextAlign.center,
              style: AppTypography.uiCaption.copyWith(color: color),
            ),
            if (player.eliminationType == 'disconnected')
              const Text('Disconnected',
                  textAlign: TextAlign.center, style: AppTypography.uiCaption),
          ],
        ),
      ),
    );
  }
}
