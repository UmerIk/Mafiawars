// Created by Hamza Ali on 2026-11-25.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_flutter_app/features/game/presentation/providers/day_game_provider.dart';
import 'package:my_flutter_app/features/game/presentation/widgets/elimination_decision_dialog.dart';
import 'package:my_flutter_app/features/game/presentation/widgets/game_results_view.dart';
import 'package:my_flutter_app/core/widgets/design/design_components.dart';
import 'package:my_flutter_app/features/audio/livekit_audio_service.dart';
import 'package:my_flutter_app/features/audio/providers/audio_providers.dart';
import 'package:my_flutter_app/features/game/domain/entities/game_room_entity.dart';
import 'package:my_flutter_app/features/game/domain/repositories/game_repository.dart';
import 'package:my_flutter_app/features/game/presentation/providers/game_providers.dart';
import 'package:my_flutter_app/features/game/presentation/widgets/day_game_view.dart';

class _Game extends Fake implements GameRepository {
  bool fail = false;
  int readiness = 0;
  @override
  Future<void> toggleReadyToVote(String roomId) async {
    readiness++;
    if (fail) throw Exception("offline");
  }

  @override
  Future<void> submitDayVote(
          {required String roomId, required String targetUserId}) =>
      submitPhaseAction(roomId: roomId, targetUserId: targetUserId);
  Completer<void>? gate;
  final targets = <String>[];
  @override
  Future<void> submitPhaseAction(
      {required String roomId, required String targetUserId}) async {
    targets.add(targetUserId);
    if (gate != null) await gate!.future;
    if (fail) throw Exception('offline');
  }
}

class _Audio extends Fake implements LiveKitAudioService {
  bool muted = false;
  int micCalls = 0;
  @override
  bool get isConnected => true;
  @override
  bool get isMuted => muted;
  @override
  Future<void> toggleMicrophone() async {
    micCalls++;
    muted = !muted;
  }
}

final _players = List.generate(
    8,
    (i) => RoomPlayerEntity(
        userId: 'p$i',
        displayName: [
          'Agent47',
          'Sci-dude',
          'Rayven',
          'PandaRed',
          'Cypork',
          'itsyobro',
          'itsyoboy',
          'Faceless'
        ][i],
        avatarUrl: 'avatar_${[16, 12, 11, 7, 19, 13, 4, 20][i]}',
        slotIndex: i,
        isHost: i == 0,
        joinedAt: DateTime(2026)));
final _deadline = DateTime(2026, 11, 25, 12);
GameRoomEntity _room(GamePhase phase, {String? summary}) => GameRoomEntity(
    roomId: 'room',
    code: '2QR13T',
    hostId: 'p0',
    createdAt: DateTime(2026),
    status: GameRoomStatus.inGame,
    phase: phase,
    phaseEndTime: _deadline,
    nightFacts: summary == null ? null : {'summary': summary});
const _capture = ValueKey('capture');
Widget _view(
        {GamePhase phase = GamePhase.dayDiscussion,
        List<RoomPlayerEntity>? players,
        AsyncValue<List<RoomPlayerEntity>>? playersState,
        AsyncValue<Map<String, String>> votes = const AsyncData({}),
        int seconds = 150,
        VoidCallback? advance}) =>
    DayGameView(
        room: _room(phase),
        players: playersState ?? AsyncData(players ?? _roster),
        votes: votes,
        currentUid: 'p0',
        speakers: const {'p1'},
        seconds: seconds,
        onLeave: () {},
        onChat: () {},
        onRetryPlayers: () {},
        onAdvance: advance);
final _roster = [
  ..._players.take(6),
  _players[6].copyWith(isAlive: false, eliminationType: 'killed'),
  _players[7].copyWith(isAlive: false, eliminationType: 'eliminated')
];
Future<void> _pump(WidgetTester tester, Widget view,
    {Size size = const Size(440, 956),
    double scale = 1,
    _Game? game,
    _Audio? audio,
    _Audio? ghostAudio}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(ProviderScope(
      overrides: [
        gameRepositoryProvider.overrideWithValue(game ?? _Game()),
        liveKitAudioServiceProvider.overrideWithValue(audio ?? _Audio()),
        ghostAudioServiceProvider('room')
            .overrideWith((ref) => ghostAudio ?? _Audio()),
        isGhostAudioConnectedProvider('room')
            .overrideWith((ref) => const Stream<bool>.empty()),
        isGhostMicMutedProvider('room')
            .overrideWith((ref) => const Stream<bool>.empty()),
        isAudioConnectedProvider
            .overrideWith((ref) => const Stream<bool>.empty()),
        isMicMutedProvider.overrideWith((ref) => const Stream<bool>.empty()),
        currentNarrationTextProvider.overrideWith((ref) => Stream.value(null)),
      ],
      child: MaterialApp(
          theme: ThemeData(fontFamily: 'MafiaInter'),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!),
          home: RepaintBoundary(key: _capture, child: view))));
  await tester.runAsync(() async {
    final context = tester.element(find.byKey(_capture));
    await Future.wait([
      precacheImage(const AssetImage(AppAssets.background), context),
      precacheImage(const AssetImage(AppAssets.avatars), context),
      precacheImage(const AssetImage(AppAssets.eliminationBlood), context),
      precacheImage(const AssetImage(AppAssets.eliminationJail), context),
      precacheImage(AssetImage(AppGlyph.agent.assetPath), context),
      precacheImage(AssetImage(AppGlyph.confirm.assetPath), context),
      precacheImage(AssetImage(AppGlyph.search.assetPath), context)
    ]);
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Future<void> _preview(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('UI_PREVIEWS')) return;
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_capture));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('/tmp/mafia-fourth-row-previews')
      ..createSync(recursive: true);
    File('${directory.path}/$name.png')
        .writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    final font = FontLoader('MafiaInter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    final displayFont = FontLoader('Cinzel')
      ..addFont(rootBundle.load('assets/fonts/Cinzel.ttf'));
    await Future.wait([font.load(), icons.load(), displayFont.load()]);
  });
  testWidgets('Final Decision shows only the voters for the eliminated agent',
      (tester) async {
    final victim = _players[0];
    final voter = _players[1];
    await _pump(
      tester,
      Scaffold(
        body: EliminationDecisionDialog(
          decision: VoteElimination(
              playerId: victim.userId, voterIds: [voter.userId]),
          players: _players,
        ),
      ),
      size: const Size(320, 640),
      scale: 1.5,
    );

    expect(find.text('Final Decision'), findsOneWidget);
    expect(find.text(victim.displayName), findsOneWidget);
    expect(find.text(voter.displayName), findsOneWidget);
    expect(find.text(_players[2].displayName), findsNothing);
    expect(find.textContaining('1 vote against them'), findsOneWidget);
    expect(find.bySemanticsLabel('Eliminated by vote'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  for (final faction in ['TOWN', 'MAFIA']) {
    testWidgets('results show the $faction winner and put their team first',
        (tester) async {
      final players = [
        _players[0],
        _players[1].copyWith(isAlive: false, eliminationType: 'disconnected'),
      ];
      tester.view.padding = const FakeViewPadding(top: 44);
      addTearDown(tester.view.resetPadding);
      var returned = false;
      await _pump(
        tester,
        GameResultsView(
          room: GameRoomEntity(
            roomId: 'completed',
            code: 'ABCDEF',
            hostId: players[0].userId,
            createdAt: players[0].joinedAt,
            status: GameRoomStatus.completed,
            phase: GamePhase.gameOver,
            winningFaction: faction,
            revealedRoles: {
              players[0].userId: 'doctor',
              players[1].userId: 'snitch',
            },
          ),
          players: AsyncData(players),
          onExit: () => returned = true,
          onRetry: () {},
        ),
      );
      final mafiaWon = faction == 'MAFIA';
      final winner = find.text(mafiaWon ? 'MAFIA' : 'CIVILIANS');
      final firstTeam = find.text(mafiaWon ? 'Team Mafia' : 'Team Civilians');
      final secondTeam = find.text(mafiaWon ? 'Team Civilians' : 'Team Mafia');
      expect(tester.getTopLeft(winner).dy, 44 + MafiaPage.topMargin);
      expect(tester.getTopLeft(firstTeam).dy,
          lessThan(tester.getTopLeft(secondTeam).dy));
      expect(find.text('WON'), findsOneWidget);
      expect(find.text('Doctor'), findsOneWidget);
      expect(find.text('Snitch'), findsOneWidget);
      expect(find.text('Disconnected'), findsOneWidget);
      await _preview(tester, mafiaWon ? 'mafia-win' : 'civilians-win');
      await tester.tap(find.text('Back To Lobby'));
      expect(returned, isTrue);
    });
  }
  for (final size in [
    const Size(320, 640),
    const Size(440, 956),
    const Size(800, 1024)
  ]) {
    testWidgets('all last-row variants fit ${size.width}', (tester) async {
      final dead = [..._roster];
      dead[0] = dead[0].copyWith(isAlive: false, eliminationType: 'killed');
      final variants = <String, Widget>{
        'discussion': _view(),
        'voting': _view(
            phase: GamePhase.dayVoting,
            votes: const AsyncData({'p0': 'p2', 'p1': 'p3', 'p4': 'p3'}),
            seconds: 45),
        'eliminated-roster': _view(players: _roster),
        'eliminated-self': _view(players: dead),
      };
      for (final entry in variants.entries) {
        await _pump(tester, entry.value, size: size);
        expect(tester.takeException(), isNull, reason: entry.key);
        await _preview(tester, '${entry.key}-${size.width.toInt()}');
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      }
    });
  }
  testWidgets('large text scrolls discussion and voting without overflow',
      (tester) async {
    for (final phase in [GamePhase.dayDiscussion, GamePhase.dayVoting]) {
      await _pump(tester, _view(phase: phase),
          size: const Size(320, 640), scale: 1.5);
      expect(tester.takeException(), isNull);
      await tester.drag(
          find.byType(SingleChildScrollView).last, const Offset(0, -500));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byTooltip('Game chat'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
    }
  });
  testWidgets('readiness calls existing action and retries errors',
      (tester) async {
    final game = _Game()..fail = true;
    await _pump(tester, _view(), game: game);
    await tester.tap(find.text('Ready to vote (0/6)'));
    await tester.pump();
    expect(game.readiness, 1);
    expect(find.text('Could not update readiness. Please try again.'),
        findsOneWidget);
    game.fail = false;
    await tester.tap(find.text('Ready to vote (0/6)'));
    await tester.pump();
    expect(game.readiness, 2);
    expect(find.text('Could not update readiness. Please try again.'),
        findsNothing);
  });
  testWidgets(
      'votes retain prior choice on failure and prevent pending duplicates',
      (tester) async {
    final game = _Game()..fail = true;
    await _pump(tester, _view(phase: GamePhase.dayVoting), game: game);
    await tester.tap(find.byKey(const ValueKey('vote_p2')));
    await tester.pump();
    expect(game.targets, ['p2']);
    expect(find.textContaining('Your vote could not be saved'), findsOneWidget);
    game.fail = false;
    game.gate = Completer<void>();
    await tester.tap(find.byKey(const ValueKey('vote_p2')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('vote_p3')));
    await tester.pump();
    expect(game.targets, ['p2', 'p2']);
    game.gate!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('Vote submitted.'), findsOneWidget);
  });
  testWidgets('dead, self and expired targets cannot receive votes',
      (tester) async {
    final game = _Game();
    await _pump(tester, _view(phase: GamePhase.dayVoting), game: game);
    expect(
        tester.widget<AgentChip>(find.byKey(const ValueKey('vote_p0'))).enabled,
        isFalse);
    expect(
        tester.widget<AgentChip>(find.byKey(const ValueKey('vote_p7'))).enabled,
        isFalse);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await _pump(tester, _view(phase: GamePhase.dayVoting, seconds: 0),
        game: game);
    await tester.tap(find.byKey(const ValueKey('vote_p2')));
    await tester.pump();
    expect(game.targets, isEmpty);
  });
  testWidgets('fifth vote adds a +2 badge in the fourth avatar slot',
      (tester) async {
    final target = find.byKey(const ValueKey('vote_p5'));
    for (final count in [4, 5]) {
      await _pump(
          tester,
          _view(
            phase: GamePhase.dayVoting,
            votes: AsyncData({for (var i = 0; i < count; i++) 'p$i': 'p5'}),
          ));
      final badge = find.descendant(of: target, matching: find.text('+2'));
      expect(badge, count == 5 ? findsOneWidget : findsNothing);
      expect(find.descendant(of: target, matching: find.byType(AgentAvatar)),
          findsNWidgets(5));
    }
  });
  testWidgets('eliminated self can use Ghost mic and cannot vote',
      (tester) async {
    final dead = [..._roster];
    dead[0] = dead[0].copyWith(isAlive: false, eliminationType: 'eliminated');
    final game = _Game();
    final audio = _Audio();
    final ghostAudio = _Audio();
    await _pump(tester, _view(players: dead),
        game: game, audio: audio, ghostAudio: ghostAudio);
    expect(find.textContaining('Ready to vote'), findsNothing);
    await tester.tap(find.byTooltip('Mute Ghost microphone'));
    await tester.pump();
    expect(audio.micCalls, 0);
    expect(ghostAudio.micCalls, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await _pump(tester, _view(phase: GamePhase.dayVoting, players: dead),
        game: game);
    expect(find.byKey(const ValueKey('vote_p2')), findsNothing);
    expect(find.text('Voting is read only for eliminated agents.'),
        findsOneWidget);
    expect(game.targets, isEmpty);
  });
  testWidgets('discussion shows the roster without gameplay popups',
      (tester) async {
    await _pump(tester, _view(players: _roster));
    expect(find.text('Final Decision'), findsNothing);
    expect(find.byTooltip('Agent briefing'), findsOneWidget);
    expect(find.text('Continue to game'), findsNothing);
    expect(find.text('Eliminated agents'), findsOneWidget);
  });
  testWidgets('loading and stream errors expose feedback', (tester) async {
    await _pump(tester, _view(playersState: const AsyncLoading()));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await _pump(
        tester,
        _view(
            phase: GamePhase.dayVoting,
            votes: AsyncError(Exception('offline'), StackTrace.current)));
    expect(find.text('Votes could not be loaded.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });
  test(
      'failed replacement vote keeps successful selection and disposed sends are safe',
      () async {
    final game = _Game();
    final controller = DayActionController(game, 'room');
    await controller.vote('p2');
    expect(controller.state.requireValue, 'p2');
    game.fail = true;
    await controller.vote('p3');
    expect(controller.state.hasError, isTrue);
    expect(controller.state.valueOrNull, 'p2');
    controller.dispose();
    final pendingGame = _Game()..gate = Completer<void>();
    final pendingController = DayActionController(pendingGame, 'room');
    final first = pendingController.vote('p2');
    await pendingController.vote('p3');
    expect(pendingGame.targets, ['p2']);
    pendingController.dispose();
    pendingGame.gate!.complete();
    await first;
  });
}
