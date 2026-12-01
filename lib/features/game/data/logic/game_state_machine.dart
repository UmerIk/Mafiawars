import 'package:flutter/foundation.dart';
import '../../domain/entities/game_room_entity.dart';
import '../../domain/game_phase_timing.dart';

class GamePhaseResult {
  final GamePhase nextPhase;
  final Duration phaseDuration;
  final List<String> alivePlayerIds;
  final List<String> eliminatedPlayerIds;
  final String? winningFaction;
  final Map<String, String>? nightFacts;
  final VoteElimination? voteElimination;

  const GamePhaseResult({
    required this.nextPhase,
    required this.phaseDuration,
    required this.alivePlayerIds,
    required this.eliminatedPlayerIds,
    this.winningFaction,
    this.nightFacts,
    this.voteElimination,
  });
}

class GameStateMachine {
  static const Duration nightPhaseDuration = GamePhaseTiming.nightAction;
  static const Duration dayDiscussionDuration = GamePhaseTiming.discussion;
  static const Duration dayVotingDuration = Duration(seconds: 45);

  static String? checkVictory({
    required Map<String, PlayerRole> playerRoles,
    required List<String> alivePlayerIds,
  }) {
    var mafiaCount = 0;
    var doctorCount = 0;
    var townCount = 0;

    // The Snitch shares the Mafia outcome but does not count toward parity
    // or the rules for the last few Mafia and Town players.
    for (final uid in alivePlayerIds) {
      switch (playerRoles[uid] ?? PlayerRole.civilian) {
        case PlayerRole.mafia:
          mafiaCount++;
          break;
        case PlayerRole.snitch:
          break;
        case PlayerRole.doctor:
          doctorCount++;
          townCount++;
          break;
        case PlayerRole.detective:
        case PlayerRole.civilian:
          townCount++;
          break;
      }
    }

    final totalAlive = mafiaCount + townCount;

    if (mafiaCount == 0) {
      return 'TOWN';
    }

    // 2 players left: 1 Doctor + 1 Mafia -> Mafia wins
    if (totalAlive == 2 && mafiaCount == 1 && doctorCount == 1) {
      debugPrint('[GameStateMachine] Victory: MAFIA wins (2 players left: 1 Doctor + 1 Mafia)');
      return 'MAFIA';
    }

    // 3 players left: If Doctor is ALIVE (doctorCount == 1), game CONTINUES so Doctor can save target
    if (totalAlive == 3 && mafiaCount == 1 && doctorCount == 1) {
      debugPrint('[GameStateMachine] 3 players left (1 Mafia + 1 Doctor + 1 Town): Doctor is alive, game CONTINUES.');
      return null;
    }

    // 3 players left: If Doctor is DEAD (doctorCount == 0) -> Mafia wins
    if (totalAlive == 3 && mafiaCount == 1 && doctorCount == 0) {
      debugPrint('[GameStateMachine] Victory: MAFIA wins (3 players left: 1 Mafia + 2 Town, Doctor is dead)');
      return 'MAFIA';
    }

    if (mafiaCount >= townCount) {
      return 'MAFIA';
    }

    return null;
  }

  static GamePhaseResult advancePhase({
    required GamePhase currentPhase,
    required Map<String, PlayerRole> playerRoles,
    required List<String> currentAliveIds,
    required List<String> currentEliminatedIds,
    required Map<String, String> phaseActions, // actorId/key -> targetId
    required Map<String, String> dayVotes,     // voterId -> targetId
  }) {
    debugPrint('🛡️ [GameStateMachine] advancePhase called. currentPhase: ${currentPhase.name}, alive: $currentAliveIds, actions: $phaseActions, votes: $dayVotes');

    List<String> newAlive = List<String>.from(currentAliveIds);
    List<String> newEliminated = List<String>.from(currentEliminatedIds);

    switch (currentPhase) {
      case GamePhase.lobby:
        return GamePhaseResult(
          nextPhase: GamePhase.nightMafia,
          phaseDuration: nightPhaseDuration,
          alivePlayerIds: newAlive,
          eliminatedPlayerIds: newEliminated,
        );

      case GamePhase.nightMafia:
        return GamePhaseResult(
          nextPhase: GamePhase.nightDoctor,
          phaseDuration: nightPhaseDuration,
          alivePlayerIds: newAlive,
          eliminatedPlayerIds: newEliminated,
        );

      case GamePhase.nightDoctor:
        return GamePhaseResult(
          nextPhase: GamePhase.nightDetective,
          phaseDuration: nightPhaseDuration,
          alivePlayerIds: newAlive,
          eliminatedPlayerIds: newEliminated,
        );

      case GamePhase.nightDetective:
        // Collect all Mafia votes to verify consensus
        final mafiaVotes = <String>{};
        phaseActions.forEach((key, target) {
          if (key.startsWith('nightMafia') && target.isNotEmpty) {
            mafiaVotes.add(target);
          }
        });

        String? mafiaKillTarget;
        if (mafiaVotes.length == 1) {
          mafiaKillTarget = mafiaVotes.first;
        } else if (phaseActions.containsKey('nightMafia') && phaseActions['nightMafia']!.isNotEmpty) {
          mafiaKillTarget = phaseActions['nightMafia'];
        }

        final doctorSaveTarget = phaseActions['nightDoctor'];
        final detectiveTarget = phaseActions['nightDetective'];

        // A departed target is already out of play. Never report a second death.
        final attacked = mafiaKillTarget != null && newAlive.contains(mafiaKillTarget);
        final saved = attacked && mafiaKillTarget == doctorSaveTarget;
        final victim = attacked && !saved ? mafiaKillTarget : null;
        if (victim != null) {
          newAlive.remove(victim);
          newEliminated.add(victim);
        }

        final detectiveActed = detectiveTarget != null && currentAliveIds.contains(detectiveTarget);
        final detectiveRight = detectiveActed && playerRoles[detectiveTarget] == PlayerRole.mafia;
        final nightFacts = <String, String>{
          'summary': victim != null
              ? 'Mafia killed $victim.'
              : saved ? 'The Doctor prevented a Mafia attack.' : 'No agent was killed overnight.',
          'mafia': victim != null ? 'killed' : attacked ? 'blocked' : 'inactive',
          if (victim != null) 'victimId': victim,
          'doctor': saved ? 'saved' : doctorSaveTarget == null ? 'inactive' : 'missed',
          'detective': !detectiveActed ? 'inactive' : detectiveRight ? 'correct' : 'wrong',
        };

        final victory = checkVictory(
          playerRoles: playerRoles,
          alivePlayerIds: newAlive,
        );

        if (victory != null) {
          return GamePhaseResult(
            nextPhase: GamePhase.gameOver,
            phaseDuration: Duration.zero,
            alivePlayerIds: newAlive,
            eliminatedPlayerIds: newEliminated,
            winningFaction: victory,
            nightFacts: nightFacts,
          );
        }

        return GamePhaseResult(
          nextPhase: GamePhase.dayDiscussion,
          phaseDuration: dayDiscussionDuration,
          alivePlayerIds: newAlive,
          eliminatedPlayerIds: newEliminated,
          nightFacts: nightFacts,
        );

      case GamePhase.dayDiscussion:
        return GamePhaseResult(
          nextPhase: GamePhase.dayVoting,
          phaseDuration: dayVotingDuration,
          alivePlayerIds: newAlive,
          eliminatedPlayerIds: newEliminated,
        );

      case GamePhase.dayVoting:
        VoteElimination? voteElimination;
        // Tally Votes
        if (dayVotes.isNotEmpty) {
          final Map<String, int> voteCounts = {};
          for (final target in dayVotes.values) {
            voteCounts[target] = (voteCounts[target] ?? 0) + 1;
          }

          String? highestTarget;
          int highestCount = 0;
          bool isTie = false;

          voteCounts.forEach((target, count) {
            if (count > highestCount) {
              highestCount = count;
              highestTarget = target;
              isTie = false;
            } else if (count == highestCount) {
              isTie = true;
            }
          });

          if (!isTie && highestTarget != null && newAlive.contains(highestTarget!)) {
            final target = highestTarget!;
            newAlive.remove(target);
            newEliminated.add(target);
            voteElimination = VoteElimination(
              playerId: target,
              voterIds: [
                for (final vote in dayVotes.entries)
                  if (vote.value == target) vote.key,
              ],
            );
          }
        }

        final victory = checkVictory(
          playerRoles: playerRoles,
          alivePlayerIds: newAlive,
        );

        if (victory != null) {
          return GamePhaseResult(
            nextPhase: GamePhase.gameOver,
            phaseDuration: Duration.zero,
            alivePlayerIds: newAlive,
            eliminatedPlayerIds: newEliminated,
            winningFaction: victory,
          );
        }

        return GamePhaseResult(
          nextPhase: GamePhase.nightMafia,
          phaseDuration: nightPhaseDuration +
              (voteElimination == null ? Duration.zero : GamePhaseTiming.eliminationDecision),
          voteElimination: voteElimination,
          alivePlayerIds: newAlive,
          eliminatedPlayerIds: newEliminated,
        );

      case GamePhase.gameOver:
        return GamePhaseResult(
          nextPhase: GamePhase.gameOver,
          phaseDuration: Duration.zero,
          alivePlayerIds: newAlive,
          eliminatedPlayerIds: newEliminated,
        );
    }
  }
}
