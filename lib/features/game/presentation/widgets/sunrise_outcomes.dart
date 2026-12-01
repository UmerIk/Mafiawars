// Created by Hamza Ali on 2026-11-25.
import 'package:flutter/material.dart';
import '../../../../core/widgets/design/design_components.dart';
import '../../domain/entities/game_room_entity.dart';

class SunriseOutcome {
  const SunriseOutcome(this.title, this.detail,
      {this.artwork, this.success, this.player, this.isAttack = false});

  final String title, detail;
  final String? artwork;
  final bool? success;
  final RoomPlayerEntity? player;
  final bool isAttack;
}

const _knife = 'assets/images/action_knife.png';
const _syringe = 'assets/images/action_syringe.png';
const _magnifier = 'assets/images/action_search.png';

/// Read old room summaries while new rounds supply explicit outcomes.
Map<String, String>? _legacyFacts(String? summary) {
  if (summary == null) return null;
  final saved = RegExp(
          r'^Mafia tried to kill someone but doctor saved that person and detective has made a (right|wrong) guess$')
      .firstMatch(summary);
  final killed = RegExp(
          r'^Mafia killed (\S+) , doctor saved the wrong person and detective has made a (right|wrong) guess$')
      .firstMatch(summary);
  if (saved == null && killed == null) return null;
  return {
    'mafia': saved != null ? 'blocked' : 'killed',
    if (killed != null) 'victimId': killed.group(1)!,
    'doctor': saved != null ? 'saved' : 'missed',
    'detective':
        (saved?.group(1) ?? killed?.group(2)) == 'right' ? 'correct' : 'wrong',
  };
}

List<SunriseOutcome> sunriseOutcomes(
    String? summary, List<RoomPlayerEntity> players,
    {Map<String, String>? facts}) {
  final results =
      facts?.containsKey('mafia') == true ? facts : _legacyFacts(summary);
  if (results == null) return [];
  final victimId = results['victimId'];
  final victim =
      players.where((player) => player.userId == victimId).firstOrNull;
  if (facts?.containsKey('mafia') != true && victimId != null && victim == null)
    return [];
  final doctor = results['doctor'];
  final detective = results['detective'];
  return [
    if (results['mafia'] == 'killed')
      SunriseOutcome(
          victim?.displayName ?? 'An agent', 'Has been killed by Mafia',
          player: victim, isAttack: true)
    else
      SunriseOutcome(
          'Mafia',
          results['mafia'] == 'blocked'
              ? 'Failed to kill an agent'
              : 'Did not kill an agent',
          artwork: _knife,
          isAttack: true,
          success: false),
    SunriseOutcome(
        'Doctor',
        switch (doctor) {
          'saved' => 'Saved the right agent',
          'missed' => 'Failed to save the agent',
          _ => 'Did not protect an agent',
        },
        artwork: _syringe,
        success: doctor == 'inactive' ? null : doctor == 'saved'),
    SunriseOutcome(
        'Detective',
        switch (detective) {
          'correct' => 'Made the right deduction',
          'wrong' => 'Did not identify a Mafia agent',
          _ => 'Did not investigate an agent',
        },
        artwork: _magnifier,
        success: detective == 'inactive' ? null : detective == 'correct'),
  ];
}

class SunriseOutcomeCard extends StatelessWidget {
  const SunriseOutcomeCard({super.key, required this.outcome});
  final SunriseOutcome outcome;

  @override
  Widget build(BuildContext context) {
    final victim = outcome.player;
    final killed = outcome.isAttack && outcome.artwork == null;
    final color =
        outcome.isAttack ? AppColors.neonCrimson : AppColors.publicBlue;
    return AppSurface(
      radius: 18,
      gradient:
          const LinearGradient(colors: [Color(0xFF311F40), Color(0xFF3A244B)]),
      borderGradient: killed
          ? const LinearGradient(colors: [Color(0xFFE31238), Color(0xFF76112B)])
          : AppGradients.rimLight,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Row(children: [
          if (victim != null)
            AgentAvatar(value: victim.avatarUrl, size: 48)
          else if (outcome.artwork != null)
            Image.asset(outcome.artwork!,
                width: 34, height: 34, excludeFromSemantics: true)
          else
            const AppIcon(AppGlyph.user, size: 34),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(outcome.title,
                  style: AppTypography.uiBody.copyWith(
                      fontSize: 20, fontWeight: FontWeight.w700, color: color)),
              Text(outcome.detail, style: AppTypography.uiBody),
            ],
          )),
          if (outcome.success != null)
            Padding(
              padding: const EdgeInsets.only(left: 10),
              child: Semantics(
                label: outcome.success! ? 'Successful' : 'Unsuccessful',
                child: AppIcon(
                    outcome.success! ? AppGlyph.confirm : AppGlyph.remove,
                    color: outcome.success!
                        ? AppColors.figmaPaletteGreen
                        : AppColors.neonCrimson,
                    size: 21),
              ),
            ),
        ]),
      ),
    );
  }
}
