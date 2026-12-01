// Created by Hamza Ali on 2026-11-25.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_flutter_app/core/widgets/design/design_components.dart';
import 'package:my_flutter_app/features/auth/domain/entities/user_entity.dart';
import 'package:my_flutter_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:my_flutter_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:my_flutter_app/features/game/domain/entities/chat_message_entity.dart';
import 'package:my_flutter_app/features/game/domain/entities/game_room_entity.dart';
import 'package:my_flutter_app/features/game/domain/repositories/game_repository.dart';
import 'package:my_flutter_app/features/game/presentation/widgets/game_chat_drawer.dart';
import 'package:my_flutter_app/features/game/presentation/providers/briefing_providers.dart';
import 'package:my_flutter_app/features/game/presentation/providers/game_providers.dart';
import 'package:my_flutter_app/features/game/presentation/widgets/room_lobby_view.dart';
import 'package:my_flutter_app/features/game/presentation/widgets/room_briefing_view.dart';
import 'package:my_flutter_app/features/game/presentation/widgets/room_player_tile.dart';
import 'package:my_flutter_app/features/audio/providers/audio_providers.dart';
import 'package:my_flutter_app/features/audio/livekit_audio_service.dart';
import 'package:my_flutter_app/features/audio/narrator_player_service.dart';
import 'package:my_flutter_app/features/social/domain/entities/friend_entity.dart';
import 'package:my_flutter_app/features/social/domain/repositories/social_repository.dart';
import 'package:my_flutter_app/features/social/presentation/providers/chat_providers.dart';
import 'package:my_flutter_app/features/social/presentation/providers/social_providers.dart';
import 'package:my_flutter_app/features/social/presentation/chats_list_screen.dart';
import 'package:my_flutter_app/features/social/presentation/new_chat_screen.dart';
import 'package:my_flutter_app/features/social/presentation/friend_chat_screen.dart';

class _Auth extends Fake implements AuthRepository {
  @override
  UserEntity get currentUser => UserEntity(
      uid: 'self',
      displayName: 'Hamza',
      avatarUrl: 'avatar_16',
      createdAt: DateTime(2026));
}

class _Social extends Fake implements SocialRepository {
  bool failSend = false;
  int sends = 0;
  Completer<void>? gate;
  @override
  Stream<UserEntity?> getUserStream(String uid) => Stream.value(UserEntity(
      uid: uid,
      displayName: 'Cypork',
      avatarUrl: 'avatar_19',
      createdAt: DateTime(2026),
      userStatus: 'online'));
  @override
  Stream<List<ChatMessageEntity>> getDirectChatStream(String uid) =>
      Stream.value([_message(uid, 'Hello, agent', 1)]);
  @override
  Future<void> sendDirectMessage(
      {required String friendUid,
      required String message,
      String? audioUrl}) async {
    sends++;
    if (gate != null) await gate!.future;
    if (failSend) throw Exception('offline');
  }
}

class _GameChat extends Fake implements GameRepository {
  @override
  Stream<List<ChatMessageEntity>> getMultiChannelChatStream({
    required String roomId,
    required String channel,
  }) =>
      Stream.value([_message('other', '$channel message', 1)]);
}

class _Audio extends Fake implements LiveKitAudioService {
  var microphoneToggles = 0;
  var dropOnToggle = false;
  var attempts = 0;
  var connected = false;
  var muted = false;

  @override
  Future<void> joinRoomAudio(String roomId,
      {bool enableMicrophone = true}) async {
    attempts++;
    connected = true;
    muted = !enableMicrophone;
  }

  var outputMuted = false;

  @override
  Future<void> toggleMicrophone() async {
    if (dropOnToggle) {
      connected = false;
      throw const RoomVoiceDisconnected();
    }
    microphoneToggles++;
    muted = !muted;
  }

  @override
  Future<void> setOutputMuted(bool muted) async {
    outputMuted = muted;
  }

  @override
  bool get isConnected => connected;
  @override
  bool get isMuted => muted;
}

class _Narrator extends Fake implements NarratorPlayerService {
  bool outputMuted = false;

  @override
  Future<void> setOutputMuted(bool muted) async {
    outputMuted = muted;
  }
}

final _friends = List.generate(
    6,
    (i) => FriendEntity(
        uid: 'real_$i',
        displayName: [
          'AgentX',
          'Ajax',
          'Cypork',
          'Friday13',
          'PandaRed',
          'Rayven'
        ][i],
        avatarUrl: 'avatar_${[10, 21, 19, 4, 7, 11][i]}',
        addedAt: DateTime(2026),
        status: 'online'));
final _players = List.generate(
    5,
    (i) => RoomPlayerEntity(
        userId: i == 0 ? 'self' : 'player_$i',
        displayName: [
          'Agent47',
          'Sci-dude',
          'Rayven',
          'PandaRed',
          'itsyobro'
        ][i],
        avatarUrl: 'avatar_${[16, 12, 11, 7, 13][i]}',
        slotIndex: i,
        isHost: i == 0,
        isReady: i < 4,
        joinedAt: DateTime(2026)));
final _room = GameRoomEntity(
    roomId: 'room', code: '2QR13T', hostId: 'self', createdAt: DateTime(2026));
ChatMessageEntity _message(String sender, String text, int minute) =>
    ChatMessageEntity(
        id: '$sender$minute',
        senderId: sender,
        senderDisplayName: sender,
        senderAvatarUrl: 'avatar_10',
        message: text,
        timestamp: DateTime(2026, 11, 25, 10, minute));
const _captureKey = ValueKey('capture');

Future<void> _pump(WidgetTester tester, Widget screen,
    {Size size = const Size(440, 956),
    double scale = 1,
    double keyboard = 0,
    _Social? social,
    List<Override> overrides = const []}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetViewInsets);
  await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(_Auth()),
        socialRepositoryProvider.overrideWithValue(social ?? _Social()),
        friendsStreamProvider.overrideWith((ref) => Stream.value(_friends)),
        ...overrides
      ],
      child: MaterialApp(
          theme: ThemeData(fontFamily: 'MafiaInter'),
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!),
          home: RepaintBoundary(key: _captureKey, child: screen))));
  await tester.runAsync(() async {
    final context = tester.element(find.byKey(_captureKey));
    await Future.wait([
      precacheImage(const AssetImage(AppAssets.background), context),
      precacheImage(const AssetImage(AppAssets.avatars), context)
    ]);
  });
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

Widget _lobby({
  String uid = 'self',
  List<RoomPlayerEntity>? players,
  AsyncValue<void> action = const AsyncData(null),
  VoidCallback? start,
  VoidCallback? markReady,
}) =>
    RoomLobbyView(
        room: _room,
        players: AsyncData(players ?? _players),
        currentUid: uid,
        action: action,
        onLeave: () {},
        onCopy: () {},
        onInvite: () {},
        onChat: () {},
        onStart: start ?? () {},
        onMarkReady: markReady ?? () {},
        onRetry: () {},
        onPlayerTap: (_) {});
Future<void> _preview(WidgetTester tester, String name) async {
  if (!const bool.fromEnvironment('UI_PREVIEWS')) return;
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(_captureKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 1);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('/tmp/mafia-second-row-previews')
      ..createSync(recursive: true);
    File('${directory.path}/$name.png')
        .writeAsBytesSync(data!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    final inter = FontLoader('MafiaInter')
      ..addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await Future.wait([inter.load(), icons.load()]);
  });
  for (final size in [
    const Size(320, 640),
    const Size(440, 956),
    const Size(800, 1024)
  ]) {
    testWidgets('second row responsive at ${size.width}', (tester) async {
      for (final entry in <String, Widget>{
        'inbox': const ChatsListScreen(),
        'new-chat': const NewChatScreen(),
        'direct-chat':
            const FriendChatScreen(friendUid: 'real_2', friendName: 'Cypork'),
        'host-lobby': _lobby(players: [
          for (final player in _players) player.copyWith(isReady: true),
        ]),
        'player-lobby': _lobby(
          uid: 'player_1',
          players: [
            for (final player in _players)
              player.copyWith(
                  isReady: player.userId != 'player_1' && player.isReady),
          ],
        ),
      }.entries) {
        await _pump(tester, entry.value, size: size, overrides: [
          if (entry.key.endsWith('-lobby')) ...[
            liveKitAudioServiceProvider.overrideWithValue(_Audio()),
            isAudioConnectedProvider.overrideWith((ref) => Stream.value(true)),
            isMicMutedProvider.overrideWith((ref) => Stream.value(false)),
          ],
        ]);
        expect(tester.takeException(), isNull, reason: entry.key);
        await _preview(tester, '${entry.key}-${size.width.toInt()}');
        await tester.pumpWidget(const SizedBox());
        await tester.pump();
      }
    });
  }
  testWidgets('large text and keyboard keep chat composer visible',
      (tester) async {
    await _pump(
        tester,
        const FriendChatScreen(
            friendUid: 'real_2', friendName: 'A very long agent codename'),
        size: const Size(320, 640),
        scale: 1.5,
        keyboard: 280);
    expect(tester.takeException(), isNull);
    expect(tester.getBottomRight(find.byType(AppTextField)).dy,
        lessThanOrEqualTo(360));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await _pump(tester, _lobby(), size: const Size(320, 640), scale: 1.5);
    expect(tester.takeException(), isNull);
  });
  testWidgets('new chat searches actual friends', (tester) async {
    await _pump(tester, const NewChatScreen());
    await tester.enterText(find.byType(TextField), 'Cypork');
    await tester.pump();
    expect(
        find.descendant(
            of: find.byKey(const ValueKey('real_2')),
            matching: find.text('Cypork')),
        findsOneWidget);
    expect(find.text('AgentX'), findsNothing);
    expect(find.byKey(const ValueKey('real_2')), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'missing');
    await tester.pump();
    expect(find.text('No agents match that codename.'), findsOneWidget);
  });
  testWidgets(
      'failed send retains draft and busy sender prevents duplicate sends',
      (tester) async {
    final social = _Social()..failSend = true;
    await _pump(tester,
        const FriendChatScreen(friendUid: 'real_2', friendName: 'Cypork'),
        social: social);
    await tester.enterText(find.byType(TextField), 'Keep this draft');
    await tester.tap(find.byTooltip('Send message'));
    await tester.pump();
    expect(find.text('Keep this draft'), findsOneWidget);
    expect(find.textContaining('Message could not be sent'), findsOneWidget);
    social.failSend = false;
    social.gate = Completer<void>();
    await tester.tap(find.byTooltip('Send message'));
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump();
    expect(social.sends, 2);
    social.gate!.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Keep this draft'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('host starts only after the minimum and every guest is ready',
      (tester) async {
    var starts = 0;
    final roster = ValueNotifier(_players.take(4).toList());
    addTearDown(roster.dispose);
    await _pump(
      tester,
      ValueListenableBuilder<List<RoomPlayerEntity>>(
        valueListenable: roster,
        builder: (_, players, __) =>
            _lobby(players: players, start: () => starts++),
      ),
    );
    await tester.tap(find.text('Start Game'));
    expect(starts, 0);
    expect(find.textContaining('At least 5'), findsOneWidget);

    roster.value = _players;
    await tester.pump();
    await tester.tap(find.text('Start Game'));
    expect(starts, 0);
    expect(find.text('Waiting for all agents to mark ready.'), findsOneWidget);
    expect(find.text('Not Ready'), findsOneWidget);

    roster.value = [
      for (final player in _players) player.copyWith(isReady: true)
    ];
    await tester.pump();
    await tester.tap(find.text('Start Game'));
    expect(starts, 1);
  });

  testWidgets('the mic button retries voice setup and starts enabled',
      (tester) async {
    final audio = _Audio();
    await _pump(tester, _lobby(uid: 'player_1'), overrides: [
      liveKitAudioServiceProvider.overrideWithValue(audio),
      isAudioConnectedProvider
          .overrideWith((ref) => const Stream<bool>.empty()),
      isMicMutedProvider.overrideWith((ref) => const Stream<bool>.empty()),
    ]);

    await tester.tap(find.byTooltip('Connect microphone'));
    await tester.pump();
    expect(audio.attempts, 1);
    expect(audio.isMuted, isFalse);
    await tester.tap(find.byTooltip('Mute microphone'));
    await tester.pump();
    expect(audio.isMuted, isTrue);
    await tester.tap(find.byTooltip('Unmute microphone'));
    await tester.pump();
    expect(audio.isMuted, isFalse);

    await tester.tap(find.byTooltip('Mute microphone'));
    await tester.pump();
    audio.dropOnToggle = true;
    await tester.tap(find.byTooltip('Unmute microphone'));
    await tester.pump();
    expect(audio.attempts, 2);
    expect(audio.isMuted, isFalse);
  });

  testWidgets('agent marks ready and uses the lobby voice controls',
      (tester) async {
    var readyRequests = 0;
    final audio = _Audio();
    final narrator = _Narrator();
    final roster = ValueNotifier(_players);
    addTearDown(roster.dispose);
    await _pump(
      tester,
      ValueListenableBuilder<List<RoomPlayerEntity>>(
        valueListenable: roster,
        builder: (_, players, __) => _lobby(
          uid: 'player_4',
          players: players,
          markReady: () => readyRequests++,
        ),
      ),
      overrides: [
        liveKitAudioServiceProvider.overrideWithValue(audio),
        narratorPlayerServiceProvider.overrideWithValue(narrator),
        isAudioConnectedProvider.overrideWith((ref) => Stream.value(true)),
        isMicMutedProvider.overrideWith((ref) => Stream.value(false)),
      ],
    );

    expect(find.text('Start Game'), findsNothing);
    await tester.tap(find.byTooltip('Mute microphone'));
    await tester.pump();
    await tester.tap(find.byTooltip('Mute app audio'));
    await tester.pump();
    expect(audio.microphoneToggles, 1);
    expect(audio.outputMuted, isTrue);
    expect(narrator.outputMuted, isTrue);
    await tester.tap(find.byTooltip('Unmute app audio'));
    await tester.pump();
    expect(audio.outputMuted, isFalse);
    expect(narrator.outputMuted, isFalse);
    expect(audio.microphoneToggles, 1);

    await tester.tap(find.text('Mark As Ready'));
    expect(readyRequests, 1);
    roster.value = [
      ..._players.take(4),
      _players[4].copyWith(isReady: true),
    ];
    await tester.pump();
    expect(find.text('Mark As Ready'), findsNothing);
    final ownTile =
        tester.widget<RoomPlayerTile>(find.byKey(const ValueKey('player_4')));
    expect(ownTile.isMe, isTrue);
    expect(ownTile.player!.isReady, isTrue);
  });
  testWidgets(
      'Snitch sees Mafia identities and separate role counts on both cards',
      (tester) async {
    final audio = _Audio();
    final seconds = ValueNotifier(15);
    addTearDown(seconds.dispose);
    final match = GameRoomEntity.fromJson({
      ..._room.toJson(),
      'roleCounts': {
        'mafia': 2,
        'snitch': 1,
        'doctor': 1,
        'detective': 1,
        'civilian': 4,
      },
    });
    await _pump(
        tester,
        ValueListenableBuilder<int>(
          valueListenable: seconds,
          builder: (_, remaining, __) => RoomBriefingView(
              room: match,
              players: AsyncData(_players),
              currentUid: 'self',
              speakers: const {'player_1'},
              seconds: remaining,
              onLeave: () {},
              onChat: () {},
              onRetry: () {}),
        ),
        overrides: [
          activeRoomStreamProvider('room')
              .overrideWith((ref) => Stream.value(match)),
          liveKitAudioServiceProvider.overrideWithValue(audio),
          isAudioConnectedProvider.overrideWith((ref) => Stream.value(false)),
          isMicMutedProvider.overrideWith((ref) => Stream.value(true)),
          myRoleStreamProvider('room').overrideWith((ref) => Stream.value(
                  const PlayerRoleEntity(
                      userId: 'self',
                      role: PlayerRole.snitch,
                      faction: 'MAFIA',
                      mafiaTeammates: [
                    MafiaTeammate(
                        userId: 'mafia-1',
                        displayName: 'Private Agent One',
                        avatarUrl: 'avatar_7'),
                    MafiaTeammate(
                        userId: 'mafia-2',
                        displayName: 'Private Agent Two',
                        avatarUrl: 'avatar_11'),
                  ])))
        ]);
    expect(find.text('00:15'), findsOneWidget);
    expect(find.text('SNITCH'), findsOneWidget);
    expect(find.text('Private Agent One'), findsOneWidget);
    expect(find.text('Private Agent Two'), findsOneWidget);
    final teammate = find.byKey(const ValueKey('mafia-1'));
    expect(
        tester
            .widget<AgentAvatar>(find.descendant(
                of: teammate, matching: find.byType(AgentAvatar)))
            .value,
        'avatar_7');
    await tester.runAsync(() async {
      final context = tester.element(find.byKey(_captureKey));
      await precacheImage(const AssetImage(AppAssets.snitch), context);
    });
    await tester.pump();
    await _preview(tester, 'snitch-briefing-440');
    seconds.value = 10;
    await tester.pumpAndSettle();
    expect(find.text('09'), findsOneWidget);
    expect(find.text('2 Mafias', findRichText: true), findsOneWidget);
    expect(find.text('1 Snitch', findRichText: true), findsOneWidget);
    expect(find.text('Private Agent One'), findsNothing);
    expect(find.text('SNITCH'), findsNothing);
    seconds.value = 1;
    await tester.pumpAndSettle();
    final fade = find.ancestor(
      of: find.text('09'),
      matching: find.byType(AnimatedOpacity),
    );
    expect(tester.widget<AnimatedOpacity>(fade).opacity, 0);

    final briefingButton = find.byTooltip('Agent briefing');
    final briefingIcon = tester.widget<Image>(
        find.descendant(of: briefingButton, matching: find.byType(Image)));
    expect(briefingIcon.image, const AssetImage(AppAssets.agentBriefingIcon));
    await tester.tap(briefingButton);
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byType(BottomSheet), findsNothing);
    expect(find.text('SNITCH'), findsOneWidget);
    expect(find.text('Private Agent One'), findsOneWidget);
    expect(find.text('Private Agent Two'), findsOneWidget);
    await tester.tap(find.byTooltip('Show team breakdown'));
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(Dialog), matching: find.text('09')),
        findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('eliminated agents read Public and can compose in Ghost',
      (tester) async {
    await _pump(tester,
        const Scaffold(body: GameChatDrawer(roomId: 'room', isAlive: false)),
        overrides: [
          gameRepositoryProvider.overrideWithValue(_GameChat()),
          roomPlayersStreamProvider('room')
              .overrideWith((ref) => Stream.value([])),
          myRoleStreamProvider('room')
              .overrideWith((ref) => Stream.value(null)),
        ]);
    await tester.pumpAndSettle();
    expect(find.text('Read Only'), findsOneWidget);
    expect(find.text('public message'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Mafia'));
    await tester.pumpAndSettle();
    expect(find.text('mafia message'), findsNothing);
    await tester.tap(find.text('Ghost'));
    await tester.pumpAndSettle();
    expect(find.text('ghost message'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('empty, loading and failed conversations provide useful feedback',
      (tester) async {
    await _pump(tester, const ChatsListScreen(), overrides: [
      friendsStreamProvider.overrideWith((ref) => Stream.value([]))
    ]);
    expect(find.textContaining('No conversations yet'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    final pending = StreamController<List<ChatMessageEntity>>();
    await _pump(tester,
        const FriendChatScreen(friendUid: 'pending', friendName: 'Agent'),
        overrides: [
          directMessagesProvider('pending')
              .overrideWith((ref) => pending.stream)
        ]);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    pending.addError(Exception('offline'));
    await tester.pump();
    expect(find.text('Could not load this conversation.'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    await tester.runAsync(() => pending.close());
    await _pump(
        tester, const FriendChatScreen(friendUid: 'empty', friendName: 'Agent'),
        overrides: [
          directMessagesProvider('empty')
              .overrideWith((ref) => Stream.value([]))
        ]);
    expect(find.text('No messages yet. Say hello!'), findsOneWidget);
  });
  testWidgets('briefing stays usable on a narrow screen with large text',
      (tester) async {
    await _pump(
        tester,
        RoomBriefingView(
            room: _room,
            players: AsyncData(_players),
            currentUid: 'self',
            speakers: const {},
            seconds: 10,
            onLeave: () {},
            onChat: () {},
            onRetry: () {}),
        size: const Size(320, 640),
        scale: 1.5,
        overrides: [
          liveKitAudioServiceProvider.overrideWithValue(_Audio()),
          isAudioConnectedProvider.overrideWith((ref) => Stream.value(false)),
          isMicMutedProvider.overrideWith((ref) => Stream.value(true))
        ]);
    expect(tester.takeException(), isNull);
    expect(find.byTooltip('Agent briefing'), findsOneWidget);
  });
  test(
      'inbox orders live previews, exposes partial errors, cancels subscriptions',
      () async {
    final first = StreamController<List<ChatMessageEntity>>();
    final second = StreamController<List<ChatMessageEntity>>();
    var cancelled = 0;
    first.onCancel = () {
      cancelled++;
    };
    second.onCancel = () {
      cancelled++;
    };
    final container = ProviderContainer(overrides: [
      friendsStreamProvider
          .overrideWith((ref) => Stream.value(_friends.take(2).toList())),
      directMessagesProvider('real_0').overrideWith((ref) => first.stream),
      directMessagesProvider('real_1').overrideWith((ref) => second.stream)
    ]);
    final sub = container.listen(inboxProvider, (_, __) {});
    await Future<void>.delayed(Duration.zero);
    first.add([_message('real_0', 'first', 1)]);
    second.add([_message('real_1', 'second', 2)]);
    await Future<void>.delayed(Duration.zero);
    expect(
        container
            .read(inboxProvider)
            .requireValue
            .conversations
            .first
            .friend
            .uid,
        'real_1');
    first.add([_message('real_0', 'latest', 3)]);
    await Future<void>.delayed(Duration.zero);
    expect(
        container
            .read(inboxProvider)
            .requireValue
            .conversations
            .first
            .message
            .message,
        'latest');
    second.addError(Exception('offline'));
    await Future<void>.delayed(Duration.zero);
    expect(container.read(inboxProvider).requireValue.failedIds, ['real_1']);
    sub.close();
    container.dispose();
    await Future.wait([first.close(), second.close()]);
    expect(cancelled, 2);
  });
  testWidgets('chat reconnects on return after a failed conversation stream',
      (tester) async {
    var online = false;
    await _pump(tester,
        const FriendChatScreen(friendUid: 'real_0', friendName: 'AgentX'),
        overrides: [
          directMessagesProvider('real_0').overrideWith((ref) => online
              ? Stream.value([_message('real_0', 'Recovered conversation', 1)])
              : Stream.error(Exception('offline'))),
        ]);
    await tester.pumpAndSettle();
    expect(find.text('Could not load this conversation.'), findsOneWidget);
    expect(find.text('Try again'), findsNothing);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(MaterialPageRoute<void>(
      builder: (_) => const Scaffold(body: Text('Other route')),
    ));
    await tester.pumpAndSettle();
    online = true;
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('Recovered conversation'), findsOneWidget);
  });

  test('briefing counts match the role allocator', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    for (final total in [5, 6, 8, 9, 12]) {
      final counts = container.read(briefingRoleCountsProvider(total));
      expect(counts.values.fold<int>(0, (sum, n) => sum + n), total);
      expect(
          counts[PlayerRole.mafia],
          total >= 9
              ? 3
              : total >= 6
                  ? 2
                  : 1);
      expect(counts[PlayerRole.snitch], total > 8 ? 1 : 0);
    }
  });
}
