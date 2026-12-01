import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/widgets/design/app_icon.dart';
import '../../../core/widgets/design/app_dialog.dart';
import '../../../core/widgets/design/app_sheet.dart';
import '../../../core/widgets/design/mafia_page.dart';
import '../../../core/widgets/app_button.dart';
import '../domain/room_access_error.dart';
import '../domain/game_phase_timing.dart';
import '../../audio/providers/audio_providers.dart';
import '../../audio/livekit_audio_service.dart';
import 'widgets/elimination_decision_dialog.dart';
import 'widgets/game_results_view.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../social/presentation/providers/social_providers.dart';
import '../../social/presentation/widgets/invite_friends_dialog.dart';
import '../../social/presentation/widgets/user_profile_dialog.dart';
import '../domain/entities/game_room_entity.dart';
import 'providers/game_providers.dart';
import 'widgets/night_game_view.dart';
import 'widgets/day_game_view.dart';
import 'widgets/room_lobby_view.dart';
import 'widgets/room_briefing_view.dart';
import 'widgets/animated_unread_badge.dart';
import 'widgets/game_chat_drawer.dart';

class GameScreen extends ConsumerStatefulWidget {
  final String gameId;

  const GameScreen({super.key, required this.gameId});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  Timer? _countdownTimer;

  int _unreadChatCount = 0;
  bool _isChatDrawerOpen = false;
  bool _roomSessionStarted = false;
  ({bool alive, bool ghost})? _voiceState;
  Future<void> _voiceTransition = Future.value();
  bool _confirmingLeave = false;
  DateTime? _narratedMafiaDeadline;
  final List<StreamSubscription?> _chatSubs = [];
  Set<String> _activeSubChannels = {};

  @override
  void initState() {
    super.initState();
    _startTimerTicker();
  }

  void _updateChatSubscriptions(PlayerRole? myRole, bool isAlive) {
    final Set<String> targetChannels = {'public'};
    if (myRole == PlayerRole.mafia) {
      targetChannels.add('mafia');
    }
    if (!isAlive) {
      targetChannels.add('ghost');
    }

    if (_activeSubChannels.length == targetChannels.length &&
        _activeSubChannels.containsAll(targetChannels)) {
      return;
    }

    for (final sub in _chatSubs) {
      sub?.cancel();
    }
    _chatSubs.clear();
    _activeSubChannels = Set.from(targetChannels);

    try {
      final chatRepo = ref.read(gameRepositoryProvider);

      for (final channel in targetChannels) {
        int lastCount = -1;
        _chatSubs.add(
          chatRepo
              .getMultiChannelChatStream(
                  roomId: widget.gameId, channel: channel)
              .listen((msgs) {
            if (lastCount >= 0) {
              if (!_isChatDrawerOpen && msgs.length > lastCount) {
                if (mounted) {
                  setState(() {
                    _unreadChatCount += (msgs.length - lastCount);
                  });
                }
              }
            }
            lastCount = msgs.length;
          }),
        );
      }
    } catch (_) {}
  }

  void _syncRoomVoice(GameRoomEntity room, RoomPlayerEntity player) {
    final ghost =
        room.status == GameRoomStatus.inGame && player.canSpeakInGhostVoice;
    final ghostAudio =
        ghost ? ref.watch(ghostAudioServiceProvider(widget.gameId)) : null;
    final next = (alive: player.isAlive, ghost: ghost);
    final previous = _voiceState;
    if (previous == next ||
        room.status == GameRoomStatus.completed && previous == null) return;
    _voiceState = next;

    // Order death, rematch, and joins so a stale transition cannot open a mic.
    _voiceTransition = _voiceTransition.then((_) async {
      if (!mounted || _voiceState != next) return;
      final main = ref.read(liveKitAudioServiceProvider);
      try {
        if (previous?.alive == false && next.alive) {
          // A rematch needs a fresh main token after the server revoked publish.
          await main.disconnect();
        }
        if (!next.alive && main.isConnected) {
          await main.setMicrophoneEnabled(false);
        }
        if (!mounted || _voiceState != next) return;
        if (room.status != GameRoomStatus.completed &&
            (previous == null || !main.isConnected)) {
          await main.joinRoomAudio(widget.gameId, enableMicrophone: next.alive);
        }
      } catch (error, stack) {
        _reportVoiceFailure(error, stack);
      }

      if (!mounted || _voiceState != next || ghostAudio == null) return;
      try {
        // The Ghost token endpoint revokes main-room publishing before issuing
        // the token, including if the local main microphone stop failed.
        await ghostAudio.joinRoomAudio(widget.gameId);
      } catch (error, stack) {
        _reportVoiceFailure(error, stack);
      }
    });
  }

  void _reportVoiceFailure(Object error, StackTrace stack) {
    debugPrint('Room voice transition failed: ${error.runtimeType}\n$stack');
    if (mounted) {
      ref.read(roomInlineFeedbackProvider(widget.gameId).notifier).state =
          roomAudioErrorMessage(error);
    }
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    for (final sub in _chatSubs) {
      sub?.cancel();
    }
    super.dispose();
  }

  void _startTimerTicker() {
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_roomSessionStarted) return;
      final room =
          ref.read(activeRoomStreamProvider(widget.gameId)).valueOrNull;
      if (room == null || room.status != GameRoomStatus.inGame) return;

      final now = DateTime.now();
      final deadline = room.phaseEndTime;
      if (room.phase == GamePhase.nightMafia &&
          deadline != null &&
          _narratedMafiaDeadline != deadline &&
          GamePhaseTiming.secondsUntil(
                  deadline.subtract(GamePhaseTiming.nightAction), now) ==
              0) {
        _narratedMafiaDeadline = deadline;
        _playPhaseNarration(GamePhase.nightMafia, null);
      }
      final expired = deadline == null
          ? room.isSunrisePending
          : GamePhaseTiming.secondsUntil(deadline, now) == 0;
      final currentUser = ref.read(authRepositoryProvider).currentUser;
      if (expired &&
          room.hostId == currentUser?.uid &&
          !ref.read(gameControllerProvider).isLoading) {
        ref
            .read(gameControllerProvider.notifier)
            .advanceGamePhase(widget.gameId);
      }
    });
  }

  void _playPhaseNarration(GamePhase phase, String? winningFaction) {
    final moderator = ref.read(elevenLabsModeratorServiceProvider);
    final script = moderator.getPhaseNarrationScript(phase,
        winningFaction: winningFaction);
    ref.read(narratorPlayerServiceProvider).playNarrationScript(script);
  }

  Future<void> _leaveRoom() async {
    if (_confirmingLeave || ref.read(gameControllerProvider).isLoading) return;
    _confirmingLeave = true;
    try {
      final inLobby = ref
              .read(activeRoomStreamProvider(widget.gameId))
              .valueOrNull
              ?.status ==
          GameRoomStatus.lobby;
      final confirm = !inLobby ||
          await AppDialog.confirm(
                context,
                title: 'Leave Room?',
                message: 'Are you sure you want to exit this game lobby?',
                action: 'Leave',
              ) ==
              true;

      if (!mounted || !confirm || ref.read(gameControllerProvider).isLoading) {
        return;
      }
      await ref.read(gameControllerProvider.notifier).leaveRoom(widget.gameId);
      if (!mounted) return;
      final failure = ref.read(gameControllerProvider).error;
      if (failure != null) {
        ref.read(roomInlineFeedbackProvider(widget.gameId).notifier).state =
            failure is RoomAccessError
                ? failure.message
                : 'Couldn’t leave the room. Please try again.';
        return;
      }
      try {
        await ref.read(liveKitAudioServiceProvider).disconnect();
      } catch (error, stackTrace) {
        debugPrint('Could not disconnect room audio: $error\n$stackTrace');
      }
      if (mounted) context.go('/lobby');
    } finally {
      _confirmingLeave = false;
    }
  }

  Future<void> _backFromRoom() async {
    final room = ref.read(activeRoomStreamProvider(widget.gameId)).valueOrNull;
    if (room?.status == GameRoomStatus.completed) {
      await ref
          .read(gameControllerProvider.notifier)
          .resetRoomToLobby(widget.gameId);
    } else {
      await _leaveRoom();
    }
  }

  Future<void> _copyCode(String code) async {
    try {
      await Clipboard.setData(ClipboardData(text: code));
    } catch (error, stackTrace) {
      debugPrint('Could not copy room code: $error\n$stackTrace');
    }
  }

  void _openMultiChannelChatDrawer(PlayerRole? myRole, bool isAlive) {
    setState(() {
      _unreadChatCount = 0;
      _isChatDrawerOpen = true;
    });

    AppSheet.show<void>(
      context,
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom,
        ),
        child: GameChatDrawer(
          roomId: widget.gameId,
          myRole: myRole,
          isAlive: isAlive,
        ),
      ),
    ).whenComplete(() {
      if (mounted) setState(() => _isChatDrawerOpen = false);
    });
  }

  void _showPlayerActionDialog(RoomPlayerEntity player, PlayerRole? role) {
    final currentUid = ref.read(authRepositoryProvider).currentUser?.uid;
    UserProfileDialog.showAgent(
      context,
      uid: player.userId,
      displayName: player.displayName,
      avatarUrl: player.avatarUrl,
      roleLabel: role == null ? null : 'Role: ${role.title}',
      type: player.userId == currentUid
          ? ProfileDialogType.ownProfile
          : ProfileDialogType.newUser,
      onPrimaryAction: player.userId == currentUid
          ? null
          : () async {
              final repository = ref.read(socialRepositoryProvider);
              try {
                await repository.sendFriendRequestToPlayer(player);
              } catch (error, stackTrace) {
                debugPrint(
                    'Could not send a friend request: $error\n$stackTrace');
                if (mounted) {
                  ref
                      .read(roomInlineFeedbackProvider(widget.gameId).notifier)
                      .state = 'Couldn’t send the friend request.';
                }
              }
            },
    );
  }

  void _showInviteFriendsSheet(GameRoomEntity room) {
    InviteFriendsDialog.show(context, roomId: room.roomId, roomCode: room.code);
  }

  Widget _roomAccessMessage(String message, {VoidCallback? onRetry}) =>
      Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(message, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              AppButton(
                text: onRetry == null ? 'Return to Lobby' : 'Try Again',
                onPressed: onRetry ?? () => context.go('/lobby'),
              ),
            ]),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          final uid = ref.read(authRepositoryProvider).currentUser?.uid;
          final isMember = ref
                  .read(roomPlayersStreamProvider(widget.gameId))
                  .valueOrNull
                  ?.any((player) => player.userId == uid) ==
              true;
          if (isMember) {
            _backFromRoom();
          } else {
            context.go('/lobby');
          }
        },
        child: _buildRoom(context),
      );

  Widget _buildRoom(BuildContext context) {
    ref.listen<AsyncValue<GameRoomEntity?>>(
      activeRoomStreamProvider(widget.gameId),
      (prev, next) {
        final prevPhase = prev?.value?.phase;
        final nextPhase = next.value?.phase;
        if (_roomSessionStarted &&
            nextPhase != null &&
            prevPhase != nextPhase &&
            nextPhase != GamePhase.nightMafia) {
          _playPhaseNarration(nextPhase, next.value?.winningFaction);
        }
      },
    );

    final roomAsync = ref.watch(activeRoomStreamProvider(widget.gameId));
    final playersAsync = ref.watch(roomPlayersStreamProvider(widget.gameId));
    final myRoleAsync = ref.watch(myRoleStreamProvider(widget.gameId));
    final votesAsync = ref.watch(roomVotesStreamProvider(widget.gameId));
    final actionsAsync = ref.watch(roomActionsStreamProvider(widget.gameId));
    final activeSpeakersAsync = ref.watch(activeSpeakersProvider);
    final activeSpeakerIds = activeSpeakersAsync.value ?? {};
    final currentUser = ref.watch(authRepositoryProvider).currentUser;

    final myRoleObj = myRoleAsync.value;
    final myRole = myRoleObj?.role;

    final players = playersAsync.value ?? [];
    final myPlayer = players.cast<RoomPlayerEntity?>().firstWhere(
          (p) => p?.userId == currentUser?.uid,
          orElse: () => null,
        );
    final isAlive = myPlayer?.isAlive ?? true;

    final room = roomAsync.valueOrNull;
    if (roomAsync.asData != null && room == null) {
      return _roomAccessMessage(RoomAccessError.missing.message);
    }
    if (myPlayer?.eliminationType == 'disconnected') {
      return _roomAccessMessage('You disconnected from this game.');
    }
    if (room != null && playersAsync.asData != null && myPlayer == null) {
      return _roomAccessMessage(players.isEmpty
          ? RoomAccessError.missing.message
          : 'Join this room with its code before opening it.');
    }
    if (room != null && myPlayer != null) {
      _updateChatSubscriptions(myRole, isAlive);
      _syncRoomVoice(room, myPlayer);
      if (!_roomSessionStarted && room.status != GameRoomStatus.completed) {
        _roomSessionStarted = true;
      }
    }
    final action = ref.watch(gameControllerProvider);
    if (room?.status == GameRoomStatus.lobby) {
      return RoomLobbyView(
          room: room!,
          players: playersAsync,
          currentUid: currentUser?.uid,
          action: action,
          unreadCount: _unreadChatCount,
          onLeave: _leaveRoom,
          onCopy: () => _copyCode(room.code),
          onInvite: () => _showInviteFriendsSheet(room),
          onChat: () => _openMultiChannelChatDrawer(myRole, isAlive),
          onMarkReady: () => ref
              .read(gameControllerProvider.notifier)
              .markLobbyReady(widget.gameId),
          onStart: () => ref
              .read(gameControllerProvider.notifier)
              .startGame(widget.gameId),
          onRetry: () =>
              ref.invalidate(roomPlayersStreamProvider(widget.gameId)),
          onPlayerTap: (player) => _showPlayerActionDialog(player, null));
    }
    // Results own the full page so the winner sits at the top safe inset.
    if (room != null &&
        (room.status == GameRoomStatus.completed ||
            room.phase == GamePhase.gameOver)) {
      return GameResultsView(
        room: room,
        players: playersAsync,
        returningToLobby: action.isLoading,
        lobbyError: action.hasError
            ? 'Could not reopen this room. Please try again.'
            : null,
        onExit: _backFromRoom,
        onRetry: () => ref.invalidate(roomPlayersStreamProvider(widget.gameId)),
      );
    }

    final now = ref.watch(gameClockProvider).valueOrNull ?? DateTime.now();
    final briefingSeconds = room?.phase == GamePhase.nightMafia
        ? GamePhaseTiming.secondsUntil(
            room?.phaseEndTime?.subtract(GamePhaseTiming.nightAction), now)
        : 0;
    final decision = room?.voteElimination;
    if (decision != null && briefingSeconds > 0) {
      // The server deadline holds the full night action window until this ends.
      return Stack(
        fit: StackFit.expand,
        children: [
          const MafiaPage(child: SizedBox.shrink()),
          const ModalBarrier(color: Colors.black38, dismissible: false),
          EliminationDecisionDialog(
            decision: decision,
            players: playersAsync.valueOrNull ?? const [],
          ),
        ],
      );
    }
    final sunriseSeconds = GamePhaseTiming.secondsUntil(
        room?.sunriseEndTime ??
            GamePhaseTiming.legacySunriseEnd(room?.phaseEndTime),
        now);
    final showSunrise = room?.phase == GamePhase.dayDiscussion &&
        (room!.isSunrisePending || sunriseSeconds > 0);
    if (room?.status == GameRoomStatus.inGame &&
        (room?.phase == GamePhase.dayVoting ||
            (room?.phase == GamePhase.dayDiscussion && !showSunrise))) {
      return DayGameView(
          room: room!,
          players: playersAsync,
          votes: votesAsync,
          currentUid: currentUser?.uid,
          speakers: activeSpeakerIds,
          seconds: GamePhaseTiming.secondsUntil(room.phaseEndTime, now),
          actionFailed: action.hasError,
          onLeave: _leaveRoom,
          onChat: () => _openMultiChannelChatDrawer(myRole, isAlive),
          unreadCount: _unreadChatCount,
          onRetryPlayers: () =>
              ref.invalidate(roomPlayersStreamProvider(widget.gameId)),
          onAdvance: room.hostId == currentUser?.uid && !action.isLoading
              ? () => ref
                  .read(gameControllerProvider.notifier)
                  .advanceGamePhase(widget.gameId)
              : null);
    }

    if (room?.status == GameRoomStatus.inGame &&
        room?.phase == GamePhase.nightMafia &&
        briefingSeconds > 0) {
      return RoomBriefingView(
          room: room!,
          players: playersAsync,
          currentUid: currentUser?.uid,
          speakers: activeSpeakerIds,
          seconds: briefingSeconds,
          unreadCount: _unreadChatCount,
          onLeave: _leaveRoom,
          onChat: () => _openMultiChannelChatDrawer(myRole, isAlive),
          onRetry: () =>
              ref.invalidate(roomPlayersStreamProvider(widget.gameId)));
    }

    final isNight = room?.phase == GamePhase.nightMafia ||
        room?.phase == GamePhase.nightDoctor ||
        room?.phase == GamePhase.nightDetective;
    if (room?.status == GameRoomStatus.inGame && (isNight || showSunrise)) {
      return NightGameView(
          room: room!,
          players: playersAsync,
          role: myRoleAsync,
          actions: actionsAsync,
          currentUid: currentUser?.uid,
          speakers: activeSpeakerIds,
          seconds: showSunrise
              ? (room.phaseEndTime == null
                  ? GamePhaseTiming.sunriseBriefing.inSeconds
                  : sunriseSeconds)
              : GamePhaseTiming.secondsUntil(room.phaseEndTime, now),
          unreadCount: _unreadChatCount,
          onLeave: _leaveRoom,
          onChat: () => _openMultiChannelChatDrawer(myRole, isAlive),
          onRetryPlayers: () =>
              ref.invalidate(roomPlayersStreamProvider(widget.gameId)),
          onAdvance: !showSunrise &&
                  room.hostId == currentUser?.uid &&
                  !action.isLoading
              ? () => ref
                  .read(gameControllerProvider.notifier)
                  .advanceGamePhase(widget.gameId)
              : null);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('MAFIA GAME',
            style: GoogleFonts.cinzel(fontWeight: FontWeight.bold)),
        leading: IconButton(
          icon: const AppIcon(AppGlyph.back),
          onPressed: _backFromRoom,
        ),
        actions: [
          Stack(
            alignment: Alignment.center,
            children: [
              IconButton(
                icon: const AppIcon(AppGlyph.chat, color: Color(0xFFFF1E56)),
                onPressed: () {
                  _openMultiChannelChatDrawer(myRole, isAlive);
                },
                tooltip: 'Game Chat',
              ),
              if (_unreadChatCount > 0)
                Positioned(
                  top: 6,
                  right: 6,
                  child: AnimatedUnreadBadge(
                    count: _unreadChatCount,
                  ),
                ),
            ],
          ),
        ],
      ),
      body: roomAsync.when(
        data: (room) {
          if (room == null) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Room closed or no longer exists.',
                      style: TextStyle(color: Colors.white70)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context.go('/lobby'),
                    child: const Text('RETURN TO LOBBY'),
                  ),
                ],
              ),
            );
          }

          return const Center(child: CircularProgressIndicator());
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(
          child: Text('Error: $err', style: const TextStyle(color: Colors.red)),
        ),
      ),
    );
  }
}
