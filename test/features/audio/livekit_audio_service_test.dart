import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_flutter_app/features/audio/livekit_audio_service.dart';

void main() {
  test('voice feedback distinguishes Firebase from microphone failures', () {
    expect(
      roomAudioErrorMessage(
          FirebaseFunctionsException(code: 'not-found', message: 'Missing')),
      contains('Firebase deployment'),
    );
    expect(
      roomAudioErrorMessage(FirebaseFunctionsException(
          code: 'unauthenticated', message: 'Sign-in required')),
      contains('Sign in again'),
    );
    expect(
      roomAudioErrorMessage(const MicrophonePermissionDenied()),
      contains('Allow microphone access'),
    );
    expect(
      roomAudioErrorMessage(MissingPluginException('getUserMedia')),
      contains('Install the latest app build'),
    );
    expect(
      roomAudioErrorMessage(const MicrophoneUpdateFailed()),
      contains('start or update the microphone'),
    );
  });

  group('LiveKitAudioService initial state & disconnection', () {
    late LiveKitAudioService audioService;

    setUp(() {
      audioService = LiveKitAudioService();
    });

    tearDown(() {
      audioService.dispose();
    });

    test('initial state has default values', () {
      expect(audioService.isConnected, false);
      expect(audioService.isMuted, false);
      expect(audioService.activeSpeakerIds.isEmpty, true);
    });

    test('output mute persists independently of the room and microphone',
        () async {
      await audioService.setOutputMuted(true);
      await audioService.disconnect();
      expect(audioService.isOutputMuted, isTrue);
      expect(audioService.isMuted, isFalse);

      await audioService.setOutputMuted(false);
      expect(audioService.isOutputMuted, isFalse);
    });

    test('disconnect resets audio streams and state', () async {
      await audioService.disconnect();

      expect(audioService.isConnected, false);
      expect(audioService.activeSpeakerIds.isEmpty, true);
    });
  });
}
