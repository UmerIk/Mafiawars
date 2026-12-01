// Created by Hamza Ali on 2026-11-25.
import 'package:flutter/material.dart';
import 'app_icon.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_gradients.dart';
import '../../theme/app_typography.dart';
import 'agent_avatar.dart';
import 'app_surface.dart';

/// Shared targeting/voting chip. The owning feature controls selection/eligibility.
class AgentChip extends StatelessWidget {
  const AgentChip(
      {super.key,
      required this.name,
      required this.avatar,
      this.onTap,
      this.selected = false,
      this.enabled = true,
      this.color = AppColors.figmaPink,
      this.avatarSize = 36,
      this.fontSize = 12,
      this.selectedIcon,
      this.marker,
      this.minimumHeight = 0,
      this.borderGradient = AppGradients.neon,
      this.voters = const []});
  final String name, avatar;
  final double avatarSize, fontSize, minimumHeight;
  final Widget? marker;
  final AppGlyph? selectedIcon;
  final Gradient borderGradient;
  final VoidCallback? onTap;
  final bool selected, enabled;
  final Color color;
  final List<String> voters;
  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: Opacity(
          opacity: enabled ? 1 : .45,
          child: AppSurface(
              radius: 28,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              onTap: enabled ? onTap : null,
              borderGradient: selected
                  ? LinearGradient(colors: [color, color])
                  : borderGradient,
              borderWidth: selected ? 2 : 1,
              child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minimumHeight),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    AgentAvatar(value: avatar, size: avatarSize),
                    const SizedBox(width: 6),
                    Flexible(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(name,
                              overflow: TextOverflow.ellipsis,
                              maxLines: 1,
                              style: AppTypography.uiCaption
                                  .copyWith(fontSize: fontSize, height: 1.2)),
                          if (marker != null) marker!,
                          if (selected && selectedIcon != null)
                            AppIcon(selectedIcon, color: color, size: 20),
                          if (voters.isNotEmpty) _VoteAvatars(voters: voters),
                        ]))
                  ])))));
}

/// Keep four avatar slots and combine the fourth and later votes in its badge.
class _VoteAvatars extends StatelessWidget {
  const _VoteAvatars({required this.voters});

  final List<String> voters;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${voters.length} ${voters.length == 1 ? 'vote' : 'votes'}',
        excludeSemantics: true,
        child: Wrap(children: [
          for (final (index, avatar) in voters.take(4).indexed)
            Stack(alignment: Alignment.center, children: [
              AgentAvatar(value: avatar, size: 16),
              if (index == 3 && voters.length > 4)
                Container(
                  width: 16,
                  height: 16,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                      color: Color(0xD9201429), shape: BoxShape.circle),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('+${voters.length - 3}',
                        style: AppTypography.uiCaption.copyWith(
                            fontSize: 9, fontWeight: FontWeight.w700)),
                  ),
                ),
            ]),
        ]),
      );
}
