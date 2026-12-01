import '../../social/presentation/providers/unread_friend_requests_provider.dart';
import '../../social/presentation/widgets/friend_request_badge.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../core/widgets/design/app_icon.dart';
import '../../../core/design/app_assets.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/design/agent_avatar.dart';
import '../../../core/widgets/design/app_icon_button.dart';
import '../../../core/widgets/design/app_surface.dart';
import '../../../core/widgets/design/mafia_page.dart';
import '../../../core/widgets/design/profile_header.dart';
import '../../auth/presentation/providers/auth_providers.dart';
import '../../auth/domain/entities/user_entity.dart';
import '../../game/presentation/providers/game_providers.dart';
import '../../game/domain/room_access_error.dart';
import '../../social/presentation/providers/social_providers.dart';
import 'widgets/game_invite_sheet.dart';
import 'room_invite_join.dart';
import '../../social/presentation/widgets/user_profile_dialog.dart';
import '../../auth/presentation/google_sign_in_feedback.dart';
import 'widgets/dashboard_room_card.dart';

class LobbyScreen extends ConsumerStatefulWidget {
  const LobbyScreen({super.key});
  @override
  ConsumerState<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends ConsumerState<LobbyScreen> {
  final _roomCodeController = TextEditingController();
  StreamSubscription? _inviteSub;
  bool _inviteSheetOpen = false;
  bool _enteringDashboard = false;
  bool _checkedLaunchInvite = false;
  bool _pendingInvites = false;
  @override
  void initState() {
    super.initState();
    _initFcmToken();
    Future.microtask(() {
      if (!mounted) return;
      _inviteSub =
          ref.read(socialRepositoryProvider).getGameInvitesStream().listen(
              (invites) {
        if (!mounted) return;
        _pendingInvites = invites.isNotEmpty;
        _showPendingInvites();
      },
              onError: (Object error) =>
                  debugPrint('Invite listener failed: $error'));
    });
  }

  Future<void> _onDashboardVisible() async {
    if (_enteringDashboard || _inviteSheetOpen) return;
    _enteringDashboard = true;
    try {
      if (!_checkedLaunchInvite) {
        _checkedLaunchInvite = true;
        Map<String, dynamic>? invite;
        try {
          if (Firebase.apps.isNotEmpty) {
            invite =
                (await FirebaseMessaging.instance.getInitialMessage())?.data;
          }
        } catch (error, stack) {
          debugPrint('Could not check for a launch invitation: $error\n$stack');
        }
        if (!mounted) return;
        final roomId = invite?['roomId'];
        final code = invite?['roomCode'];
        if (roomId is String && roomId.isNotEmpty && code is String) {
          final joined = await joinRoomInvite(
            context,
            ref,
            code: code,
            roomId: roomId,
            onKeepCurrentMatch: (activeId) => context.go('/game/$activeId'),
          );
          if (!mounted) return;
          if (joined != null) {
            context.go('/game/${joined.roomId}');
            return;
          }
          return;
        }
      }
      if (mounted &&
          (ModalRoute.isCurrentOf(context) ?? true) &&
          Firebase.apps.isNotEmpty &&
          ref.read(authRepositoryProvider).currentUser != null) {
        await ref.read(gameControllerProvider.notifier).leaveActiveRoom();
      }
    } finally {
      _enteringDashboard = false;
      _showPendingInvites();
    }
  }

  Future<void> _initFcmToken() async {
    try {
      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(alert: true, badge: true, sound: true);
      final token = await messaging.getToken();
      if (!mounted) return;
      final user = ref.read(authRepositoryProvider).currentUser;
      if (token != null && user != null) {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set(
            {'fcmToken': token}, SetOptions(merge: true));
      }
    } catch (error) {
      debugPrint('FCM token initialization failed: $error');
    }
  }

  void _showPendingInvites() {
    if (!mounted ||
        !_checkedLaunchInvite ||
        _enteringDashboard ||
        !_pendingInvites ||
        _inviteSheetOpen ||
        !(ModalRoute.isCurrentOf(context) ?? true)) return;
    _pendingInvites = false;
    unawaited(_showInvites());
  }

  Future<void> _showInvites() async {
    if (_inviteSheetOpen) return;
    _inviteSheetOpen = true;
    await GameInviteSheet.show(context);
    _inviteSheetOpen = false;
  }

  @override
  void dispose() {
    _roomCodeController.dispose();
    _inviteSub?.cancel();
    super.dispose();
  }

  void _edit(UserEntity user) =>
      context.push('/profile_setup?edit=true', extra: user);
  void _openProfile(UserEntity user) => UserProfileDialog.showAgent(
        context,
        displayName: user.displayName,
        avatarUrl: user.avatarUrl,
        uid: user.uid,
        initialProfile: user,
        type: ProfileDialogType.ownProfile,
        onPrimaryAction: () => _edit(user),
        onLinkGoogle: user.isAnonymous ? _linkGoogle : null,
      );

  Future<void> _linkGoogle() async {
    final linked =
        await ref.read(authControllerProvider.notifier).signInWithGoogle();
    if (!mounted) return;
    final error = ref.read(authControllerProvider).error;
    if (linked == null && error == null) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(linked != null
          ? 'Google is linked to your profile.'
          : googleSignInFeedback(error)),
    ));
  }

  Future<void> _createRoom() async {
    final room = await ref.read(gameControllerProvider.notifier).createRoom();
    if (mounted && room != null) context.push('/game/${room.roomId}');
  }

  Future<void> _joinRoom() async {
    final code = _roomCodeController.text.trim();
    if (code.length != 6) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a 6-character room code.')));
      return;
    }
    final room = await joinRoomInvite(context, ref, code: code);
    if (mounted && room != null) context.push('/game/${room.roomId}');
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authStateChangesProvider);
    final game = ref.watch(gameControllerProvider);
    final authBusy = ref.watch(authControllerProvider).isLoading;
    final dashboardVisible = ModalRoute.isCurrentOf(context) ?? true;
    ref.listen(gameControllerProvider, (_, next) {
      if (dashboardVisible && next.hasError) {
        final error = next.error;
        if (error is RoomAccessError && error.activeRoomId != null) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(error is RoomAccessError
              ? error.message
              : 'Couldn’t update the room. Please try again.'),
        ));
      }
    });
    return MafiaPage(
        onVisible: (_) => unawaited(_onDashboardVisible()),
        child: user.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Column(children: [
                  const Text('Couldn’t load your profile.',
                      style: AppTypography.uiBody),
                  TextButton(
                      onPressed: () => ref.invalidate(authStateChangesProvider),
                      child: const Text('Try again'))
                ]),
            data: (profile) {
              if (profile == null) return const SizedBox.shrink();
              return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ProfileHeader(
                        name: profile.displayName,
                        avatar: profile.avatarUrl,
                        onEdit: () => _edit(profile),
                        onOpen: () => _openProfile(profile)),
                    const SizedBox(height: 30),
                    Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                              child: _NetworkPreview(
                                  onTap: () => context.push('/social'))),
                          const SizedBox(width: 12),
                          Column(children: [
                            AppIconButton(
                                icon: AppGlyph.invite,
                                label: 'Active invitations',
                                onPressed: _showInvites),
                            const SizedBox(height: 12),
                            AppIconButton(
                                icon: AppGlyph.chat,
                                label: 'Messages',
                                onPressed: () => context.push('/chats'))
                          ]),
                        ]),
                    const SizedBox(height: 30),
                    DashboardRoomCard(
                        title: 'Join Room',
                        artwork: AppAssets.joinRoom,
                        onTap: null,
                        child: AppTextField(
                            controller: _roomCodeController,
                            hintText: 'Room code',
                            maxLength: 6,
                            enabled: !game.isLoading,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp('[a-zA-Z0-9]'))
                            ],
                            textInputAction: TextInputAction.go,
                            onSubmitted: (_) {
                              if (!game.isLoading) _joinRoom();
                            },
                            suffixIcon: game.isLoading
                                ? const Padding(
                                    padding: EdgeInsets.all(14),
                                    child: SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2)))
                                : IconButton(
                                    tooltip: 'Join room',
                                    onPressed: _joinRoom,
                                    icon: const AppIcon(AppGlyph.next,
                                        color: AppColors.figmaPink)))),
                    const SizedBox(height: 12),
                    DashboardRoomCard(
                        title: 'Create a Room',
                        artwork: AppAssets.createRoom,
                        artworkOnRight: true,
                        onTap: game.isLoading ? null : _createRoom),
                    const SizedBox(height: 12),
                    DashboardRoomCard(
                        title: 'In-person Play',
                        artwork: AppAssets.party,
                        onTap: () => context.push('/in_person')),
                    const SizedBox(height: 24),
                    Align(
                        alignment: Alignment.centerRight,
                        child: TextButton.icon(
                            onPressed: authBusy
                                ? null
                                : () => ref
                                    .read(authControllerProvider.notifier)
                                    .signOut(),
                            icon: const AppIcon(AppGlyph.logout, size: 16),
                            label: const Text('Sign out'))),
                  ]);
            }));
  }
}

class _NetworkPreview extends ConsumerWidget {
  const _NetworkPreview({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final friends = ref.watch(friendsStreamProvider);
    final unreadRequests = ref.watch(unreadFriendRequestsProvider);
    return AppSurface(
        radius: 20,
        onTap: onTap,
        padding: const EdgeInsets.all(14),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
              height: 65,
              child: friends.when(
                  data: (items) {
                    final online = items
                        .where((friend) => friend.status == 'online')
                        .take(5)
                        .toList();
                    return Row(children: [
                      for (final friend in online)
                        Expanded(
                          key: ValueKey(friend.uid),
                          child: Column(children: [
                            AgentAvatar(
                                value: friend.avatarUrl,
                                size: 40,
                                online: true),
                            const SizedBox(height: 3),
                            Text(friend.displayName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTypography.uiCaption
                                    .copyWith(fontSize: 9)),
                          ]),
                        ),
                      for (var slot = online.length; slot < 5; slot++)
                        Expanded(
                          key: ValueKey('empty-agent-$slot'),
                          child: const Align(
                            alignment: Alignment.topCenter,
                            child: AgentAvatar(
                                size: 40, label: 'Empty agent slot'),
                          ),
                        ),
                    ]);
                  },
                  loading: () => const Center(
                      child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2))),
                  error: (_, __) => const Text('Open your network',
                      style: AppTypography.uiCaption))),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
                child: Text('Agents Network',
                    style: AppTypography.uiTitle.copyWith(fontSize: 22))),
            FriendRequestBadge(count: unreadRequests),
            const AppIcon(AppGlyph.next, size: 22)
          ]),
        ]));
  }
}
