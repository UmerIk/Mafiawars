// Created by Hamza Ali on 2026-11-25.
import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_flutter_app/core/design/app_assets.dart';
import 'package:my_flutter_app/core/theme/app_colors.dart';
import 'package:my_flutter_app/core/widgets/design/profile_header.dart';
import 'package:my_flutter_app/core/widgets/design/app_sheet.dart';
import 'package:my_flutter_app/core/router/app_router.dart';
import 'package:my_flutter_app/features/auth/domain/entities/user_entity.dart';
import 'package:my_flutter_app/features/auth/domain/repositories/auth_repository.dart';
import 'package:my_flutter_app/features/auth/presentation/auth_screen.dart';
import 'package:my_flutter_app/features/auth/presentation/profile_setup_screen.dart';
import 'package:my_flutter_app/features/auth/presentation/providers/auth_providers.dart';
import 'package:my_flutter_app/features/auth/presentation/providers/profile_form_provider.dart';
import 'package:my_flutter_app/features/lobby/presentation/lobby_screen.dart';
import 'package:my_flutter_app/features/social/domain/entities/friend_entity.dart';
import 'package:my_flutter_app/features/game/domain/entities/game_room_entity.dart';
import 'package:my_flutter_app/features/game/presentation/providers/game_providers.dart';
import 'package:my_flutter_app/features/social/presentation/widgets/agent_presence_publisher.dart';
import 'package:my_flutter_app/features/social/domain/entities/friend_request_entity.dart';
import 'package:my_flutter_app/features/social/domain/repositories/social_repository.dart';
import 'package:my_flutter_app/features/social/presentation/providers/social_providers.dart';
import 'package:my_flutter_app/features/social/presentation/social_screen.dart';
import 'package:my_flutter_app/features/social/presentation/widgets/invite_friends_dialog.dart';
import 'package:my_flutter_app/features/social/presentation/widgets/user_profile_dialog.dart';

class _Auth extends Fake implements AuthRepository {
  UserEntity user = UserEntity(
      uid: 'self',
      displayName: 'Hamza',
      avatarUrl: 'avatar_16',
      createdAt: DateTime(2026));
  bool failSave = false;
  int googleSignIns = 0;
  int appleSignIns = 0;
  Object? appleError;
  @override
  Future<UserEntity?> signInWithApple() async {
    appleSignIns++;
    if (appleError != null) throw appleError!;
    return user;
  }
  @override
  Future<UserEntity?> signInWithGoogle() async {
    googleSignIns++;
    return user;
  }
  int saves = 0;
  Completer<void>? saveGate;
  @override
  UserEntity get currentUser => user;
  @override
  Stream<UserEntity?> get authStateChanges => Stream.value(user);
  @override
  Future<UserEntity?> getUserProfile(String uid) async => user;
  @override
  Future<void> updateProfile(
      {required String displayName, required String avatarUrl}) async {
    saves++;
    if (saveGate != null) await saveGate!.future;
    if (failSave) throw Exception('offline');
    user = user.copyWith(displayName: displayName, avatarUrl: avatarUrl);
  }
}

class _Social extends Fake implements SocialRepository {
  int invitesSent = 0;
  bool failInvite = false;
  List<UserEntity> searchResults = [];
  final presence = <String, Stream<UserEntity?>>{};
  final publishedPresence = <String>[];

  @override
  Future<void> updateUserPresence(String status) async {
    publishedPresence.add(status);
  }
  @override
  Future<List<UserEntity>> searchUsers(String query) async => searchResults;
  @override
  Future<void> sendGameInvite(
      {required String friendUid,
      required String roomCode,
      required String roomId}) async {
    invitesSent++;
    if (failInvite) throw Exception('offline');
  }

  @override
  Stream<List<Map<String, dynamic>>> getGameInvitesStream() => Stream.value([]);
  @override
  Stream<UserEntity?> getUserStream(String uid) => presence[uid] ?? Stream.value(null);
}

final _friends = List.generate(
    6,
    (i) => FriendEntity(
        uid: 'friend_$i',
        displayName: [
          'AgentX',
          'Ajax',
          'Cypork',
          'Friday13',
          'PandaRed',
          'Rayven'
        ][i],
        avatarUrl: 'avatar_${[2, 13, 19, 4, 8, 11][i]}',
        addedAt: DateTime(2026),
        status: 'online'));

Future<GlobalKey> _pump(WidgetTester tester, Widget screen, _Auth auth,
    {Size size = const Size(440, 956),
    double textScale = 1,
    bool useRouter = false,
    _Social? social,
    Stream<List<FriendRequestEntity>>? requests,
    List<FriendEntity>? friends}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final boundary = GlobalKey();
  final router = GoRouter(initialLocation: '/', routes: [
    GoRoute(path: '/', builder: (_, __) => screen),
    GoRoute(
        path: '/profile_setup',
        builder: (_, __) => const Scaffold(body: Text('Apple profile setup'))),
    GoRoute(
        path: '/lobby',
        builder: (_, __) => const Scaffold(body: Text('Saved dashboard'))),
  ]);
  addTearDown(router.dispose);
  final theme = ThemeData.dark(useMaterial3: true).copyWith(
      textTheme: ThemeData.dark().textTheme.apply(fontFamily: 'MafiaInter'),
      iconTheme: const IconThemeData(color: Color(0xFFFEF0E6)));
  await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        socialRepositoryProvider.overrideWithValue(social ?? _Social()),
        friendsStreamProvider.overrideWith((ref) => Stream.value(friends ?? _friends)),
        pendingRequestsStreamProvider
            .overrideWith((ref) => requests ?? Stream.value(<FriendRequestEntity>[])),
      ],
      child: RepaintBoundary(
          key: boundary,
          child: useRouter
              ? MaterialApp.router(
                  debugShowCheckedModeBanner: false,
                  theme: theme,
                  routerConfig: router,
                  builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.linear(textScale)),
                      child: child!))
              : MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: theme,
                  home: screen,
                  builder: (context, child) => MediaQuery(
                      data: MediaQuery.of(context)
                          .copyWith(textScaler: TextScaler.linear(textScale)),
                      child: child!)))));
  await tester.runAsync(() async {
    for (final asset in [
      AppAssets.background,
      AppAssets.logo,
      AppAssets.characters,
      AppAssets.avatars,
      AppAssets.joinRoom,
      AppAssets.createRoom,
      AppAssets.party
    ]) {
      await precacheImage(
          AssetImage(asset), tester.element(find.byType(MaterialApp)));
    }
  });
  await tester.pumpAndSettle();
  return boundary;
}

Future<void> _preview(WidgetTester tester, GlobalKey key, String name) async {
  if (!const bool.fromEnvironment('UI_PREVIEWS')) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage();
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('/tmp/mafia-first-row-previews')
      ..createSync(recursive: true);
    File('${directory.path}/$name.png')
        .writeAsBytesSync(bytes!.buffer.asUint8List());
    image.dispose();
  });
  await tester.pump();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the Google button opens the dashboard for a returning profile',
      (tester) async {
    final auth = _Auth();
    await _pump(tester, const AuthScreen(), auth, useRouter: true);
    await tester.tap(find.text('Sign In With Google'));
    await tester.pumpAndSettle();
    expect(auth.googleSignIns, 1);
    expect(find.text('Saved dashboard'), findsOneWidget);
  });

  testWidgets('Apple sign-in is visible only on iOS', (tester) async {
    await _pump(tester, const AuthScreen(), _Auth());
    expect(
        find.text('Sign In With Apple'),
        defaultTargetPlatform == TargetPlatform.iOS
            ? findsOneWidget
            : findsNothing);
  }, variant: TargetPlatformVariant.all());

  for (final completed in [true, false]) {
    testWidgets('Apple routes a profile with setup complete=$completed',
        (tester) async {
      final auth = _Auth();
      auth.user = auth.user.copyWith(profileSetupComplete: completed);
      await _pump(tester, const AuthScreen(), auth, useRouter: true);
      await tester.tap(find.text('Sign In With Apple'));
      await tester.pumpAndSettle();
      expect(auth.appleSignIns, 1);
      expect(auth.googleSignIns, 0);
      expect(find.text(completed ? 'Saved dashboard' : 'Apple profile setup'),
          findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  }

  testWidgets('Apple cancellation stays on sign-in without an error',
      (tester) async {
    final auth = _Auth()..appleError = FirebaseAuthException(code: 'canceled');
    await _pump(tester, const AuthScreen(), auth, useRouter: true);
    await tester.tap(find.text('Sign In With Apple'));
    await tester.pumpAndSettle();
    expect(find.byType(AuthScreen), findsOneWidget);
    expect(find.textContaining('Couldn’t'), findsNothing);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Apple network errors show feedback and allow a retry',
      (tester) async {
    final auth = _Auth()
      ..appleError = FirebaseAuthException(code: 'network-request-failed');
    await _pump(tester, const AuthScreen(), auth, useRouter: true);
    await tester.tap(find.text('Sign In With Apple'));
    await tester.pumpAndSettle();
    expect(find.text('Check your connection and try signing in again.'),
        findsOneWidget);
    auth.appleError = null;
    await tester.tap(find.text('Sign In With Apple'));
    await tester.pumpAndSettle();
    expect(find.text('Saved dashboard'), findsOneWidget);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('active invites fill the route and provide a close action',
      (tester) async {
    await _pump(tester, const LobbyScreen(), _Auth());
    await tester.tap(find.byTooltip('Active invitations'));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(AppSheet)).height, closeTo(956, 1));
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AppSheet), findsNothing);
  });

  testWidgets('dashboard shows empty agent slots and opens the profile popup',
      (tester) async {
    final auth = _Auth();
    final updates = StreamController<UserEntity?>.broadcast();
    addTearDown(updates.close);
    final social = _Social()..presence[auth.user.uid] = updates.stream;
    await _pump(tester, const LobbyScreen(), auth, friends: [], social: social);
    for (var slot = 0; slot < 5; slot++) {
      expect(find.byKey(ValueKey('empty-agent-$slot')), findsOneWidget);
    }
    expect(find.text('Find your fellow agents'), findsNothing);
    await tester.tap(find.descendant(
        of: find.byType(ProfileHeader), matching: find.text('Hamza')));
    await tester.pumpAndSettle();
    expect(find.byType(UserProfileDialog), findsOneWidget);
    expect(find.text('Edit Profile'), findsOneWidget);
    updates.add(auth.user.copyWith(
        gamesPlayed: 12, wins: 7, winsAsMafia: 3, winsAsCitizen: 4));
    await tester.pumpAndSettle();
    final profile = tester.widget<UserProfileDialog>(find.byType(UserProfileDialog));
    expect(profile.gamesPlayed, 12);
    expect(profile.winAsMafia, 3);
    expect(profile.winAsCitizen, 4);
    expect(profile.winRatio, '58%');
    expect(find.byType(ProfileSetupScreen), findsNothing);
  });

  testWidgets('another agent’s profile shows their faction wins',
      (tester) async {
    final friend = UserEntity(
      uid: 'other-agent',
      displayName: 'PandaRed',
      avatarUrl: 'avatar_7',
      createdAt: DateTime(2026),
      gamesPlayed: 9,
      wins: 5,
      winsAsMafia: 2,
      winsAsCitizen: 3,
    );
    final social = _Social()..presence[friend.uid] = Stream.value(friend);
    await _pump(tester, Builder(builder: (context) {
      return Scaffold(
        body: TextButton(
          onPressed: () => UserProfileDialog.showAgent(
            context,
            uid: friend.uid,
            displayName: friend.displayName,
            avatarUrl: friend.avatarUrl,
          ),
          child: const Text('Open agent profile'),
        ),
      );
    }), _Auth(), social: social);
    await tester.tap(find.text('Open agent profile'));
    await tester.pumpAndSettle();

    final profile =
        tester.widget<UserProfileDialog>(find.byType(UserProfileDialog));
    expect(profile.gamesPlayed, 9);
    expect(profile.winAsMafia, 2);
    expect(profile.winAsCitizen, 3);
    expect(profile.winRatio, '56%');
  });

  testWidgets('Requests badge clears only when the pending list is viewed',
      (tester) async {
    final requests = StreamController<List<FriendRequestEntity>>();
    addTearDown(requests.close);
    await _pump(tester, const SocialScreen(), _Auth(), requests: requests.stream);

    FriendRequestEntity request(String id) => FriendRequestEntity(
          id: id,
          senderId: id,
          senderDisplayName: id,
          senderAvatarUrl: 'avatar_16',
          receiverId: 'self',
          createdAt: DateTime(2026),
        );
    requests.add([request('First Agent'), request('Second Agent')]);
    await tester.pumpAndSettle();
    expect(find.text('2'), findsOneWidget);
    expect(find.text('First Agent'), findsNothing);

    await tester.tap(find.text('Requests'));
    await tester.pumpAndSettle();
    expect(find.text('2'), findsNothing);
    expect(find.text('First Agent'), findsOneWidget);
    expect(find.text('Second Agent'), findsOneWidget);

    await tester.tap(find.text('Friends'));
    requests.add([
      request('First Agent'),
      request('Second Agent'),
      request('Third Agent'),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);
  });

  testWidgets('An existing friend has no Add Friend action in search or profile',
      (tester) async {
    final social = _Social()
      ..searchResults = [
        UserEntity(
          uid: _friends.first.uid,
          displayName: _friends.first.displayName,
          avatarUrl: _friends.first.avatarUrl,
          createdAt: DateTime(2026),
        ),
      ];
    await _pump(tester, const SocialScreen(), _Auth(), social: social);
    await tester.enterText(find.byType(TextField), 'Agent');
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(find.text('Friends'), findsNWidgets(2));
    expect(find.text('Add Friend'), findsNothing);

    await tester.tap(find.text('AgentX'));
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byType(UserProfileDialog),
        matching: find.text('Friends'),
      ),
      findsOneWidget,
    );
    expect(find.text('Add Friend'), findsNothing);
  });

  setUpAll(() async {
    await (FontLoader('MafiaInter')
          ..addFont(rootBundle.load('assets/fonts/Inter.ttf')))
        .load();
    await (FontLoader('MaterialIcons')
          ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf')))
        .load();
  });

  for (final size in [
    const Size(320, 640),
    const Size(440, 956),
    const Size(800, 1024)
  ]) {
    for (final entry in <String, Widget Function()>{
      'login': () => const AuthScreen(),
      'profile': () => const ProfileSetupScreen(),
      'dashboard': () => const LobbyScreen(),
      'network': () => const SocialScreen(),
    }.entries) {
      testWidgets('${entry.key} fits ${size.width.toInt()}px without overflow',
          (tester) async {
        final boundary =
            await _pump(tester, entry.value(), _Auth(), size: size);
        expect(tester.takeException(), isNull);
        await _preview(tester, boundary, '${entry.key}_${size.width.toInt()}');
      });
    }
  }

  testWidgets(
      'profile requires a name and saves trimmed input before navigating',
      (tester) async {
    final auth = _Auth();
    await _pump(tester, const ProfileSetupScreen(), auth, useRouter: true);
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Please enter your name to continue.'), findsOneWidget);
    expect(auth.saves, 0);
    await tester.enterText(find.byType(TextField), '  Hamza Ali  ');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(auth.user.displayName, 'Hamza Ali');
    expect(auth.saves, 1);
    expect(find.text('Saved dashboard'), findsOneWidget);
  });

  testWidgets('failed profile save preserves name and avatar for retry',
      (tester) async {
    final auth = _Auth()..failSave = true;
    await _pump(tester, const ProfileSetupScreen(), auth, useRouter: true);
    await tester.tap(find.byKey(const ValueKey('avatar_4')));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'New name');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Couldn’t save your profile. Please try again.'),
        findsOneWidget);
    expect(find.text('Saved dashboard'), findsNothing);
    expect(find.text('New name'), findsOneWidget);
    auth.failSave = false;
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(auth.user.avatarUrl, 'avatar_4');
    expect(find.text('Saved dashboard'), findsOneWidget);
  });

  testWidgets('profile editor preserves current values and returns after save',
      (tester) async {
    final auth = _Auth();
    await _pump(
        tester, ProfileSetupScreen(user: auth.user, isEditing: true), auth,
        useRouter: true);
    expect(find.text('Hamza'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Updated name');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(auth.user.avatarUrl, 'avatar_16');
    expect(auth.user.displayName, 'Updated name');
    expect(find.text('Saved dashboard'), findsOneWidget);
  });

  testWidgets('large text and keyboard do not overflow profile or network',
      (tester) async {
    await _pump(tester, const ProfileSetupScreen(), _Auth(),
        size: const Size(320, 640), textScale: 1.5);
    tester.view.viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Continue'));
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    await _pump(tester, const SocialScreen(), _Auth(),
        size: const Size(320, 640), textScale: 1.5);
    expect(tester.takeException(), isNull);
  });

  for (final type in ProfileDialogType.values) {
    testWidgets('profile dialog ${type.name} fits a small phone',
        (tester) async {
      final boundary = await _pump(
          tester,
          Scaffold(
              body: Center(
                  child: Dialog(
                      backgroundColor: Colors.transparent,
                      child: SingleChildScrollView(
                          child: UserProfileDialog(
                              displayName: 'Rayven',
                              avatarUrl: 'avatar_11',
                              type: type,
                              onPrimaryAction: () {},
                              onSecondaryAction: () {}))))),
          _Auth(),
          size: const Size(320, 640),
          textScale: 1.5);
      expect(tester.takeException(), isNull);
      await _preview(tester, boundary, 'dialog_${type.name}_320');
    });
  }

  testWidgets('friend invitations search real friends and mark sent once',
      (tester) async {
    final social = _Social();
    await _pump(
        tester,
        const Scaffold(
            body: Center(
                child: Dialog(
                    backgroundColor: Colors.transparent,
                    child: InviteFriendsDialog(
                        roomId: 'room', roomCode: 'ABC123')))),
        _Auth(),
        social: social);
    await tester.enterText(find.byType(TextField), 'rayven');
    await tester.pump();
    expect(find.text('Rayven'), findsOneWidget);
    expect(find.text('AgentX'), findsNothing);
    await tester.tap(find.text('Invite'));
    await tester.pumpAndSettle();
    expect(find.text('Invited'), findsOneWidget);
    await tester.tap(find.text('Invited'));
    await tester.pumpAndSettle();
    expect(social.invitesSent, 1);
  });

  testWidgets('failed invitation stays available for retry', (tester) async {
    final social = _Social()..failInvite = true;
    await _pump(
        tester,
        const Scaffold(
            body: Center(
                child: Dialog(
                    backgroundColor: Colors.transparent,
                    child: InviteFriendsDialog(
                        roomId: 'room', roomCode: 'ABC123')))),
        _Auth(),
        social: social);
    await tester.enterText(find.byType(TextField), 'rayven');
    await tester.pump();
    await tester.tap(find.text('Invite'));
    await tester.pumpAndSettle();
    expect(find.text('Couldn’t send the invitation. Please try again.'),
        findsOneWidget);
    expect(find.text('Invite'), findsOneWidget);
    social.failInvite = false;
    await tester.tap(find.text('Invite'));
    await tester.pumpAndSettle();
    expect(social.invitesSent, 2);
    expect(find.text('Invited'), findsOneWidget);
  });

  testWidgets('larger text fits login and dashboard on a small phone',
      (tester) async {
    await _pump(tester, const AuthScreen(), _Auth(),
        size: const Size(320, 640), textScale: 1.5);
    expect(tester.takeException(), isNull);
    await _pump(tester, const LobbyScreen(), _Auth(),
        size: const Size(320, 640), textScale: 1.5);
    expect(tester.takeException(), isNull);
  });

  testWidgets('presence distinguishes a pushed lobby from a live match',
      (tester) async {
    final social = _Social();
    final auth = _Auth();
    final rooms = StreamController<GameRoomEntity?>.broadcast();
    addTearDown(rooms.close);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const SizedBox.shrink()),
      GoRoute(path: '/game/:id', builder: (_, __) => const SizedBox.shrink()),
    ]);
    addTearDown(router.dispose);
    final lobby = GameRoomEntity(
      roomId: 'room',
      code: 'ABC123',
      hostId: auth.user.uid,
      createdAt: DateTime(2026),
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        socialRepositoryProvider.overrideWithValue(social),
        activeRoomStreamProvider('room').overrideWith((ref) => rooms.stream),
        roomPlayersStreamProvider('room').overrideWith((ref) => Stream.value([
              RoomPlayerEntity(
                userId: auth.user.uid,
                displayName: auth.user.displayName,
                avatarUrl: '',
                slotIndex: 0,
                joinedAt: DateTime(2026),
              ),
            ])),
      ],
      child: AgentPresencePublisher(
        router: router,
        child: MaterialApp.router(routerConfig: router),
      ),
    ));
    await tester.pumpAndSettle();
    expect(social.publishedPresence, ['online']);

    unawaited(router.push<void>('/game/room'));
    await tester.pumpAndSettle();
    rooms.add(lobby);
    await tester.pumpAndSettle();
    expect(social.publishedPresence, ['online']);

    rooms.add(lobby.copyWith(status: GameRoomStatus.inGame));
    await tester.pumpAndSettle();
    expect(social.publishedPresence, ['online', 'in_game']);

    rooms.add(lobby.copyWith(status: GameRoomStatus.completed));
    await tester.pumpAndSettle();
    expect(social.publishedPresence, ['online', 'in_game', 'online']);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Agent Network updates and expires friend presence live',
      (tester) async {
    final friend = _friends.first;
    final updates = StreamController<UserEntity?>.broadcast();
    addTearDown(updates.close);
    final social = _Social()..presence[friend.uid] = updates.stream;
    await _pump(tester, const SocialScreen(), _Auth(),
        social: social, friends: [friend]);
    await tester.tap(find.text('Friends'));
    await tester.pump();

    UserEntity profile(String status, DateTime lastActive) => UserEntity(
          uid: friend.uid,
          displayName: friend.displayName,
          avatarUrl: friend.avatarUrl,
          createdAt: DateTime(2026),
          userStatus: status,
          lastActive: lastActive,
        );

    updates.add(profile('online', DateTime.now()));
    await tester.pump();
    expect(find.text('Online'), findsOneWidget);
    updates.add(profile('in_game', DateTime.now().subtract(
        const Duration(minutes: 1, seconds: 40))));
    await tester.pump();
    expect(find.text('In game'), findsOneWidget);
    await tester.pump(const Duration(seconds: 21));
    expect(find.text('Offline'), findsOneWidget);
  });

  testWidgets('a pending profile blocks direct lobby navigation',
      (tester) async {
    final auth = _Auth()
      ..user = UserEntity(
          uid: 'self',
          displayName: 'Agent_self',
          avatarUrl: '',
          createdAt: DateTime(2026));
    tester.view.physicalSize = const Size(440, 956);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(auth)]);
    addTearDown(container.dispose);
    final router = container.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child:
            MaterialApp.router(routerConfig: router, theme: ThemeData.dark())));
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(ProfileSetupScreen), findsOneWidget);
    router.go('/lobby');
    await tester.pumpAndSettle();
    expect(find.byType(ProfileSetupScreen), findsOneWidget);
    expect(router.routeInformationProvider.value.uri.path, '/profile_setup');
  });

  testWidgets('profile save ignores repeat taps while pending', (tester) async {
    final auth = _Auth()..saveGate = Completer<void>();
    await _pump(tester, const ProfileSetupScreen(), auth, useRouter: true);
    await tester.enterText(find.byType(TextField), 'Hamza');
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pump();
    await tester.tap(find.byType(CircularProgressIndicator));
    await tester.pump();
    expect(auth.saves, 1);
    auth.saveGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Saved dashboard'), findsOneWidget);
  });

  test(
      'generated defaults need setup; existing named profiles remain compatible',
      () {
    final user = _Auth().user;
    expect(hasCompletedProfile(user), isTrue);
    expect(
        hasCompletedProfile(user.copyWith(
            displayName: 'Agent47',
            avatarUrl: 'https://api.dicebear.com/avatar.svg')),
        isFalse);
    expect(
        hasCompletedProfile(user.copyWith(
            displayName: 'Existing agent',
            avatarUrl: 'https://example.com/avatar.png')),
        isTrue);
  });
}
