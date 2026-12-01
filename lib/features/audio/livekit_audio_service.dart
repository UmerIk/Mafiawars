import 'dart:async';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:livekit_client/livekit_client.dart';

class MicrophonePermissionDenied implements Exception {
  const MicrophonePermissionDenied();
}

class RoomVoiceDisconnected implements Exception {
  const RoomVoiceDisconnected();
}

class GhostVoiceUnavailable implements Exception {
  const GhostVoiceUnavailable();
}

class MicrophoneUpdateFailed implements Exception {
  const MicrophoneUpdateFailed();
}

/// Explain which part of voice setup failed without displaying credentials.
String roomAudioErrorMessage(Object error) => switch (error) {
      MicrophonePermissionDenied() =>
        'Allow microphone access and tap the mic to try again.',
      FirebaseFunctionsException(code: 'not-found' || 'unimplemented') =>
        'The room voice service was not found. Check the Firebase deployment.',
      FirebaseFunctionsException(code: 'unauthenticated') =>
        'Sign in again to connect to room voice.',
      FirebaseFunctionsException(code: 'permission-denied') =>
        'The voice service denied access to this room.',
      FirebaseFunctionsException(code: 'unavailable' || 'deadline-exceeded') =>
        'The voice service is unreachable. Check your connection and retry.',
      FirebaseFunctionsException() =>
        'The voice service could not issue a room token.',
      GhostVoiceUnavailable() =>
        'Ghost voice requires the updated voice server.',
      FormatException() => 'The voice service returned an invalid room token.',
      ConnectException() ||
      RoomVoiceDisconnected() ||
      UnexpectedConnectionState() =>
        'Could not connect to the voice server. Tap the mic to retry.',
      TrackPublishException() =>
        'The voice server rejected the microphone. Tap the mic to retry.',
      TrackCreateException() ||
      MicrophoneUpdateFailed() =>
        'Could not start or update the microphone. Check access and retry.',
      MissingPluginException() =>
        'Voice support is missing from this build. Install the latest app build.',
      PlatformException(code: 'permission_denied' || 'NotAllowedError') =>
        'Allow microphone access and tap the mic to try again.',
      PlatformException() =>
        'The device could not open the microphone. Check the input and retry.',
      _ =>
        'Microphone setup failed (${error.runtimeType}). Tap the mic to retry.',
    };

class LiveKitAudioService {
  LiveKitAudioService({bool ghost = false}) : _ghost = ghost;

  final bool _ghost;
  bool _disposed = false;
  Room? _room;
  Future<void>? _pendingJoin;
  String? _joinedRoomId;

  final StreamController<Set<String>> _activeSpeakersController =
      StreamController<Set<String>>.broadcast();
  final StreamController<bool> _isMutedController =
      StreamController<bool>.broadcast();
  final StreamController<bool> _isConnectedController =
      StreamController<bool>.broadcast();

  bool _isMuted = false;
  bool _isConnected = false;
  bool _outputMuted = false;
  EventsListener<RoomEvent>? _trackListener;
  final Set<RemoteAudioTrack> _silencedTracks = {};
  final Set<String> _activeSpeakerIds = {};

  Stream<Set<String>> get activeSpeakersStream =>
      _activeSpeakersController.stream;
  Stream<bool> get isMutedStream => _isMutedController.stream;
  Stream<bool> get isConnectedStream => _isConnectedController.stream;

  bool get isMuted => _isMuted;
  bool get isConnected => _isConnected;
  bool get isOutputMuted => _outputMuted;
  Set<String> get activeSpeakerIds => Set.unmodifiable(_activeSpeakerIds);

  Future<void> joinRoomAudio(String roomId,
      {bool enableMicrophone = true}) async {
    // Automatic join and a tap on the mic can arrive together.
    if (_disposed) return;
    final pending = _pendingJoin;
    if (pending != null) await pending;
    if (_disposed) return;
    if (_isConnected && _joinedRoomId == roomId) return;

    final join = _joinRoomAudio(roomId, enableMicrophone: enableMicrophone);
    _pendingJoin = join;
    try {
      await join;
    } finally {
      if (identical(_pendingJoin, join)) _pendingJoin = null;
    }
  }

  Future<void> _joinRoomAudio(String roomId,
      {required bool enableMicrophone}) async {
    try {
      final callable =
          FirebaseFunctions.instance.httpsCallable('generateLiveKitToken');
      final response = await callable.call({
        'roomId': roomId,
        if (_ghost) 'channel': 'ghost',
      });
      if (_disposed) return;

      final data = response.data;
      // An older deployed function could ignore channel and mint a main token.
      if (_ghost && (data is! Map || data['channel'] != 'ghost')) {
        throw const GhostVoiceUnavailable();
      }
      if (data case {'token': final String token, 'url': final String url}
          when token.isNotEmpty && url.isNotEmpty) {
        try {
          await connect(
              url: url, token: token, enableMicrophone: enableMicrophone);
        } finally {
          if (_isConnected) _joinedRoomId = roomId;
        }
      } else {
        throw const FormatException('Expected a LiveKit URL and token.');
      }
    } catch (error, stack) {
      // Log the stage and type. SDK errors can contain connection details.
      final code =
          error is FirebaseFunctionsException ? ' (${error.code})' : '';
      final nativeMethod =
          error is MissingPluginException ? ' (${error.message})' : '';
      debugPrint(
          'Room voice setup failed: ${error.runtimeType}$code$nativeMethod\n$stack');
      rethrow;
    }
  }

  Future<void> connect({
    required String url,
    required String token,
    bool enableMicrophone = true,
  }) async {
    if (_disposed) return;
    if (_room != null) {
      await disconnect();
    }

    try {
      const roomOptions = RoomOptions(
        defaultAudioPublishOptions: AudioPublishOptions(
          audioBitrate: 32000,
        ),
      );

      if (_disposed) return;
      final room = Room(roomOptions: roomOptions);
      _room = room;
      _setUpRoomListeners();

      await room.connect(url, token);
      if (_disposed || !identical(_room, room)) {
        await room.disconnect();
        return;
      }
      await setOutputMuted(_outputMuted);
    } catch (_) {
      await disconnect();
      rethrow;
    }

    // Keep incoming audio connected if microphone permission or capture fails.
    _setMuted(true);
    try {
      if (enableMicrophone) await setMicrophoneEnabled(true);
    } finally {
      _setConnected(_room?.connectionState == ConnectionState.connected);
    }
  }

  void _setUpRoomListeners() {
    if (_room == null) return;

    // A subscription can arrive after the user has muted the room.
    final room = _room!;
    _trackListener = room.createListener()
      ..on<TrackSubscribedEvent>((event) {
        final track = event.track;
        if (track is! RemoteAudioTrack) return;
        // LiveKit enables the track as it starts just after emitting this event.
        Timer.run(() {
          if (_room != room ||
              !_outputMuted ||
              !identical(event.publication.track, track)) return;
          try {
            _silenceTrack(track);
          } catch (error, stack) {
            debugPrint('Could not mute new room audio: $error\n$stack');
          }
        });
      })
      ..on<TrackUnsubscribedEvent>((event) {
        _silencedTracks.remove(event.track);
      })
      ..on<RoomDisconnectedEvent>((_) {
        if (identical(_room, room)) _setConnected(false);
      })
      ..on<RoomReconnectedEvent>((_) {
        if (identical(_room, room)) _setConnected(true);
      });

    // Listen to room events for active speakers & disconnection
    _room!.addListener(() {
      if (_room == null) return;
      _activeSpeakerIds.clear();
      for (final p in _room!.activeSpeakers) {
        _activeSpeakerIds.add(p.identity);
      }
      if (!_activeSpeakersController.isClosed) {
        _activeSpeakersController.add(Set.from(_activeSpeakerIds));
      }
    });
  }

  Future<void> toggleMicrophone() => setMicrophoneEnabled(_isMuted);

  Future<void> setMicrophoneEnabled(bool enabled) async {
    final room = _room;
    final participant = room?.localParticipant;
    if (room?.connectionState != ConnectionState.connected ||
        participant == null) {
      _setConnected(false);
      throw const RoomVoiceDisconnected();
    }

    try {
      // WebRTC requests capture permission itself, including on Android.
      // A separate plugin call here can block WebRTC before capture starts.
      final publication = await participant.setMicrophoneEnabled(enabled);
      if (enabled && publication == null) throw const MicrophoneUpdateFailed();
      _setMuted(!enabled);
    } on PlatformException {
      rethrow;
    } on MissingPluginException catch (error) {
      debugPrint('Microphone capture plugin missing: ${error.message}');
      rethrow;
    } on TrackCreateException {
      rethrow;
    } on TrackPublishException {
      rethrow;
    } on UnexpectedConnectionState {
      _setConnected(false);
      throw const RoomVoiceDisconnected();
    } catch (error, stack) {
      if (error is String &&
          error.startsWith('Unable to getUserMedia:') &&
          error.contains('NotAllowedError')) {
        throw const MicrophonePermissionDenied();
      }
      debugPrint('Microphone update failed: ${error.runtimeType}\n$stack');
      throw const MicrophoneUpdateFailed();
    }
  }

  void _setMuted(bool muted) {
    _isMuted = muted;
    if (!_isMutedController.isClosed) _isMutedController.add(muted);
  }

  void _setConnected(bool connected) {
    _isConnected = connected;
    if (!_isConnectedController.isClosed) _isConnectedController.add(connected);
  }

  /// Disable playback locally while keeping the remote subscriptions and mic.
  Future<void> setOutputMuted(bool muted) async {
    _outputMuted = muted;
    if (muted) {
      for (final participant
          in _room?.remoteParticipants.values ?? const <RemoteParticipant>[]) {
        for (final publication in participant.audioTrackPublications) {
          final track = publication.track;
          if (track != null) _silenceTrack(track);
        }
      }
    } else {
      // Restore only tracks this control silenced.
      for (final track in _silencedTracks.toList()) {
        track.mediaStreamTrack.enabled = true;
        _silencedTracks.remove(track);
      }
    }
  }

  void _silenceTrack(RemoteAudioTrack track) {
    if (!track.mediaStreamTrack.enabled) return;
    track.mediaStreamTrack.enabled = false;
    _silencedTracks.add(track);
  }

  Future<void> disconnect() async {
    try {
      await _trackListener?.dispose();
      _trackListener = null;
      await _room?.disconnect();
      _silencedTracks.clear();
      _room = null;
      _joinedRoomId = null;
      _activeSpeakerIds.clear();
      _setConnected(false);
      _isMuted = false;

      if (!_activeSpeakersController.isClosed) {
        _activeSpeakersController.add({});
      }
      if (!_isMutedController.isClosed) {
        _isMutedController.add(false);
      }
    } catch (e) {
      debugPrint('Error disconnecting LiveKit room: $e');
    }
  }

  void dispose() {
    _disposed = true;
    disconnect();
    if (!_activeSpeakersController.isClosed) _activeSpeakersController.close();
    if (!_isMutedController.isClosed) _isMutedController.close();
    if (!_isConnectedController.isClosed) _isConnectedController.close();
  }
}
