// Created by Hamza Ali on 2026-12-01.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/design/app_dialog.dart';
import '../../game/domain/entities/game_room_entity.dart';
import '../../game/domain/room_access_error.dart';
import '../../game/presentation/providers/game_providers.dart';

/// Uses the room ID rather than a generic confirmation so a retry cannot
/// remove the user from a different match that opened in the meantime.
Future<GameRoomEntity?> joinRoomInvite(
  BuildContext context,
  WidgetRef ref, {
  required String code,
  String? roomId,
  ValueChanged<String>? onKeepCurrentMatch,
}) async {
  if (ref.read(gameControllerProvider).isLoading) return null;
  final controller = ref.read(gameControllerProvider.notifier);
  final joined = await controller.joinRoomByCode(code, expectedRoomId: roomId);
  if (!context.mounted || joined != null) return joined;
  final error = ref.read(gameControllerProvider).error;
  final activeId = error is RoomAccessError ? error.activeRoomId : null;
  if (activeId == null) return null;

  final confirmed = await showRoomSwitchConfirmation(context);
  if (!context.mounted) return null;
  if (confirmed != true) {
    controller.clearRoomSwitchConfirmation(activeId);
    onKeepCurrentMatch?.call(activeId);
    return null;
  }
  return controller.joinRoomByCode(
    code,
    expectedRoomId: roomId,
    confirmedDepartureRoomId: activeId,
  );
}

Future<bool?> showRoomSwitchConfirmation(BuildContext context) => AppDialog.confirm(
      context,
      title: 'Join this room?',
      message: 'You’ll leave your current match if you join this room.',
      action: 'Leave and Join',
    );
