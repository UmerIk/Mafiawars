// Created by Hamza Ali on 2026-11-28.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/design/design_components.dart';
import '../../../auth/presentation/providers/auth_providers.dart';
import '../../domain/entities/chat_message_entity.dart';
import '../../domain/entities/game_room_entity.dart';
import '../providers/game_providers.dart';

const _channels = ['public', 'mafia', 'ghost'];
typedef _ChatChannel = ({String roomId, String channel});

final _activeChannelProvider =
    StateProvider.autoDispose.family<String, String>((ref, roomId) => 'public');
final _unreadChannelsProvider = StateProvider.autoDispose
    .family<Map<String, int>, String>((ref, roomId) => {});
final _roomMessagesProvider = StreamProvider.autoDispose
    .family<List<ChatMessageEntity>, _ChatChannel>((ref, channel) {
  return ref.watch(gameRepositoryProvider).getMultiChannelChatStream(
      roomId: channel.roomId, channel: channel.channel);
});
final _sendStateProvider = StateProvider.autoDispose
    .family<AsyncValue<void>, _ChatChannel>(
        (ref, channel) => const AsyncData(null));

const _ghostBubble = Color(0xFF465363);

Color _channelColor(String channel) => switch (channel) {
      'mafia' => AppColors.neonCrimson,
      'ghost' => _ghostBubble,
      _ => AppColors.figmaPink,
    };

/// The live chat surface follows the three variant tabs in the Figma component.
class GameChatDrawer extends ConsumerStatefulWidget {
  const GameChatDrawer({
    super.key,
    required this.roomId,
    this.myRole,
    this.isAlive = true,
  });

  final String roomId;
  final PlayerRole? myRole;
  final bool isAlive;

  @override
  ConsumerState<GameChatDrawer> createState() => _GameChatDrawerState();
}

class _GameChatDrawerState extends ConsumerState<GameChatDrawer> {
  final _drafts = <String, TextEditingController>{};

  @override
  void dispose() {
    for (final draft in _drafts.values) {
      draft.dispose();
    }
    super.dispose();
  }

  Future<void> _send(_ChatChannel channel, TextEditingController draft) async {
    final sending = _sendStateProvider(channel);
    final message = draft.text.trim();
    if (message.isEmpty || ref.read(sending).isLoading) return;
    final originalDraft = draft.text;
    ref.read(sending.notifier).state = const AsyncLoading();
    try {
      await ref.read(gameRepositoryProvider).sendMultiChannelChatMessage(
          roomId: channel.roomId, channel: channel.channel, message: message);
      if (!mounted) return;
      if (draft.text == originalDraft) draft.clear();
      ref.read(sending.notifier).state = const AsyncData(null);
    } catch (error, stackTrace) {
      debugPrint('Game chat send failed: $error\n$stackTrace');
      if (mounted) {
        ref.read(sending.notifier).state = AsyncError(error, stackTrace);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
    final player = ref
        .watch(roomPlayersStreamProvider(widget.roomId))
        .valueOrNull
        ?.where((player) => player.userId == uid)
        .firstOrNull;
    final alive = player?.isAlive ?? widget.isAlive;
    final roomRole =
        ref.watch(myRoleStreamProvider(widget.roomId)).valueOrNull?.role ??
            widget.myRole;
    final enabled = {0, if (roomRole == PlayerRole.mafia) 1, if (!alive) 2};
    final selection = _activeChannelProvider(widget.roomId);
    final selected = ref.watch(selection);
    final active =
        enabled.contains(_channels.indexOf(selected)) ? selected : 'public';
    final channel = (roomId: widget.roomId, channel: active);
    final unread = _unreadChannelsProvider(widget.roomId);
    final counts = ref.watch(unread);

    for (final index in enabled) {
      final name = _channels[index];
      final stream =
          _roomMessagesProvider((roomId: widget.roomId, channel: name));
      ref.listen(stream, (previous, next) {
        final old = previous?.asData?.value;
        final messages = next.asData?.value;
        if (old == null || messages == null || ref.read(selection) == name)
          return;
        final oldIds = old.map((message) => message.id).toSet();
        final added = messages
            .where((message) =>
                message.senderId != uid && !oldIds.contains(message.id))
            .length;
        if (added > 0) {
          final current = ref.read(unread);
          ref.read(unread.notifier).state = {
            ...current,
            name: (current[name] ?? 0) + added,
          };
        }
      }, onError: (error, stackTrace) {
        debugPrint('Game chat read failed: $error\n$stackTrace');
      });
    }

    final messages = ref.watch(_roomMessagesProvider(channel));
    final writable = alive || active == 'ghost';
    final send = writable
        ? ref.watch(_sendStateProvider(channel))
        : const AsyncData<void>(null);
    final draft = _drafts.putIfAbsent(active, TextEditingController.new);
    return SafeArea(
      top: false,
      child: LayoutBuilder(builder: (context, bounds) {
        final height = bounds.maxHeight.clamp(0.0, 702.0).toDouble();
        return SizedBox(
          width: double.infinity,
          height: height,
          child: AppSurface(
            glass: true,
            corners: const BorderRadius.vertical(top: Radius.circular(48)),
            gradient: const LinearGradient(
                colors: [Color(0xEB2D2036), Color(0xEB2D2036)]),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
            child: Column(children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    gradient: AppGradients.neon,
                    borderRadius: BorderRadius.circular(4)),
              ),
              const SizedBox(height: 16),
              AppSegmentedControl(
                labels: const ['Public', 'Mafia', 'Ghost'],
                icons: const [AppGlyph.globe, AppGlyph.agent, AppGlyph.ghost],
                enabledIndices: enabled,
                selectedIndex: _channels.indexOf(active),
                onSelected: (index) {
                  final next = _channels[index];
                  ref.read(selection.notifier).state = next;
                  ref.read(unread.notifier).state = {...ref.read(unread)}
                    ..remove(next);
                },
                trailing: [
                  for (var index = 0; index < _channels.length; index++)
                    if (!enabled.contains(index) || (!alive && index != 2))
                      Tooltip(
                        message: enabled.contains(index) ? 'Read only' : 'Channel unavailable',
                        child: const AppIcon(AppGlyph.lock, size: 11),
                      )
                    else if ((counts[_channels[index]] ?? 0) > 0)
                      Badge(label: Text('${counts[_channels[index]]}'))
                    else
                      const SizedBox.shrink(),
                ],
              ),
              const SizedBox(height: 16),
              Expanded(
                  child: messages.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (error, stackTrace) => AsyncFeedback(
                  message: 'Could not load this channel.',
                  onRetry: () => ref.invalidate(_roomMessagesProvider(channel)),
                ),
                data: (items) => Align(
                    alignment: Alignment.topCenter,
                    child: ListView.separated(
                      key: PageStorageKey(active),
                      reverse: true,
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 14),
                      itemBuilder: (context, index) {
                        final message = items[items.length - index - 1];
                        return GameChatMessageRow(
                          key: ValueKey(message.id),
                          message: message,
                          own: message.senderId == uid,
                          channel: active,
                        );
                      },
                    )),
              )),
              const SizedBox(height: 16),
              if (writable) ...[
                if (send.hasError)
                  const Text('Message could not be sent.',
                      style: AppTypography.uiCaption),
                AppTextField(
                  controller: draft,
                  hintText: 'type here',
                  enabled: !send.isLoading,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(channel, draft),
                  suffixIcon: IconButton(
                    tooltip: 'Send message',
                    icon: AppIcon.inButton(
                      AppIcon(AppGlyph.send,
                          size: 24,
                          color: active == 'ghost'
                              ? AppColors.figmaPink
                              : _channelColor(active)),
                      enabled: !send.isLoading,
                    ),
                    onPressed:
                        send.isLoading ? null : () => _send(channel, draft),
                  ),
                ),
              ] else
                _ReadOnlyFooter(mafia: active == 'mafia'),
            ]),
          ),
        );
      }),
    );
  }
}

class _ReadOnlyFooter extends StatelessWidget {
  const _ReadOnlyFooter({required this.mafia});
  final bool mafia;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const AppIcon(AppGlyph.lock, color: AppColors.neonCrimson),
            const Text('Read Only',
                style: TextStyle(
                    color: AppColors.neonCrimson,
                    fontSize: 20,
                    fontWeight: FontWeight.w700)),
            Text(
                mafia
                    ? 'Eliminated Mafia agents can read this channel. Use Ghost to reply.'
                    : 'Eliminated agents can read Public chat. Use Ghost to reply.',
                textAlign: TextAlign.center,
                style: AppTypography.uiCaption),
          ],
        ),
      );
}

/// Figma bubbles keep the sender's avatar outside the message surface.
class GameChatMessageRow extends StatelessWidget {
  const GameChatMessageRow({
    super.key,
    required this.message,
    required this.own,
    required this.channel,
  });

  final ChatMessageEntity message;
  final bool own;
  final String channel;

  @override
  Widget build(BuildContext context) {
    final senderColor = switch (channel) {
      'mafia' => AppColors.neonCrimson,
      'ghost' => _ghostBubble,
      _ => const [
          AppColors.figmaPink,
          AppColors.neonCrimson,
          AppColors.figmaPaletteGreen,
          AppColors.publicBlue,
        ][message.senderId.codeUnits.fold<int>(0, (sum, code) => sum + code) %
            4],
    };
    final avatar = AgentAvatar(value: message.senderAvatarUrl, size: 42);
    final foreground = own ? AppColors.figmaWhite : const Color(0xFF30252C);
    return Row(
      mainAxisAlignment: own ? MainAxisAlignment.end : MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!own) ...[avatar, const SizedBox(width: 12)],
        Flexible(
          child: FractionallySizedBox(
            widthFactor: .8,
            alignment: own ? Alignment.centerRight : Alignment.centerLeft,
            child: Align(
              alignment: own ? Alignment.centerRight : Alignment.centerLeft,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: own ? _channelColor(channel) : AppColors.figmaWhite,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment:
                        own ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                    children: [
                      Text(own ? 'You' : message.senderDisplayName,
                          style: AppTypography.uiCaption.copyWith(
                              color: own ? foreground : senderColor,
                              fontWeight: FontWeight.w700)),
                      Text(message.message,
                          style: AppTypography.uiCaption
                              .copyWith(color: foreground)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (own) ...[const SizedBox(width: 12), avatar],
      ],
    );
  }
}
