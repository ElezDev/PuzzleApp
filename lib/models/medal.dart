import 'package:flutter/material.dart';
import 'game_info.dart';

/// Keep thresholds aligned with award_medals in
/// supabase/migrations/001_init.sql.
enum MedalMetal { bronze, silver, gold }

enum MedalKind { wins, streak, level, daily, collection }

class MedalProgress {
  final int wins;
  final int bestStreak;
  final int level;
  final int dailyCompleted;
  final int distinctWins;

  const MedalProgress({
    required this.wins,
    required this.bestStreak,
    required this.level,
    required this.dailyCompleted,
    required this.distinctWins,
  });
}

class MedalDef {
  final String id;
  final MedalMetal metal;
  final MedalKind kind;
  final int threshold;

  const MedalDef({
    required this.id,
    required this.metal,
    required this.kind,
    required this.threshold,
  });

  bool isEarned(MedalProgress progress) {
    switch (kind) {
      case MedalKind.wins:
        return progress.wins >= threshold;
      case MedalKind.streak:
        return progress.bestStreak >= threshold;
      case MedalKind.level:
        return progress.level >= threshold;
      case MedalKind.daily:
        return progress.dailyCompleted >= threshold;
      case MedalKind.collection:
        return progress.distinctWins >= threshold;
    }
  }

  IconData get icon {
    switch (kind) {
      case MedalKind.wins:
        return Icons.emoji_events_rounded;
      case MedalKind.streak:
        return Icons.local_fire_department_rounded;
      case MedalKind.level:
        return Icons.trending_up_rounded;
      case MedalKind.daily:
        return Icons.calendar_month_rounded;
      case MedalKind.collection:
        return Icons.apps_rounded;
    }
  }

  Color get color {
    switch (metal) {
      case MedalMetal.bronze:
        return const Color(0xFFCD7F32);
      case MedalMetal.silver:
        return const Color(0xFF8D9AAB);
      case MedalMetal.gold:
        return const Color(0xFFE0A100);
    }
  }
}

class MedalCatalog {
  static final List<MedalDef> all = [
    const MedalDef(
      id: 'wins_1',
      metal: MedalMetal.bronze,
      kind: MedalKind.wins,
      threshold: 1,
    ),
    const MedalDef(
      id: 'wins_25',
      metal: MedalMetal.silver,
      kind: MedalKind.wins,
      threshold: 25,
    ),
    const MedalDef(
      id: 'wins_100',
      metal: MedalMetal.gold,
      kind: MedalKind.wins,
      threshold: 100,
    ),
    const MedalDef(
      id: 'streak_3',
      metal: MedalMetal.bronze,
      kind: MedalKind.streak,
      threshold: 3,
    ),
    const MedalDef(
      id: 'streak_7',
      metal: MedalMetal.silver,
      kind: MedalKind.streak,
      threshold: 7,
    ),
    const MedalDef(
      id: 'streak_30',
      metal: MedalMetal.gold,
      kind: MedalKind.streak,
      threshold: 30,
    ),
    const MedalDef(
      id: 'level_5',
      metal: MedalMetal.silver,
      kind: MedalKind.level,
      threshold: 5,
    ),
    const MedalDef(
      id: 'level_11',
      metal: MedalMetal.gold,
      kind: MedalKind.level,
      threshold: 11,
    ),
    const MedalDef(
      id: 'daily_1',
      metal: MedalMetal.bronze,
      kind: MedalKind.daily,
      threshold: 1,
    ),
    const MedalDef(
      id: 'daily_7',
      metal: MedalMetal.silver,
      kind: MedalKind.daily,
      threshold: 7,
    ),
    const MedalDef(
      id: 'daily_30',
      metal: MedalMetal.gold,
      kind: MedalKind.daily,
      threshold: 30,
    ),
    MedalDef(
      id: 'collection_all',
      metal: MedalMetal.gold,
      kind: MedalKind.collection,
      threshold: GameInfo.allGames.length,
    ),
  ];

  static List<MedalDef> earned(MedalProgress progress) {
    return all.where((medal) => medal.isEarned(progress)).toList();
  }
}
