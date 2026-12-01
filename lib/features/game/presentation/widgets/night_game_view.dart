// Created by Hamza Ali on 2026-11-25.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/design/design_components.dart';
import '../../../audio/providers/audio_providers.dart';
import '../../domain/entities/game_room_entity.dart';
import '../providers/game_providers.dart';
import '../providers/night_action_provider.dart';
import 'game_floating_controls.dart';
import 'game_phase_header.dart';
import 'phase_action_panel.dart';
import 'room_player_tile.dart';
import 'sunrise_outcomes.dart';

/// One gameplay screen, driven by the existing phase and public room streams.
class NightGameView extends ConsumerWidget {
  const NightGameView(
      {super.key,
      required this.room,
      required this.players,
      required this.role,
      required this.actions,
      required this.currentUid,
      required this.speakers,
      required this.seconds,
      required this.onLeave,
      required this.onChat,
      required this.onRetryPlayers,
      this.onAdvance,
      this.unreadCount = 0});
  final GameRoomEntity room;
  final AsyncValue<List<RoomPlayerEntity>> players;
  final AsyncValue<PlayerRoleEntity?> role;
  final AsyncValue<Map<String, String>> actions;
  final String? currentUid;
  final Set<String> speakers;
  final int seconds, unreadCount;
  final VoidCallback onLeave, onChat, onRetryPlayers;
  final VoidCallback? onAdvance;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session =
        (roomId: room.roomId, phase: room.phase, deadline: room.phaseEndTime);
    final action = ref.watch(nightActionProvider(session));
    final draft = ref.watch(nightActionDraftProvider(session));
    final sunrise = room.phase == GamePhase.dayDiscussion;
    final mafia = room.phase == GamePhase.nightMafia;
    final protection = room.phase == GamePhase.nightDoctor;
    final title = sunrise
        ? 'Sunrise Briefing'
        : mafia
            ? 'Secret Attack'
            : protection
                ? 'Agent Protection'
                : 'Investigation';
    final subtitle = sunrise
        ? 'Learn what happened during the night'
        : mafia
            ? 'Select a player to kill secretly'
            : protection
                ? 'Doctor chooses a player to save'
                : "Detective checks a player's identity";
    final color = mafia ? AppColors.neonCrimson : AppColors.publicBlue;
    final data = players.valueOrNull ?? [];
    final actor =
        data.where((player) => player.userId == currentUid).firstOrNull;
    final activeRole = mafia
        ? PlayerRole.mafia
        : protection
            ? PlayerRole.doctor
            : PlayerRole.detective;
    final canAct =
        actor?.isAlive == true && role.valueOrNull?.role == activeRole;
    final showPanel = sunrise || canAct;
    final eligible = canAct
        ? data.where((target) => canChooseNightTarget(
            phase: room.phase, role: activeRole, actor: actor, target: target))
        : const <RoomPlayerEntity>[];
    final saved = action.valueOrNull ??
        actions
            .valueOrNull?[mafia ? 'nightMafia_$currentUid' : room.phase.name];
    final canSubmit = seconds > 0 &&
        !action.isLoading &&
        actions.hasValue &&
        !actions.hasError &&
        draft != null &&
        (draft != saved || action.hasError) &&
        eligible.any((target) => target.userId == draft);
    final multipleMafia = mafia && canAct && _hasMafiaTeammate(data);
    final narration = ref.watch(currentNarrationTextProvider).valueOrNull;
    return MafiaPage(
        scrollable: false,
        padding: const EdgeInsets.fromLTRB(
            AppDialog.horizontalInset, 0, AppDialog.horizontalInset, 30),
        child: Column(children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: GamePhaseHeader(
                  title: title,
                  subtitle: subtitle,
                  seconds: seconds,
                  clockFormat: sunrise,
                  portrait: sunrise
                      ? null
                      : mafia
                          ? AppAssets.mafia
                          : protection
                              ? AppAssets.doctor
                              : AppAssets.detective,
                  gradient: sunrise
                      ? AppGradients.briefing
                      : mafia
                          ? AppGradients.secretAttack
                          : AppGradients.night,
                  onAdvance: onAdvance)),
          const SizedBox(height: 24),
          Expanded(
              child: players.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (_, __) => AsyncFeedback(
                      message: 'Could not load agents.',
                      onRetry: onRetryPlayers),
                  data: (data) => !showPanel
                      ? RoomPlayersGrid(
                          players: data,
                          currentUid: currentUid,
                          slotCount: data.length,
                          inGame: true,
                          speakers: speakers,
                        )
                      : Stack(fit: StackFit.expand, children: [
                          Align(
                            alignment: Alignment.topCenter,
                            child: SizedBox(
                              height: 140,
                              child: ExcludeSemantics(
                                child: AbsorbPointer(
                                  child: RoomPlayersGrid(
                                    players: data,
                                    currentUid: currentUid,
                                    slotCount: data.length,
                                    inGame: true,
                                    speakers: speakers,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Padding(
                              padding:
                                  const EdgeInsets.only(top: 36, bottom: 50),
                              child: PhaseActionPanel(
                                  fitContent: true,
                                  title: title,
                                  subtitle: subtitle,
                                  color: color,
                                  sunrise: sunrise,
                                  seconds: seconds,
                                  footer: sunrise
                                      ? null
                                      : Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            AppButton(
                                              text: 'Submit',
                                              icon: AppGlyph.confirm,
                                              isLoading: action.isLoading,
                                              onPressed: canSubmit
                                                  ? () => ref
                                                      .read(nightActionProvider(
                                                              session)
                                                          .notifier)
                                                      .submit(draft)
                                                  : null,
                                            ),
                                            if (action.hasError)
                                              const Padding(
                                                padding:
                                                    EdgeInsets.only(top: 10),
                                                child: Text(
                                                    'Selection could not be saved. Tap Submit to retry.',
                                                    style:
                                                        AppTypography.uiCaption,
                                                    textAlign:
                                                        TextAlign.center),
                                              )
                                            else if (!action.isLoading &&
                                                saved != null &&
                                                (draft == null ||
                                                    draft == saved))
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 10),
                                                child: Text(
                                                    'Selection submitted.',
                                                    style: AppTypography
                                                        .uiCaption
                                                        .copyWith(
                                                            color: color)),
                                              ),
                                            if (narration != null &&
                                                narration.isNotEmpty)
                                              Padding(
                                                padding: const EdgeInsets.only(
                                                    top: 10),
                                                child: Semantics(
                                                    liveRegion: true,
                                                    child: Text(narration,
                                                        textAlign:
                                                            TextAlign.center,
                                                        style: AppTypography
                                                            .uiCaption)),
                                              ),
                                          ],
                                        ),
                                  child: sunrise
                                      ? _sunrise(data)
                                      : _targets(
                                          ref,
                                          session,
                                          eligible,
                                          draft ?? saved,
                                          multipleMafia,
                                          action.isLoading,
                                          color))),
                        ]))),
          if (!showPanel && !sunrise) ...[
            if (role.hasError)
              AsyncFeedback(
                message: 'Your role could not be loaded.',
                onRetry: () =>
                    ref.invalidate(myRoleStreamProvider(room.roomId)),
              )
            else if (role.isLoading || role.valueOrNull == null)
              const Text('Waiting for your secret role…',
                  style: AppTypography.uiCaption)
            else
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                    'Wait while the ${mafia ? 'Mafia' : protection ? 'Doctor' : 'Detective'} acts.',
                    style: AppTypography.uiCaption),
              ),
          ],
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: GameFloatingControls(
                  roomId: room.roomId,
                  isAlive: actor?.isAlive == true,
                  ghostVoice: room.status == GameRoomStatus.inGame &&
                      actor?.canSpeakInGhostVoice == true,
                  onLeave: onLeave,
                  onChat: onChat,
                  unreadCount: unreadCount))
        ]));
  }

  bool _hasMafiaTeammate(List<RoomPlayerEntity> players) {
    final alive = {
      for (final player in players)
        if (player.isAlive && player.userId != currentUid) player.userId,
    };
    final roster = role.valueOrNull?.mafiaTeammates ?? const [];
    if (roster.isNotEmpty) {
      return roster.any((agent) => alive.contains(agent.userId));
    }

    // Older private role records only have the match's initial Mafia count.
    if (room.eliminatedPlayerIds.isEmpty &&
        (room.roleCounts[PlayerRole.mafia.name] ?? 1) > 1) {
      return true;
    }
    return (actions.valueOrNull ?? const <String, String>{}).keys.any((key) =>
        key.startsWith('nightMafia_') &&
        alive.contains(key.substring('nightMafia_'.length)));
  }

  Widget _targets(
      WidgetRef ref,
      NightActionSession session,
      Iterable<RoomPlayerEntity> eligible,
      String? selected,
      bool multipleMafia,
      bool submitting,
      Color color) {
    if (eligible.isEmpty) {
      return const Text('There are no eligible targets.',
          style: AppTypography.uiBody);
    }
    return actions.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (_, __) => AsyncFeedback(
        message: 'Selections could not be loaded.',
        onRetry: () => ref.invalidate(roomActionsStreamProvider(room.roomId)),
      ),
      data: (actions) {
        // Teammates' selections get a marker. Only your choice gets a ring.
        final teammates = multipleMafia
            ? actions.entries
                .where((entry) =>
                    entry.key.startsWith('nightMafia_') &&
                    entry.key != 'nightMafia_$currentUid')
                .map((entry) => entry.value)
                .toSet()
            : const <String>{};
        return Column(mainAxisSize: MainAxisSize.min, children: [
          LayoutBuilder(builder: (context, size) {
            final columns = size.maxWidth < 200 ? 1 : 2;
            final compact = size.maxWidth < 300 || eligible.length > 6;
            final width = (size.maxWidth - (columns - 1) * 10) / columns;
            return Wrap(spacing: 10, runSpacing: 10, children: [
              for (final target in eligible)
                SizedBox(
                  width: width,
                  child: AgentChip(
                    key: ValueKey('target_${target.userId}'),
                    name: target.displayName,
                    avatar: target.avatarUrl,
                    avatarSize: compact ? 44 : 54,
                    fontSize: compact ? 14 : 16,
                    minimumHeight: compact ? 44 : 56,
                    color: color,
                    borderGradient: AppGradients.rimLight,
                    selected: selected == target.userId,
                    marker: selected == target.userId ||
                            teammates.contains(target.userId)
                        ? NightActionTargetMarker(
                            phase: room.phase, color: color)
                        : null,
                    enabled: !submitting && seconds > 0,
                    onTap: () => ref
                        .read(nightActionDraftProvider(session).notifier)
                        .state = target.userId,
                  ),
                ),
            ]);
          }),
          if (multipleMafia)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Text(
                  'All Mafia must select the same player or the attack will fail.',
                  style: AppTypography.uiCaption.copyWith(color: color),
                  textAlign: TextAlign.center),
            ),
        ]);
      },
    );
  }

  Widget _sunrise(List<RoomPlayerEntity> data) {
    final summary = room.nightFacts?['summary'];
    final outcomes = sunriseOutcomes(summary, data, facts: room.nightFacts);
    if (outcomes.isEmpty) {
      var text = summary ?? 'No night results were reported.';
      final byId = {
        for (final player in data) player.userId: player.displayName
      };
      final ids = byId.keys.toList()
        ..sort((a, b) => b.length.compareTo(a.length));
      if (ids.isNotEmpty) {
        text = text.replaceAllMapped(RegExp(ids.map(RegExp.escape).join('|')),
            (match) => byId[match.group(0)]!);
      }
      return Text(text,
          style: AppTypography.uiBody, textAlign: TextAlign.center);
    }
    return Column(mainAxisSize: MainAxisSize.min, children: [
      for (final outcome in outcomes)
        Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SunriseOutcomeCard(outcome: outcome))
    ]);
  }
}

/// Role-specific target badge shared by the action panel and its preview.
class NightActionTargetMarker extends StatelessWidget {
  const NightActionTargetMarker({
    super.key,
    required this.phase,
    required this.color,
  });

  final GamePhase phase;
  final Color color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Icon(
            switch (phase) {
              GamePhase.nightMafia => Icons.colorize,
              GamePhase.nightDoctor => Icons.monitor_heart_outlined,
              _ => Icons.search,
            },
            color: phase == GamePhase.nightMafia
                ? AppColors.figmaWhite
                : const Color(0xFF193251),
            size: 16,
          ),
        ),
      );
}
