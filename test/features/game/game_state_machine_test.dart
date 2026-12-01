import 'package:my_flutter_app/features/game/domain/game_phase_timing.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_flutter_app/features/game/data/logic/game_state_machine.dart';
import 'package:my_flutter_app/features/game/domain/entities/game_room_entity.dart';

void main() {
  test('Agent Briefing shows the role for five seconds and the roster for ten',
      () {
    final startedAt = DateTime.utc(2026, 11, 28);
    final end = startedAt.add(GamePhaseTiming.agentBriefing);
    final flipAt = startedAt.add(const Duration(seconds: 5));
    expect(GamePhaseTiming.secondsUntil(end, startedAt), 15);
    expect(
        GamePhaseTiming.showAgentRole(GamePhaseTiming.secondsUntil(
            end, flipAt.subtract(const Duration(milliseconds: 1)))),
        isTrue);
    expect(
        GamePhaseTiming.showAgentRole(
            GamePhaseTiming.secondsUntil(end, flipAt)),
        isFalse);
    expect(GamePhaseTiming.secondsUntil(end, end), 0);
  });

  test('Sunrise uses a 15-second deadline before discussion', () {
    final start = DateTime.utc(2026, 11, 28);
    final deadline = start.add(GamePhaseTiming.sunriseBriefing);
    expect(GamePhaseTiming.secondsUntil(deadline, start), 15);
    expect(GamePhaseTiming.secondsUntil(deadline, deadline), 0);
  });

  group('GameStateMachine', () {
    final playerRoles = {
      'p1': PlayerRole.mafia,
      'p2': PlayerRole.doctor,
      'p3': PlayerRole.detective,
      'p4': PlayerRole.civilian,
      'p5': PlayerRole.civilian,
    };

    test('Sunrise records a missed attack without inventing a victim', () {
      final result = GameStateMachine.advancePhase(
        currentPhase: GamePhase.nightDetective,
        playerRoles: playerRoles,
        currentAliveIds: ['p1', 'p2', 'p3', 'p5'],
        currentEliminatedIds: ['p4'],
        phaseActions: {'nightMafia': 'p4'},
        dayVotes: {},
      );
      expect(result.phaseDuration, GamePhaseTiming.discussion);
      expect(result.nightFacts, containsPair('mafia', 'inactive'));
      expect(result.nightFacts, containsPair('doctor', 'inactive'));
      expect(result.nightFacts?['victimId'], isNull);
      expect(result.eliminatedPlayerIds, ['p4']);
    });

    test('Night Actions resolution: Mafia kills p4 when Doctor saves p2', () {
      final result = GameStateMachine.advancePhase(
        currentPhase: GamePhase.nightDetective,
        playerRoles: playerRoles,
        currentAliveIds: ['p1', 'p2', 'p3', 'p4', 'p5'],
        currentEliminatedIds: [],
        phaseActions: {
          'nightMafia': 'p4',
          'nightDoctor': 'p2',
        },
        dayVotes: {},
      );

      expect(result.alivePlayerIds, containsAll(['p1', 'p2', 'p3', 'p5']));
      expect(result.alivePlayerIds.contains('p4'), false);
      expect(result.eliminatedPlayerIds, contains('p4'));
      expect(result.nextPhase, GamePhase.dayDiscussion);
    });

    test('Night Actions resolution: Doctor saves p4 when Mafia targets p4', () {
      final result = GameStateMachine.advancePhase(
        currentPhase: GamePhase.nightDetective,
        playerRoles: playerRoles,
        currentAliveIds: ['p1', 'p2', 'p3', 'p4', 'p5'],
        currentEliminatedIds: [],
        phaseActions: {
          'nightMafia': 'p4',
          'nightDoctor': 'p4',
        },
        dayVotes: {},
      );

      expect(result.alivePlayerIds.length, 5);
      expect(result.eliminatedPlayerIds.isEmpty, true);
    });

    test('Vote elimination publishes voter IDs and leaves a full night timer',
        () {
      final result = GameStateMachine.advancePhase(
        currentPhase: GamePhase.dayVoting,
        playerRoles: {
          ...playerRoles,
          'p6': PlayerRole.civilian,
        },
        currentAliveIds: ['p1', 'p2', 'p3', 'p4', 'p5', 'p6'],
        currentEliminatedIds: [],
        phaseActions: {},
        dayVotes: {'p1': 'p4', 'p2': 'p4', 'p3': 'p6'},
      );

      expect(result.nextPhase, GamePhase.nightMafia);
      expect(result.voteElimination?.playerId, 'p4');
      expect(result.voteElimination?.voterIds, ['p1', 'p2']);
      expect(result.phaseDuration,
          GamePhaseTiming.eliminationDecision + GamePhaseTiming.nightAction);
    });

    test('A tied vote starts night without an elimination decision', () {
      final result = GameStateMachine.advancePhase(
        currentPhase: GamePhase.dayVoting,
        playerRoles: playerRoles,
        currentAliveIds: ['p1', 'p2', 'p3', 'p4', 'p5'],
        currentEliminatedIds: [],
        phaseActions: {},
        dayVotes: {'p2': 'p1', 'p3': 'p4'},
      );

      expect(result.nextPhase, GamePhase.nightMafia);
      expect(result.voteElimination, isNull);
      expect(result.phaseDuration, GamePhaseTiming.nightAction);
    });

    test('Voting out the last Mafia ends the game with the Snitch alive', () {
      final result = GameStateMachine.advancePhase(
        currentPhase: GamePhase.dayVoting,
        playerRoles: {
          ...playerRoles,
          'mafia-two': PlayerRole.mafia,
          'snitch': PlayerRole.snitch,
        },
        currentAliveIds: ['mafia-two', 'p2', 'p3', 'p4', 'p5', 'snitch'],
        currentEliminatedIds: ['p1'],
        phaseActions: {},
        dayVotes: {'p2': 'mafia-two', 'p3': 'mafia-two'},
      );

      expect(result.nextPhase, GamePhase.gameOver);
      expect(result.winningFaction, 'TOWN');
      expect(result.eliminatedPlayerIds, ['p1', 'mafia-two']);
      expect(result.alivePlayerIds, contains('snitch'));
    });

    test('Snitch does not give the Mafia parity against Town', () {
      expect(
        GameStateMachine.checkVictory(
          playerRoles: {
            ...playerRoles,
            'mafia-two': PlayerRole.mafia,
            'snitch': PlayerRole.snitch,
          },
          alivePlayerIds: ['p1', 'mafia-two', 'p2', 'p3', 'p4', 'snitch'],
        ),
        isNull,
      );
    });

    test('Victory Check: Town wins when Mafia eliminated', () {
      final victory = GameStateMachine.checkVictory(
        playerRoles: playerRoles,
        alivePlayerIds: ['p2', 'p3', 'p4', 'p5'], // p1 Mafia eliminated
      );

      expect(victory, 'TOWN');
    });

    test(
        'Victory Check: Mafia wins when 3 players left (1 Mafia + 1 Detective + 1 Citizen)',
        () {
      final victory = GameStateMachine.checkVictory(
        playerRoles: playerRoles,
        alivePlayerIds: [
          'p1',
          'p3',
          'p4'
        ], // p1 Mafia, p3 Detective, p4 Citizen
      );

      expect(victory, 'MAFIA');
    });
  });
}
