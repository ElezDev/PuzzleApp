import 'dart:math';

import 'package:flutter/material.dart';

/// One stop on a game's level path.
class LevelSpec {
  final String gameId;
  final int number;

  const LevelSpec(this.gameId, this.number);

  /// The difficulty passed to the game screen for this level.
  String get difficulty => GameLevels.difficultyFor(number);

  /// 0-based chapter index (each chapter groups [GameLevels.perChapter]).
  int get chapter => (number - 1) ~/ GameLevels.perChapter;

  bool get isBoss => number % GameLevels.perChapter == 0;

  /// Score needed for 2 and 3 stars. Passing the level (winning) is 1 star.
  int get twoStarScore => GameLevels.targetScore(gameId, number, 2);
  int get threeStarScore => GameLevels.targetScore(gameId, number, 3);
}

/// Result of finishing a level, exposed so the result dialog can celebrate it.
class LevelOutcome {
  final LevelSpec level;
  final int stars;
  final bool passed;
  final bool newBest;
  final bool unlockedNext;

  const LevelOutcome({
    required this.level,
    required this.stars,
    required this.passed,
    required this.newBest,
    required this.unlockedNext,
  });
}

class LevelChapter {
  final String nameEs;
  final String nameEn;
  final List<Color> colors;
  final IconData icon;

  const LevelChapter(this.nameEs, this.nameEn, this.colors, this.icon);
}

class GameLevels {
  static const int levelsPerGame = 100;
  static const int perChapter = 20;

  static const List<LevelChapter> chapters = [
    LevelChapter('Valle Neón', 'Neon Valley', [
      Color(0xFF2E1F6B),
      Color(0xFF5B3CC4),
    ], Icons.park_rounded),
    LevelChapter('Océano Cristal', 'Crystal Ocean', [
      Color(0xFF0B3C5D),
      Color(0xFF1C8FB8),
    ], Icons.water_rounded),
    LevelChapter('Desierto Solar', 'Solar Desert', [
      Color(0xFF6B2A0B),
      Color(0xFFE07B26),
    ], Icons.wb_sunny_rounded),
    LevelChapter('Volcán Rubí', 'Ruby Volcano', [
      Color(0xFF4A0D1F),
      Color(0xFFC2185B),
    ], Icons.local_fire_department_rounded),
    LevelChapter('Galaxia Élite', 'Elite Galaxy', [
      Color(0xFF0A0A23),
      Color(0xFF3D2C8D),
    ], Icons.auto_awesome_rounded),
  ];

  static String difficultyFor(int level) {
    if (level <= 30) return 'Fácil';
    if (level <= 70) return 'Medio';
    return 'Difícil';
  }

  /// Base score for 2★ / 3★ on the first level of the easy tier. Tuned to
  /// each game's own scoring so the targets feel reachable but not free.
  static const Map<String, List<int>> _baseTargets = {
    'tic_tac_toe': [100, 100],
    'memory': [110, 150],
    'slide_puzzle': [110, 150],
    'pattern': [120, 200],
    'sudoku': [160, 220],
    'color_match': [100, 160],
    '2048': [2500, 5000],
    'breakout': [300, 450],
    'minesweeper': [180, 260],
    'hangman': [80, 130],
    'tetris': [1200, 2500],
    'gems': [1, 1], // new games compute their own targets
    'snake': [1, 1],
    'space': [1, 1],
    'stack': [1, 1],
    'hop': [1, 1],
  };

  /// Games that build their own level parameters and report stars directly
  /// through the score (see [nativeStars]).
  static const Set<String> nativeLevelGames = {
    'gems',
    'snake',
    'space',
    'stack',
    'hop',
  };

  static int targetScore(String gameId, int level, int stars) {
    final base = _baseTargets[gameId] ?? [100, 150];
    final raw = stars >= 3 ? base[1] : base[0];
    // Grow inside each difficulty tier so every level asks a bit more.
    final tierStart = level <= 30 ? 1 : (level <= 70 ? 31 : 71);
    final step = level - tierStart;
    final growth = 1 + step * 0.025;
    return max(1, (raw * growth).round());
  }

  /// Tic-tac-toe on hard is unbeatable, so a draw counts as a pass there.
  static bool passed(String gameId, int level, bool won, int score) {
    if (won) return true;
    if (gameId == 'tic_tac_toe' && difficultyFor(level) == 'Difícil') {
      return score >= 30;
    }
    return false;
  }

  static int starsFor(LevelSpec level, bool won, int score) {
    if (!passed(level.gameId, level.number, won, score)) return 0;
    if (!won) return 1; // draw-pass
    if (nativeLevelGames.contains(level.gameId)) {
      return nativeStars(level.gameId, level.number, score);
    }
    if (score >= level.threeStarScore) return 3;
    if (score >= level.twoStarScore) return 2;
    return 1;
  }

  /// Star thresholds for the new arcade games, which scale with [level]
  /// directly instead of the three difficulty tiers.
  static int nativeStars(String gameId, int level, int score) {
    final t = nativeTargets(gameId, level);
    if (score >= t[2]) return 3;
    if (score >= t[1]) return 2;
    return 1;
  }

  /// [pass, 2★, 3★] score targets for the native-level games.
  static List<int> nativeTargets(String gameId, int level) {
    switch (gameId) {
      case 'gems':
        // Fewer moves and an extra gem colour make later levels harder.
        final pass = 900 + level * 6;
        return [pass, (pass * 1.3).round(), (pass * 1.6).round()];
      case 'snake':
        final pass = 60 + level * 4;
        return [pass, (pass * 1.4).round(), (pass * 1.9).round()];
      case 'space':
        // Clearing the wave ≈ pass; each life kept adds 150 bonus points.
        final pass = 150 + level * 7;
        return [pass, pass + 280, pass + 430];
      case 'hop':
        // Reaching the finish ≈ pass; coins and a fast time earn the stars.
        final pass = (25 + (level * 0.75).round()) * 10;
        return [pass, pass + 120, pass + 260];
      case 'stack':
        final pass = 80 + level * 3;
        return [pass, (pass * 1.35).round(), (pass * 1.7).round()];
      default:
        return [1, 1, 1];
    }
  }

  /// Level number to use when a native game is opened in free play.
  static int freePlayLevel(String difficulty) {
    switch (difficulty) {
      case 'Difícil':
        return 75;
      case 'Medio':
        return 35;
      default:
        return 5;
    }
  }
}
