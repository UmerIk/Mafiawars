import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:my_flutter_app/firebase_options.dart';

import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'features/lobby/presentation/room_invite_join.dart';
import 'features/game/presentation/providers/game_providers.dart';
import 'features/game/domain/room_access_error.dart';
import 'features/social/presentation/widgets/agent_presence_publisher.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: Color(0xFF191024),
    systemNavigationBarIconBrightness: Brightness.light,
  ));

  try {
    await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
);
  } catch (e) {
    debugPrint('Firebase initialization error: $e');
  }

  try {
    // Activate Firebase App Check with debug provider in a separate try-catch block
    await FirebaseAppCheck.instance.activate(
      androidProvider: AndroidProvider.debug,
      appleProvider: AppleProvider.debug,
    );
  } catch (e) {
    debugPrint('Firebase App Check activation error: $e');
  }

  runApp(
    const ProviderScope(
      child: MafiaApp(),
    ),
  );
}

class MafiaApp extends ConsumerStatefulWidget {
  const MafiaApp({super.key});

  @override
  ConsumerState<MafiaApp> createState() => _MafiaAppState();
}

class _MafiaAppState extends ConsumerState<MafiaApp> {
  StreamSubscription<RemoteMessage>? _openedInvites;
  bool _handlingInvite = false;

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isNotEmpty) {
      _openedInvites = FirebaseMessaging.onMessageOpenedApp.listen(_openInvite);
    }
  }

  Future<void> _openInvite(RemoteMessage message) async {
    final roomId = message.data['roomId'];
    final code = message.data['roomCode'];
    if (!mounted ||
        _handlingInvite ||
        roomId is! String ||
        roomId.isEmpty ||
        code is! String) return;
    final router = ref.read(routerProvider);
    final dialogContext =
        router.routerDelegate.navigatorKey.currentState?.overlay?.context;
    if (dialogContext == null) return;

    _handlingInvite = true;
    try {
      final joined =
          await joinRoomInvite(dialogContext, ref, code: code, roomId: roomId);
      if (!mounted || !dialogContext.mounted) return;
      if (joined != null) {
        router.go('/game/${joined.roomId}');
      } else {
        final error = ref.read(gameControllerProvider).error;
        if (error != null &&
            !(error is RoomAccessError && error.activeRoomId != null)) {
          ScaffoldMessenger.maybeOf(dialogContext)?.showSnackBar(SnackBar(
            content: Text(error is RoomAccessError
                ? error.message
                : 'Couldn’t join this room. Please try again.'),
          ));
        }
      }
    } finally {
      _handlingInvite = false;
    }
  }

  @override
  void dispose() {
    _openedInvites?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    return AgentPresencePublisher(
      router: router,
      child: MaterialApp.router(
        title: 'Mafia Wars',
        theme: AppTheme.darkTheme,
        routerConfig: router,
        debugShowCheckedModeBanner: false,
      ),
    );
  }
}
