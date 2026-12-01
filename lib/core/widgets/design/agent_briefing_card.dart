// Created by Hamza Ali on 2026-11-25.
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_gradients.dart';
import '../../theme/app_typography.dart';
import 'app_icon.dart';
import 'app_icon_button.dart';
import 'app_surface.dart';
import 'async_feedback.dart';

typedef AgentRoleCount = ({String label, int count, Color color});

/// Both the timed briefing and the toolbar dialog use this Figma flip card.
class AgentBriefingCard extends StatelessWidget {
  const AgentBriefingCard({
    super.key,
    required this.revealed,
    required this.roleCard,
    required this.counts,
    this.onFlip,
  });

  final bool revealed;
  final VoidCallback? onFlip;
  final Widget roleCard;
  final List<AgentRoleCount> counts;

  @override
  Widget build(BuildContext context) => Stack(children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: AnimatedBuilder(
              animation: animation,
              child: child,
              builder: (_, child) {
                final direction = child!.key == const ValueKey('role') ? -1 : 1;
                return Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, .001)
                    ..rotateY((1 - animation.value) * direction * 1.55),
                  child: child,
                );
              },
            ),
          ),
          child: SizedBox(
            key: ValueKey(revealed ? 'role' : 'counts'),
            width: double.infinity,
            child: revealed ? roleCard : AgentBriefingTeamFace(counts: counts),
          ),
        ),
        if (onFlip != null)
          Positioned(
            top: 10,
            right: 10,
            child: AppIconButton(
              icon: AppGlyph.next,
              label: revealed ? 'Show team breakdown' : 'Show secret role',
              onPressed: onFlip,
              size: 44,
            ),
          ),
      ]);
}

class AgentBriefingTeamFace extends StatelessWidget {
  const AgentBriefingTeamFace({super.key, required this.counts});

  final List<AgentRoleCount> counts;

  @override
  Widget build(BuildContext context) {
    final total = counts.fold(0, (sum, item) => sum + item.count);
    return AppSurface(
      radius: 24,
      glass: true,
      gradient: AppGradients.phasePanel,
      borderGradient: AppGradients.neon,
      padding: const EdgeInsets.fromLTRB(24, 76, 24, 42),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(total.toString().padLeft(2, '0'),
            style: AppTypography.uiTitle
                .copyWith(fontSize: 42, color: AppColors.figmaPink)),
        const Text('Agents', style: AppTypography.uiBody),
        const SizedBox(height: 18),
        if (total == 0)
          const AsyncFeedback(message: 'Team breakdown is unavailable.')
        else
          for (final item in counts)
            _AgentCountRow(key: ValueKey(item.label), item: item),
      ]),
    );
  }
}

class _AgentCountRow extends StatelessWidget {
  const _AgentCountRow({super.key, required this.item});

  final AgentRoleCount item;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF342044),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(
              text: '${item.count} ',
              style: TextStyle(color: item.color, fontWeight: FontWeight.w700),
            ),
            TextSpan(text: item.label),
          ]),
          textAlign: TextAlign.center,
          style: AppTypography.uiBody,
        ),
      );
}
