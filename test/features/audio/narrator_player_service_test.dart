import 'package:flutter_test/flutter_test.dart';
import 'package:just_audio/just_audio.dart';
import 'package:my_flutter_app/features/audio/narrator_player_service.dart';
import 'package:my_flutter_app/features/audio/elevenlabs_moderator_service.dart';
import 'package:my_flutter_app/features/game/domain/entities/game_room_entity.dart';

class _RecordedAudio extends Fake implements AudioPlayer {
  var volume = 1.0;
  var plays = 0;
  String? asset;

  @override
  Future<Duration?> setAsset(
    String filePath, {
    String? package,
    bool preload = true,
    Duration? initialPosition,
    dynamic tag,
  }) async {
    asset = filePath;
    return const Duration(seconds: 1);
  }

  @override
  Future<void> play() async {
    plays++;
  }

  @override
  Stream<PlayerState> get playerStateStream => const Stream.empty();

  @override
  Future<void> setVolume(double volume) async {
    this.volume = volume;
  }

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('plays the generated recording and respects speaker mute', () async {
    final recorded = _RecordedAudio();
    final narrator = NarratorPlayerService(audioPlayer: recorded);
    const script = NarrationScript(id: 'night_mafia', text: 'Mafia, wake up.');

    await narrator.setOutputMuted(true);
    await narrator.playNarrationScript(script);
    expect(recorded.asset, 'assets/narration/night_mafia.mp3');
    expect(recorded.plays, 1);
    expect(recorded.volume, 0);
    expect(narrator.currentScriptText, isNull);

    await narrator.setOutputMuted(false);
    expect(recorded.volume, 1);
    expect(recorded.plays, 1);
    narrator.dispose();
  });

  group('ElevenLabsModeratorService & Script Generation', () {
    late ElevenLabsModeratorService moderatorService;

    setUp(() {
      moderatorService = ElevenLabsModeratorService();
    });

    test('generates correct script for nightMafia phase', () {
      final script =
          moderatorService.getPhaseNarrationScript(GamePhase.nightMafia);
      expect(script.id, 'night_mafia');
      expect(script.text.contains('Mafia, wake up'), true);
    });

    test('generates correct script for gameOver Town victory', () {
      final script = moderatorService.getPhaseNarrationScript(
        GamePhase.gameOver,
        winningFaction: 'TOWN',
      );
      expect(script.id, 'game_over_TOWN');
      expect(script.text.contains('TOWN Victory'), true);
    });
  });
}
