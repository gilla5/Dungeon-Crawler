/// How a boss fight stands: what the bar at the top of the screen shows.
/// The boss sends one when the fight starts and one each time it changes.
class BossStatus {
  const BossStatus({
    required this.name,
    required this.life,
    required this.maxLife,
    required this.enraged,
  });

  final String name;
  final double life;
  final double maxLife;

  /// Whether the boss is in its second phase.
  final bool enraged;

  /// How full the bar is, from 0 to 1.
  double get fraction {
    if (maxLife <= 0) return 0;
    return (life / maxLife).clamp(0.0, 1.0);
  }

  @override
  bool operator ==(Object other) {
    return other is BossStatus &&
        other.name == name &&
        other.life == life &&
        other.maxLife == maxLife &&
        other.enraged == enraged;
  }

  @override
  int get hashCode => Object.hash(name, life, maxLife, enraged);
}
