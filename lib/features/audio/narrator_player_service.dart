import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import 'elevenlabs_moderator_service.dart';

class NarratorPlayerService {
  final AudioPlayer _audioPlayer;
  late final StreamSubscription<PlayerState> _playerSubscription;
  final _isSpeakingController = StreamController<bool>.broadcast();
  final _currentScriptTextController = StreamController<String?>.broadcast();

  bool _isSpeaking = false;
  String? _currentScriptText;
  int _playbackRevision = 0;
  bool _disposed = false;

  Stream<bool> get isSpeakingStream => _isSpeakingController.stream;
  Stream<String?> get currentScriptTextStream =>
      _currentScriptTextController.stream;

  bool get isSpeaking => _isSpeaking;
  String? get currentScriptText => _currentScriptText;

  NarratorPlayerService({AudioPlayer? audioPlayer})
      : _audioPlayer = audioPlayer ?? AudioPlayer() {
    _playerSubscription = _audioPlayer.playerStateStream.listen((state) {
      final speaking = state.playing &&
          (state.processingState == ProcessingState.ready ||
              state.processingState == ProcessingState.buffering);
      if (_isSpeaking != speaking) {
        _isSpeaking = speaking;
        _isSpeakingController.add(speaking);
      }
    });
  }

  /// Muting preserves the current position and applies to upcoming recordings.
  Future<void> setOutputMuted(bool muted) =>
      _audioPlayer.setVolume(muted ? 0 : 1);

  Future<void> playNarrationScript(NarrationScript script) async {
    if (_disposed) return;
    final revision = ++_playbackRevision;
    _setCaption(script.text);

    try {
      // Stop the previous phase before loading the next recording.
      await _audioPlayer.stop();
      if (_playbackRevision != revision) return;
      await _audioPlayer.setAsset(script.assetPath);
      if (_playbackRevision != revision) return;
      await _audioPlayer.play();
      if (_playbackRevision == revision) _setCaption(null);
    } on PlayerInterruptedException {
      // A newer phase or stop request superseded this clip.
    } catch (error, stack) {
      if (_playbackRevision == revision) {
        // Captions remain available when a recording has not been generated.
        debugPrint('Could not play ${script.assetPath}: $error\n$stack');
      }
    }
  }

  Future<void> stop() async {
    if (_disposed) return;
    _playbackRevision++;
    _setCaption(null);
    try {
      await _audioPlayer.stop();
    } catch (error, stack) {
      debugPrint('Error stopping narration: $error\n$stack');
    }
  }

  void _setCaption(String? text) {
    _currentScriptText = text;
    _currentScriptTextController.add(text);
  }

  void dispose() {
    _disposed = true;
    _playbackRevision++;
    unawaited(_playerSubscription.cancel());
    unawaited(_audioPlayer.dispose());
    unawaited(_isSpeakingController.close());
    unawaited(_currentScriptTextController.close());
  }
}
