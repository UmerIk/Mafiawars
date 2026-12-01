// Created by Hamza Ali on 2026-12-01.
enum AgentPresence {
  online('online', 'Online'),
  inGame('in_game', 'In game'),
  offline('offline', 'Offline');

  const AgentPresence(this.value, this.label);

  final String value;
  final String label;

  static const renewInterval = Duration(minutes: 1);
  static const lease = Duration(minutes: 2);

  static AgentPresence fromValue(String? value) => switch (value) {
        'online' => online,
        'in_game' => inGame,
        _ => offline,
      };

  static AgentPresence resolve(
      String? value, DateTime? lastActive, DateTime now) {
    if (lastActive == null || !now.isBefore(lastActive.add(lease))) {
      return offline;
    }
    return fromValue(value);
  }
}
