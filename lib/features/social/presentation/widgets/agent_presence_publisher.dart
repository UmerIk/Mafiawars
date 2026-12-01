// Created by Hamza Ali on 2026-12-01.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../game/domain/entities/game_room_entity.dart';
import '../../../game/presentation/providers/game_providers.dart';
import '../../domain/entities/agent_presence.dart';
import '../providers/social_providers.dart';

final _presenceRoomProvider =
    StreamProvider.autoDispose.family<String?, GoRouter>((ref, router) {
  return Stream<String?>.multi((output) {
    final delegate = router.routerDelegate;
    void publishRoute() {
      final route = delegate.currentConfiguration;
      final path = route.isEmpty ? '' : route.last.matchedLocation;
      // Async stream delivery avoids rebuilding during Router initialization.
      output.add(path.startsWith('/game/') ? path.substring(6) : null);
    }

    delegate.addListener(publishRoute);
    output.onCancel = () => delegate.removeListener(publishRoute);
    publishRoute();
  }).distinct();
});

/// One user-level writer for the whole app, independent of room documents.
class AgentPresencePublisher extends ConsumerStatefulWidget {
  const AgentPresencePublisher(
      {super.key, required this.router, required this.child});

  final GoRouter router;
  final Widget child;

  @override
  ConsumerState<AgentPresencePublisher> createState() =>
      _AgentPresencePublisherState();
}

class _AgentPresencePublisherState extends ConsumerState<AgentPresencePublisher>
    with WidgetsBindingObserver {
  Timer? _renewal;
  bool _foreground = true;
  bool _writing = false;
  ({String uid, AgentPresence status})? _desired;
  ({String uid, AgentPresence status})? _lastSent;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null ||
        lifecycle == AppLifecycleState.resumed ||
        lifecycle == AppLifecycleState.inactive;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed ||
        state == AppLifecycleState.inactive;
    if (_foreground == foreground) return;
    _foreground = foreground;
    unawaited(_publish(renew: true));
  }

  Future<void> _publish({bool renew = false}) async {
    final desired = _desired;
    if (!mounted || _writing || desired == null) return;
    final next = (
      uid: desired.uid,
      status: _foreground ? desired.status : AgentPresence.offline,
    );
    if (!renew && _lastSent == next) return;
    if (ref.read(authRepositoryProvider).currentUser?.uid != next.uid) return;

    _writing = true;
    try {
      await ref
          .read(socialRepositoryProvider)
          .updateUserPresence(next.status.value);
      _lastSent = next;
    } catch (error, stack) {
      debugPrint('Could not publish agent presence: $error\n$stack');
    } finally {
      _writing = false;
      // Coalesce navigation or lifecycle changes that happened during a write.
      if (mounted &&
          (_desired != desired ||
              (_foreground ? desired.status : AgentPresence.offline) !=
                  next.status)) {
        unawaited(_publish());
      }
    }
  }

  @override
  void dispose() {
    _renewal?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authStateChangesProvider).valueOrNull?.uid;
    final roomId = ref.watch(_presenceRoomProvider(widget.router)).valueOrNull;
    final currentStatus = roomId == null || uid == null
        ? AgentPresence.online
        : _roomStatus(roomId, uid);
    final next = uid == null ? null : (uid: uid, status: currentStatus);
    if (next != _desired) {
      _desired = next;
      if (next == null) {
        _renewal?.cancel();
        _renewal = null;
      } else {
        _renewal ??= Timer.periodic(AgentPresence.renewInterval, (_) {
          if (_foreground) unawaited(_publish(renew: true));
        });
      }
      WidgetsBinding.instance
          .addPostFrameCallback((_) => unawaited(_publish()));
    }
    return widget.child;
  }

  AgentPresence _roomStatus(String roomId, String uid) {
    final room = ref.watch(activeRoomStreamProvider(roomId)).valueOrNull;
    if (room?.status != GameRoomStatus.inGame) return AgentPresence.online;
    final players = ref.watch(roomPlayersStreamProvider(roomId)).valueOrNull;
    return players?.any(
              (player) =>
                  player.userId == uid &&
                  player.eliminationType != 'disconnected',
            ) ==
            true
        ? AgentPresence.inGame
        : AgentPresence.online;
  }
}
