// Created by Hamza Ali on 2026-11-28.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
// Optional on Flutter versions without the Widget Previewer.
// ignore: uri_does_not_exist
import 'package:flutter/widget_previews.dart';

import '../../../../core/widgets/design/design_components.dart';
import '../../../audio/providers/audio_providers.dart';
import '../../../lobby/presentation/room_invite_join.dart';
import '../../../social/presentation/widgets/user_profile_dialog.dart';
import '../../domain/entities/chat_message_entity.dart';
import '../../domain/entities/game_room_entity.dart';
import 'elimination_decision_dialog.dart';
import 'game_chat_drawer.dart';
import 'game_floating_controls.dart';
import 'game_results_view.dart';
import 'game_role_card.dart';
import 'night_game_view.dart';
import 'phase_action_panel.dart';
import 'room_lobby_view.dart';
import 'sunrise_outcomes.dart';

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars Citizen card', size: Size(400, 490))
Widget previewCitizenCard() => const Material(
      color: Color(0xFF2D2036),
      child: Center(child: GameRoleCard(role: PlayerRole.civilian)),
    );

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars Snitch card', size: Size(400, 620))
Widget previewSnitchCard() => const Material(
      color: Color(0xFF2D2036),
      child: SingleChildScrollView(
        child: GameRoleCard(role: PlayerRole.snitch, mafiaTeammates: [
          MafiaTeammate(
              userId: 'preview-mafia-1',
              displayName: 'PandaRed',
              avatarUrl: 'avatar_7'),
          MafiaTeammate(
              userId: 'preview-mafia-2',
              displayName: 'Rayven',
              avatarUrl: 'avatar_11'),
        ]),
      ),
    );

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars game chat bubbles', size: Size(440, 270))
Widget previewGameChat() => Material(
      color: const Color(0xFF2D2036),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(children: [
          AppSegmentedControl(
            labels: const ['Public', 'Mafia', 'Ghost'],
            icons: const [AppGlyph.globe, AppGlyph.agent, AppGlyph.ghost],
            selectedIndex: 0,
            onSelected: (_) {},
          ),
          const SizedBox(height: 16),
          GameChatMessageRow(
            message: ChatMessageEntity(
              id: 'preview',
              senderId: 'preview-agent',
              senderDisplayName: 'AgentX',
              senderAvatarUrl: AppAssets.avatarId(10),
              message: 'I think we should compare notes.',
              timestamp: DateTime(2026, 11, 28),
            ),
            own: false,
            channel: 'public',
          ),
        ]),
      ),
    );

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars Sunrise outcomes', size: Size(400, 350))
Widget previewSunriseOutcomes() => Material(
      color: const Color(0xFF271835),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            for (final outcome in sunriseOutcomes(null, const [], facts: const {
              'mafia': 'blocked',
              'doctor': 'saved',
              'detective': 'correct',
            }))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SunriseOutcomeCard(outcome: outcome),
              ),
          ],
        ),
      ),
    );

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars Agent Briefing team breakdown', size: Size(344, 500))
Widget previewAgentBriefingTeam() => const Material(
      child: AgentBriefingTeamFace(counts: [
        (label: 'Mafias', count: 2, color: AppColors.neonCrimson),
        (label: 'Snitch', count: 1, color: AppColors.figmaPaletteGreen),
        (label: 'Doctor', count: 1, color: AppColors.publicBlue),
        (label: 'Detective', count: 1, color: AppColors.publicBlue),
        (label: 'Citizens', count: 4, color: AppColors.figmaYellow),
      ]),
    );

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars Civilians win', size: Size(440, 650))
Widget previewCivilianVictory() => _previewGameResults('TOWN');

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars Mafia win', size: Size(440, 650))
Widget previewMafiaVictory() => _previewGameResults('MAFIA');

Widget _previewGameResults(String winningFaction) {
  final date = DateTime(2026, 11, 28);
  return GameResultsView(
    room: GameRoomEntity(
      roomId: 'preview',
      code: 'PREVIE',
      hostId: 'agent-one',
      status: GameRoomStatus.completed,
      phase: GamePhase.gameOver,
      createdAt: date,
      winningFaction: winningFaction,
      revealedRoles: const {'agent-one': 'doctor', 'agent-two': 'mafia'},
    ),
    players: AsyncData([
      RoomPlayerEntity(
          userId: 'agent-one',
          displayName: 'AgentX',
          avatarUrl: AppAssets.avatarId(10),
          slotIndex: 0,
          joinedAt: date),
      RoomPlayerEntity(
          userId: 'agent-two',
          displayName: 'Raven',
          avatarUrl: AppAssets.avatarId(2),
          slotIndex: 1,
          joinedAt: date,
          isAlive: false,
          eliminationType: 'disconnected'),
    ]),
    onExit: () {},
    onRetry: () {},
  );
}

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars Admin Lobby', size: Size(440, 956))
Widget previewAdminLobby() => _previewLobby(currentUid: 'agent-0');

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars Agent Lobby', size: Size(440, 956))
Widget previewAgentLobby() => _previewLobby(currentUid: 'agent-1');

Widget _previewLobby({required String currentUid}) {
  final date = DateTime(2026, 11, 30);
  final players = [
    for (final (index, name, avatar) in const [
      (0, 'Agent47', 'avatar_16'),
      (1, 'Sci-dude', 'avatar_12'),
      (2, 'Rayven', 'avatar_11'),
      (3, 'PandaRed', 'avatar_7'),
      (4, 'itsyobro', 'avatar_13'),
    ])
      RoomPlayerEntity(
        userId: 'agent-$index',
        displayName: name,
        avatarUrl: avatar,
        slotIndex: index,
        isHost: index == 0,
        isReady: currentUid == 'agent-0' || (index != 1 && index != 4),
        joinedAt: date,
      ),
  ];
  return ProviderScope(
    overrides: [
      // Both speaker states can be previewed without starting audio plugins.
      appAudioOutputProvider.overrideWith(
          (ref) => AppAudioOutputController((_) async {}, (_) async {})),
      isAudioConnectedProvider.overrideWith((ref) => Stream.value(true)),
      isMicMutedProvider.overrideWith((ref) => Stream.value(false)),
    ],
    child: RoomLobbyView(
      room: GameRoomEntity(
        roomId: 'preview',
        code: '2QR13T',
        hostId: 'agent-0',
        createdAt: date,
      ),
      players: AsyncData(players),
      currentUid: currentUid,
      action: const AsyncData(null),
      onLeave: () {},
      onCopy: () {},
      onInvite: () {},
      onChat: () {},
      onStart: () {},
      onMarkReady: () {},
      onRetry: () {},
      onPlayerTap: (_) {},
    ),
  );
}

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars Elimination Decision', size: Size(440, 760))
Widget previewEliminationDecision() {
  final players = [
    for (final (id, name, avatar) in const [
      ('eliminated', 'Cypork', 'avatar_3'),
      ('first', 'AgentX', 'avatar_10'),
      ('second', 'Friday13', 'avatar_4'),
      ('third', 'PandaRed', 'avatar_7'),
      ('fourth', 'Rayven', 'avatar_11'),
      ('fifth', 'Sci-dude', 'avatar_12'),
    ])
      RoomPlayerEntity(
        userId: id,
        displayName: name,
        avatarUrl: avatar,
        slotIndex: 0,
        joinedAt: DateTime(2026, 11, 30),
      ),
  ];
  return Scaffold(
    backgroundColor: AppColors.figmaTextFieldBg,
    body: EliminationDecisionDialog(
      decision: const VoteElimination(
        playerId: 'eliminated',
        voterIds: ['first', 'second', 'third', 'fourth', 'fifth'],
      ),
      players: players,
    ),
  );
}

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars gameplay controls', size: Size(440, 140))
Widget previewGameplayControls() => ProviderScope(
      overrides: [
        isAudioConnectedProvider.overrideWith((ref) => Stream.value(true)),
        appAudioOutputProvider.overrideWith(
            (ref) => AppAudioOutputController((_) async {}, (_) async {})),
      ],
      child: Material(
        color: AppColors.figmaTextFieldBg,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: GameFloatingControls(
            roomId: 'preview',
            isAlive: true,
            onLeave: () {},
            onChat: () {},
          ),
        ),
      ),
    );

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars switch match confirmation', size: Size(440, 320))
Widget previewRoomSwitchConfirmation() => Scaffold(
      body: Center(
        child: Builder(
          builder: (context) => AppButton(
            text: 'Open confirmation',
            onPressed: () => showRoomSwitchConfirmation(context),
          ),
        ),
      ),
    );

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars profile statistics', size: Size(440, 520))
Widget previewProfileStats() => const Material(
      color: AppColors.figmaTextFieldBg,
      child: Center(
        child: UserProfileDialog(
          displayName: 'Agent47',
          avatarUrl: 'avatar_16',
          gamesPlayed: 12,
          winAsMafia: 3,
          winAsCitizen: 4,
          winRatio: '58%',
        ),
      ),
    );

// ignore: undefined_annotation
@Preview(name: 'Mafia Wars Ghost voice controls', size: Size(400, 120))
Widget previewGhostVoiceControls() => ProviderScope(
      overrides: [
        isGhostAudioConnectedProvider('preview').overrideWith(
          (ref) => Stream.value(true),
        ),
        isGhostMicMutedProvider('preview').overrideWith(
          (ref) => Stream.value(false),
        ),
      ],
      child: Material(
        color: const Color(0xFF2D2036),
        child: Center(
          child: GameFloatingControls(
            roomId: 'preview',
            isAlive: false,
            ghostVoice: true,
            onLeave: () {},
            onChat: () {},
          ),
        ),
      ),
    );

// ignore: undefined_annotation
@Preview(name: 'Action Single Mafia', size: Size(440, 620))
Widget previewSingleMafiaAction() => _previewNightAction(GamePhase.nightMafia);

// ignore: undefined_annotation
@Preview(name: 'Action Multiple Mafia', size: Size(440, 620))
Widget previewMultipleMafiaAction() =>
    _previewNightAction(GamePhase.nightMafia, multiple: true);

// ignore: undefined_annotation
@Preview(name: 'Action Doctor', size: Size(440, 620))
Widget previewDoctorAction() => _previewNightAction(GamePhase.nightDoctor);

// ignore: undefined_annotation
@Preview(name: 'Action Detective', size: Size(440, 620))
Widget previewDetectiveAction() =>
    _previewNightAction(GamePhase.nightDetective);

Widget _previewNightAction(GamePhase phase, {bool multiple = false}) {
  final (title, subtitle, color) = switch (phase) {
    GamePhase.nightMafia => (
        'Secret Attack',
        'Select a player to kill secretly',
        AppColors.neonCrimson
      ),
    GamePhase.nightDoctor => (
        'Agent Protection',
        'Doctor chooses a player to save',
        AppColors.publicBlue
      ),
    _ => (
        'Investigation',
        "Detective checks a player's identity",
        AppColors.publicBlue
      ),
  };
  const names = [
    'Agent47',
    'Rayven',
    'Sci-dude',
    'PandaRed',
    'Cypork',
    'Faceless'
  ];
  return Material(
    color: const Color(0xFF2D2036),
    child: PhaseActionPanel(
      fitContent: true,
      title: title,
      subtitle: subtitle,
      color: color,
      seconds: multiple ? 45 : 30,
      footer:
          AppButton(text: 'Submit', icon: AppGlyph.confirm, onPressed: () {}),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        LayoutBuilder(
            builder: (context, size) =>
                Wrap(spacing: 10, runSpacing: 10, children: [
                  for (final (index, name) in names.indexed)
                    SizedBox(
                      width: (size.maxWidth - 10) / 2,
                      child: AgentChip(
                        key: ValueKey(name),
                        name: name,
                        avatar: 'avatar_${index + 7}',
                        avatarSize: 54,
                        fontSize: 16,
                        minimumHeight: 56,
                        color: color,
                        borderGradient: AppGradients.rimLight,
                        selected: index == 2,
                        marker: index == 2 || (multiple && index == 3)
                            ? NightActionTargetMarker(
                                phase: phase, color: color)
                            : null,
                      ),
                    ),
                ])),
        if (multiple)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Text(
                'All Mafia must select the same player or the attack will fail.',
                style: AppTypography.uiCaption.copyWith(color: color),
                textAlign: TextAlign.center),
          ),
      ]),
    ),
  );
}
