// Created by Hamza Ali on 2026-11-27.

/// A room operation rejected by a membership or availability check.
class RoomAccessError implements Exception {
  const RoomAccessError(this.message, {this.activeRoomId});

  static const notMember = RoomAccessError('You are no longer in this room.');
  static const hostOnly =
      RoomAccessError('Only the room host can start the game.');
  static const notEnoughPlayers =
      RoomAccessError('More agents are needed to start.');
  static const guestsNotReady =
      RoomAccessError('Wait for all agents to mark ready.');
  static const missing = RoomAccessError('This room doesn’t exist.');
  static RoomAccessError alreadyJoined(String roomId) =>
      RoomAccessError('You’re currently in a match. Confirm before switching rooms.',
          activeRoomId: roomId);
  static const changed = RoomAccessError('The room changed. Please try again.');
  static const started =
      RoomAccessError('This room is no longer accepting players.');

  final String message;
  final String? activeRoomId;

  @override
  String toString() => message;
}
