import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../elevenlabs_moderator_service.dart';
import '../livekit_audio_service.dart';
import '../narrator_player_service.dart';

final liveKitAudioServiceProvider = Provider<LiveKitAudioService>((ref) {
  final service = LiveKitAudioService();
  ref.onDispose(() {
    service.dispose();
  });
  return service;
});

final activeSpeakersProvider = StreamProvider<Set<String>>((ref) {
  final audioService = ref.watch(liveKitAudioServiceProvider);
  return audioService.activeSpeakersStream;
});

final isMicMutedProvider = StreamProvider<bool>((ref) {
  final audioService = ref.watch(liveKitAudioServiceProvider);
  return audioService.isMutedStream;
});

final isAudioConnectedProvider = StreamProvider<bool>((ref) {
  final audioService = ref.watch(liveKitAudioServiceProvider);
  return audioService.isConnectedStream;
});

final elevenLabsModeratorServiceProvider =
    Provider<ElevenLabsModeratorService>((ref) {
  return ElevenLabsModeratorService();
});

final narratorPlayerServiceProvider = Provider<NarratorPlayerService>((ref) {
  final service = NarratorPlayerService();
  ref.onDispose(() {
    service.dispose();
  });
  return service;
});

final isNarratorSpeakingProvider = StreamProvider<bool>((ref) {
  final narrator = ref.watch(narratorPlayerServiceProvider);
  return narrator.isSpeakingStream;
});

final currentNarrationTextProvider = StreamProvider<String?>((ref) {
  final narrator = ref.watch(narratorPlayerServiceProvider);
  return narrator.currentScriptTextStream;
});

/// One output preference shared by every speaker button and audio source.
final appAudioOutputProvider =
    StateNotifierProvider<AppAudioOutputController, ({bool muted, bool busy})>(
        (ref) {
  return AppAudioOutputController(
    (muted) => ref.read(liveKitAudioServiceProvider).setOutputMuted(muted),
    (muted) => ref.read(narratorPlayerServiceProvider).setOutputMuted(muted),
  );
});

class AppAudioOutputController
    extends StateNotifier<({bool muted, bool busy})> {
  AppAudioOutputController(this._roomAudio, this._narrator)
      : super((muted: false, busy: false));

  final Future<void> Function(bool) _roomAudio;
  final Future<void> Function(bool) _narrator;

  Future<void> toggle() async {
    if (state.busy) return;
    final previous = state.muted;
    final next = !previous;
    state = (muted: previous, busy: true);
    try {
      await _setMuted(next);
      if (mounted) state = (muted: next, busy: false);
    } catch (error, stack) {
      try {
        await _setMuted(previous);
      } catch (restoreError, restoreStack) {
        debugPrint(
            'Could not restore audio output: $restoreError\n$restoreStack');
      }
      if (mounted) state = (muted: previous, busy: false);
      Error.throwWithStackTrace(error, stack);
    }
  }

  Future<void> _setMuted(bool muted) async {
    await Future.wait([_roomAudio(muted), _narrator(muted)]);
  }
}

/// Ghost voice has its own connection and is scoped to the open match UI.
final ghostAudioServiceProvider =
    Provider.autoDispose.family<LiveKitAudioService, String>((ref, roomId) {
  final service = LiveKitAudioService(ghost: true);
  Future<void> applyMute(bool muted) async {
    try {
      await service.setOutputMuted(muted);
    } catch (error, stack) {
      debugPrint('Could not mute Ghost playback: $error\n$stack');
    }
  }

  unawaited(applyMute(ref.read(appAudioOutputProvider).muted));
  ref.listen(appAudioOutputProvider.select((state) => state.muted),
      (_, muted) => unawaited(applyMute(muted)));
  ref.onDispose(service.dispose);
  return service;
});

final isGhostAudioConnectedProvider =
    StreamProvider.autoDispose.family<bool, String>((ref, roomId) {
  return ref.watch(ghostAudioServiceProvider(roomId)).isConnectedStream;
});

final isGhostMicMutedProvider =
    StreamProvider.autoDispose.family<bool, String>((ref, roomId) {
  return ref.watch(ghostAudioServiceProvider(roomId)).isMutedStream;
});
