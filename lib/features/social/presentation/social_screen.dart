import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/widgets/design/app_icon.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_typography.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../../core/widgets/design/agent_network_row.dart';
import '../../../core/widgets/design/app_icon_button.dart';
import '../../../core/widgets/design/app_segmented_control.dart';
import '../../../core/widgets/design/mafia_page.dart';
import '../../auth/domain/entities/user_entity.dart';
import '../domain/entities/agent_presence.dart';
import 'providers/social_providers.dart';
import 'providers/social_view_provider.dart';
import 'providers/unread_friend_requests_provider.dart';
import 'widgets/friend_request_badge.dart';
import 'widgets/user_profile_dialog.dart';

class SocialScreen extends ConsumerStatefulWidget {
  const SocialScreen({super.key});
  @override
  ConsumerState<SocialScreen> createState() => _SocialScreenState();
}

class _SocialScreenState extends ConsumerState<SocialScreen> {
  final _search = TextEditingController();
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _action(Future<void> Function() action,
      {VoidCallback? success}) async {
    await action();
    if (mounted && !ref.read(socialControllerProvider).hasError) {
      success?.call();
    }
  }

  void _profile(
      {required String uid,
      required String name,
      required String avatar,
      required ProfileDialogType type,
      VoidCallback? primary,
      VoidCallback? secondary}) {
    UserProfileDialog.showAgent(
      context,
      uid: uid,
      displayName: name,
      avatarUrl: avatar,
      type: type,
      onPrimaryAction: primary,
      onSecondaryAction: secondary,
    );
  }

  void _send(UserEntity user) => _action(
      () => ref.read(socialControllerProvider.notifier).sendFriendRequest(user),
      success: () => ref.read(socialViewProvider.notifier).markSent(user.uid));

  @override
  Widget build(BuildContext context) {
    final view = ref.watch(socialViewProvider);
    final controller = ref.read(socialViewProvider.notifier);
    final busy = ref.watch(socialControllerProvider).isLoading;
    final friends = ref.watch(friendsStreamProvider);
    final requests = ref.watch(pendingRequestsStreamProvider);
    final unread = ref.watch(unreadFriendRequestsProvider);
    final friendIds = {
      for (final friend in friends.valueOrNull ?? []) friend.uid,
    };
    final visibleRequests = requests.asData?.value;
    if (view.tab == 0 &&
        view.query.trim().isEmpty &&
        unread > 0 &&
        visibleRequests != null &&
        ModalRoute.isCurrentOf(context) == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
        final current = ref.read(socialViewProvider);
        if (current.tab == 0 && current.query.trim().isEmpty) {
          ref
              .read(friendRequestInboxProvider.notifier)
              .markSeen(visibleRequests);
        }
      });
    }
    ref.listen(socialControllerProvider, (_, next) {
      if (next.hasError) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Couldn’t complete that action. Please try again.')));
      }
    });
    return MafiaPage(
        onVisible: (returning) {
          if (returning || ref.read(friendsStreamProvider).hasError) {
            ref.invalidate(friendsStreamProvider);
          }
          if (returning || ref.read(pendingRequestsStreamProvider).hasError) {
            ref.invalidate(pendingRequestsStreamProvider);
          }
          final search = ref.read(socialViewProvider);
          if (search.error != null && search.query.trim().isNotEmpty) {
            ref.read(socialViewProvider.notifier).search(search.query);
          }
        },
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            AppIconButton(
                icon: AppGlyph.back,
                label: 'Back',
                onPressed: () =>
                    context.canPop() ? context.pop() : context.go('/lobby')),
            const SizedBox(width: 12),
            Expanded(
                child: AppSegmentedControl(
                    labels: const ['Requests', 'Friends'],
                    icons: const [AppGlyph.addUser, AppGlyph.users],
                    selectedIndex: view.tab,
                    onSelected: controller.selectTab,
                    trailing: [
                      FriendRequestBadge(count: unread),
                      const SizedBox.shrink(),
                    ]))
          ]),
          const SizedBox(height: 12),
          AppTextField(
              controller: _search,
              hintText: 'Search codename',
              onChanged: controller.search,
              prefixIcon:
                  const AppIcon(AppGlyph.search, color: AppColors.figmaBlue)),
          const SizedBox(height: 50),
          if (view.query.trim().isNotEmpty)
            if (view.searching)
              const Center(child: CircularProgressIndicator())
            else if (view.error != null)
              _message(view.error!)
            else if (view.results.isEmpty)
              _message('No agents found.')
            else
              ...view.results.map((user) {
                final isFriend = friendIds.contains(user.uid);
                final sent = view.sent.contains(user.uid);
                return Padding(
                    key: ValueKey(user.uid),
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _AgentPresenceRow(
                        uid: user.uid,
                        fallbackStatus: user.userStatus,
                        name: user.displayName,
                        avatar: user.avatarUrl,
                        action: isFriend
                            ? 'Friends'
                            : sent
                                ? 'Request Sent'
                                : 'Add Friend',
                        icon: isFriend ? AppGlyph.confirm : AppGlyph.addUser,
                        actionIsStatus: isFriend,
                        onAction: busy || isFriend || sent || !friends.hasValue
                            ? null
                            : () => _send(user),
                        onProfile: () => _profile(
                            uid: user.uid,
                            name: user.displayName,
                            avatar: user.avatarUrl,
                            type: isFriend
                                ? ProfileDialogType.friend
                                : sent
                                    ? ProfileDialogType.requestSent
                                    : ProfileDialogType.newUser,
                            primary: isFriend || sent || !friends.hasValue
                                ? null
                                : () => _send(user))));
              })
          else if (view.tab == 1)
            friends.when(
                data: (items) => items.isEmpty
                    ? _message(
                        'Your network starts here. Search for an agent to add a friend.')
                    : Column(
                        children: items
                            .map((friend) => Padding(
                                key: ValueKey(friend.uid),
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _AgentPresenceRow(
                                    uid: friend.uid,
                                    fallbackStatus: friend.status,
                                    name: friend.displayName,
                                    avatar: friend.avatarUrl,
                                    action: 'Message',
                                    icon: AppGlyph.chat,
                                    onAction: () => context.push(
                                        '/social/chat/${friend.uid}?name=${Uri.encodeComponent(friend.displayName)}'),
                                    onProfile: () => _profile(
                                        uid: friend.uid,
                                        name: friend.displayName,
                                        avatar: friend.avatarUrl,
                                        type: ProfileDialogType.friend,
                                        primary: () => _action(() => ref
                                            .read(socialControllerProvider
                                                .notifier)
                                            .removeFriend(friend.uid))))))
                            .toList()),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => _message('Couldn’t load your friends.'))
          else
            requests.when(
                data: (items) => items.isEmpty
                    ? _message('No pending friend requests.')
                    : Column(
                        children: items
                            .map((request) => Padding(
                                key: ValueKey(request.id),
                                padding: const EdgeInsets.only(bottom: 12),
                                child: AgentNetworkRow(
                                    name: request.senderDisplayName,
                                    avatar: request.senderAvatarUrl,
                                    action: 'Accept',
                                    onAction: busy
                                        ? null
                                        : () => _action(() =>
                                            ref.read(socialControllerProvider.notifier).acceptFriendRequest(
                                                request)),
                                    onProfile: () => _profile(
                                        uid: request.senderId,
                                        name: request.senderDisplayName,
                                        avatar: request.senderAvatarUrl,
                                        type: ProfileDialogType.friendRequest,
                                        primary: () => _action(() => ref
                                            .read(socialControllerProvider.notifier)
                                            .acceptFriendRequest(request)),
                                        secondary: () => _action(() => ref.read(socialControllerProvider.notifier).rejectFriendRequest(request.id))))))
                            .toList()),
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, __) => _message('Couldn’t load friend requests.')),
        ]));
  }

  Widget _message(String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 30),
      child:
          Text(text, style: AppTypography.uiBody, textAlign: TextAlign.center));
}

class _AgentPresenceRow extends ConsumerWidget {
  const _AgentPresenceRow({
    required this.uid,
    required this.fallbackStatus,
    required this.name,
    required this.avatar,
    required this.action,
    required this.icon,
    this.actionIsStatus = false,
    this.onAction,
    this.onProfile,
  });

  final String uid, fallbackStatus, name, avatar, action;
  final AppGlyph icon;
  final bool actionIsStatus;
  final VoidCallback? onAction, onProfile;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final presence = ref.watch(agentPresenceProvider(uid));
    final status = presence.valueOrNull ??
        (presence.isLoading
            ? AgentPresence.fromValue(fallbackStatus)
            : AgentPresence.offline);
    final color = switch (status) {
      AgentPresence.online => AppColors.figmaGreen,
      AgentPresence.inGame => AppColors.figmaYellow,
      AgentPresence.offline => AppColors.textMuted,
    };
    return AgentNetworkRow(
      name: name,
      avatar: avatar,
      action: action,
      icon: icon,
      actionIsStatus: actionIsStatus,
      onAction: onAction,
      onProfile: onProfile,
      subtitle: status.label,
      presenceColor: color,
    );
  }
}
