// Created by Hamza Ali on 2026-11-27.
import '../../../../core/widgets/design/app_icon.dart';
import '../../domain/entities/game_room_entity.dart';

/// Shared role marks for player cards and role reveals. The Doctor uses its label.
extension PlayerRoleGlyph on PlayerRole {
  AppGlyph? get glyph => switch (this) {
        PlayerRole.mafia || PlayerRole.snitch => AppGlyph.agent,
        PlayerRole.doctor => null,
        PlayerRole.detective => AppGlyph.search,
        PlayerRole.civilian => AppGlyph.user,
      };
}
