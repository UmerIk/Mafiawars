// Created by Hamza Ali on 2026-12-01.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:my_flutter_app/features/audio/elevenlabs_moderator_service.dart';
import 'package:my_flutter_app/features/game/domain/entities/game_room_entity.dart';

Future<void> main(List<String> args) async {
  final moderator = ElevenLabsModeratorService();
  final scripts = [
    for (final phase in GamePhase.values)
      if (phase != GamePhase.gameOver) moderator.getPhaseNarrationScript(phase),
    for (final winner in ['TOWN', 'MAFIA'])
      moderator.getPhaseNarrationScript(GamePhase.gameOver,
          winningFaction: winner),
  ];
  if (args.length == 1 && args.single == '--list') {
    for (final script in scripts) {
      stdout.writeln('${script.id}: ${script.text}');
    }
    return;
  }

  final key = Platform.environment['ELEVENLABS_API_KEY']?.trim();
  final voice = Platform.environment['ELEVENLABS_VOICE_ID']?.trim();
  if (args.isNotEmpty ||
      key == null ||
      key.isEmpty ||
      voice == null ||
      voice.isEmpty) {
    stderr.writeln('Set ELEVENLABS_API_KEY and ELEVENLABS_VOICE_ID, then run '
        'dart tool/generate_narration.dart from the project root.');
    exitCode = 64;
    return;
  }

  final directory = Directory(ElevenLabsModeratorService.assetDirectory);
  if (!directory.existsSync()) {
    stderr.writeln('Run this command from the project root.');
    exitCode = 66;
    return;
  }

  // Stage the complete set so a failed request leaves existing clips usable.
  final staging = await directory.createTemp('generation-');
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
  var scriptId = '';
  try {
    final uri = Uri(
      scheme: 'https',
      host: 'api.elevenlabs.io',
      pathSegments: ['v1', 'text-to-speech', voice],
      queryParameters: {'output_format': 'mp3_44100_128'},
    );
    for (final script in scripts) {
      scriptId = script.id;
      final request = await client.postUrl(uri);
      request.followRedirects = false;
      request.headers
        ..contentType = ContentType.json
        ..set('xi-api-key', key);
      request.write(jsonEncode({
        'text': script.text,
        'model_id': 'eleven_multilingual_v2',
      }));
      final response =
          await request.close().timeout(const Duration(seconds: 60));
      if (response.statusCode != HttpStatus.ok ||
          response.headers.contentType?.primaryType != 'audio') {
        await response.drain<void>();
        throw HttpException('ElevenLabs returned HTTP ${response.statusCode}');
      }
      final file = File('${staging.path}/${script.id}.mp3');
      await response
          .timeout(const Duration(seconds: 60))
          .pipe(file.openWrite());
      if (await file.length() == 0) {
        throw const FormatException('Empty recording');
      }
      stdout.writeln('Generated ${script.id}.mp3');
    }
    for (final script in scripts) {
      await File('${staging.path}/${script.id}.mp3').rename(script.assetPath);
    }
  } on HttpException catch (error) {
    stderr.writeln('Could not generate $scriptId: ${error.message}.');
    exitCode = 1;
  } on TimeoutException {
    stderr.writeln('ElevenLabs timed out while generating $scriptId.');
    exitCode = 1;
  } catch (error) {
    stderr.writeln('Could not generate $scriptId (${error.runtimeType}).');
    exitCode = 1;
  } finally {
    client.close(force: true);
    await staging.delete(recursive: true);
  }
}
