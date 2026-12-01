// Created by Hamza Ali on 2026-11-28.

abstract final class GamePhaseTiming {
  static const agentRoleReveal = Duration(seconds: 5);
  static const agentTeamOverview = Duration(seconds: 10);
  static final agentBriefing = agentRoleReveal + agentTeamOverview;

  static bool showAgentRole(int secondsRemaining) =>
      secondsRemaining > agentTeamOverview.inSeconds;
  static const eliminationDecision = Duration(seconds: 5);
  static const nightAction = Duration(seconds: 20);
  static const sunriseBriefing = Duration(seconds: 15);
  static const discussion = Duration(minutes: 4);

  /// Round up so the displayed countdown includes its final partial second.
  static int secondsUntil(DateTime? deadline, DateTime now) {
    if (deadline == null) return 0;
    final remaining = deadline.difference(now).inMilliseconds;
    return remaining <= 0 ? 0 : (remaining + 999) ~/ 1000;
  }

  /// Older rooms scheduled one deadline for the entire discussion phase.
  static DateTime? legacySunriseEnd(DateTime? discussionEnd) =>
      discussionEnd?.subtract(discussion - const Duration(seconds: 40));
}
