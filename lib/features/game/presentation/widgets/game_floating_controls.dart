// Created by Hamza Ali on 2026-11-25.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/widgets/design/design_components.dart';
import '../../../audio/livekit_audio_service.dart';
import '../../../audio/providers/audio_providers.dart';
import '../providers/briefing_providers.dart';
import '../providers/game_providers.dart';
import 'room_role_dialog.dart';

/// Shared voice, leave, private-role and chat controls for every game state.
class GameFloatingControls extends ConsumerWidget {
  const GameFloatingControls(
      {super.key,
      required this.roomId,
      required this.isAlive,
      required this.onLeave,
      required this.onChat,
      this.unreadCount = 0,
      this.ghostVoice = false});
  final String roomId;
  final int unreadCount;
  final bool isAlive;
  final bool ghostVoice;
  final VoidCallback onLeave, onChat;
  @override
  Widget build(BuildContext context, WidgetRef ref) => RoomVoiceToolbar(
        roomId: roomId,
        canUseMicrophone: isAlive || ghostVoice,
        ghostVoice: ghostVoice,
        widthUnits: 5,
        controls: (size, microphone, speaker) => [
          AppIconButton(
            size: size,
            icon: AppGlyph.logout,
            label: 'Leave room',
            onPressed: onLeave,
            child: const AppIcon(AppGlyph.logout, color: AppColors.neonCrimson),
          ),
          microphone,
          speaker,
          AppIconButton(
            size: size,
            label: 'Agent briefing',
            onPressed: () => RoomRoleDialog.show(context, roomId),
            // The supplied artwork includes its own colors and transparency.
            child: Image.asset(
              AppAssets.agentBriefingIcon,
              width: size * .68,
              height: size * .68,
              excludeFromSemantics: true,
            ),
          ),
          AppIconButton(
            size: size,
            icon: AppGlyph.chat,
            label: 'Game chat${unreadCount > 0 ? ', $unreadCount unread' : ''}',
            onPressed: onChat,
            child: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              child: const AppIcon(AppGlyph.chat, color: AppColors.figmaWhite),
            ),
          ),
        ],
      );
}

/// Shares the room's audio state and voice buttons across lobby and gameplay.
class RoomVoiceToolbar extends ConsumerWidget {
  const RoomVoiceToolbar({
    super.key,
    required this.roomId,
    required this.canUseMicrophone,
    required this.widthUnits,
    required this.controls,
    this.horizontalPadding = 10,
    this.ghostVoice = false,
    this.iconColor = AppColors.figmaWhite,
  });

  final String roomId;
  final bool canUseMicrophone;
  final bool ghostVoice;
  final int widthUnits;
  final double horizontalPadding;
  final Color iconColor;
  final List<Widget> Function(double, Widget, Widget) controls;

  Future<void> _audio(
      BuildContext context, WidgetRef ref, Future<void> Function() action,
      {bool microphone = false}) async {
    final busy = ref.read(briefingAudioBusyProvider(roomId).notifier);
    if (busy.state) return;
    busy.state = true;
    ref.read(roomInlineFeedbackProvider(roomId).notifier).state = null;
    try {
      await action();
    } catch (error, stackTrace) {
      debugPrint(
          'Game audio could not be updated: ${error.runtimeType}\n$stackTrace');
      if (context.mounted) {
        ref.read(roomInlineFeedbackProvider(roomId).notifier).state = microphone
            ? roomAudioErrorMessage(error)
            : 'Could not update playback audio.';
      }
    } finally {
      if (busy.mounted) busy.state = false;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final audio = ghostVoice
        ? ref.watch(ghostAudioServiceProvider(roomId))
        : ref.watch(liveKitAudioServiceProvider);
    final connected = (ghostVoice
            ? ref.watch(isGhostAudioConnectedProvider(roomId)).valueOrNull
            : ref.watch(isAudioConnectedProvider).valueOrNull) ??
        audio.isConnected;
    final muted = (ghostVoice
            ? ref.watch(isGhostMicMutedProvider(roomId)).valueOrNull
            : ref.watch(isMicMutedProvider).valueOrNull) ??
        audio.isMuted;
    final output = ref.watch(appAudioOutputProvider);
    final busy = ref.watch(briefingAudioBusyProvider(roomId));
    final feedback = ref.watch(roomInlineFeedbackProvider(roomId));
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (feedback != null)
        Semantics(
            liveRegion: true,
            child: Text(feedback,
                textAlign: TextAlign.center, style: AppTypography.uiCaption)),
      LayoutBuilder(builder: (context, size) {
        final buttonSize =
            ((size.maxWidth - 40) / widthUnits).clamp(44.0, 60.0);
        final microphone = AppIconButton(
          size: buttonSize,
          label: !canUseMicrophone
              ? 'Microphone unavailable while eliminated'
              : !connected
                  ? (ghostVoice
                      ? 'Connect Ghost microphone'
                      : 'Connect microphone')
                  : muted
                      ? (ghostVoice
                          ? 'Unmute Ghost microphone'
                          : 'Unmute microphone')
                      : (ghostVoice
                          ? 'Mute Ghost microphone'
                          : 'Mute microphone'),
          onPressed: canUseMicrophone && !busy
              ? () => _audio(
                    context,
                    ref,
                    () async {
                      if (connected) {
                        try {
                          await audio.toggleMicrophone();
                          return;
                        } on RoomVoiceDisconnected {
                          // The connection can drop between the last frame and tap.
                        }
                      }
                      await audio.joinRoomAudio(
                        roomId,
                        enableMicrophone: !connected || muted,
                      );
                    },
                    microphone: true,
                  )
              : null,
          child: AppIcon(muted ? AppGlyph.microphoneOff : AppGlyph.microphone,
              size: buttonSize * .45, color: iconColor),
        );
        final speakerButton = AppIconButton(
          size: buttonSize,
          label: output.muted ? 'Unmute app audio' : 'Mute app audio',
          onPressed: output.busy || busy
              ? null
              : () => _audio(context, ref,
                  ref.read(appAudioOutputProvider.notifier).toggle),
          child: AppIcon(output.muted ? AppGlyph.speakerOff : AppGlyph.speaker,
              size: buttonSize * .45, color: iconColor),
        );
        return AppSurface(
          radius: 40,
          padding:
              EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: 10),
          borderWidth: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: controls(buttonSize, microphone, speakerButton),
          ),
        );
      }),
    ]);
  }
}
