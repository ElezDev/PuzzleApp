class LeaderboardEntry {
  final String id;
  final String username;
  final int level;
  final int totalXp;
  final String avatarId;
  final int gold;
  final int silver;
  final int bronze;

  const LeaderboardEntry({
    required this.id,
    required this.username,
    required this.level,
    required this.totalXp,
    required this.avatarId,
    required this.gold,
    required this.silver,
    required this.bronze,
  });
}
