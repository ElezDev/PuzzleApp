import 'package:flutter/material.dart';

/// A one-shot power-up chosen before starting a level of an arcade game.
class Booster {
  final String id;
  final String gameId;
  final IconData icon;
  final Color color;
  final int price;
  final String nameEs;
  final String nameEn;
  final String descEs;
  final String descEn;

  const Booster({
    required this.id,
    required this.gameId,
    required this.icon,
    required this.color,
    required this.price,
    required this.nameEs,
    required this.nameEn,
    required this.descEs,
    required this.descEn,
  });

  String name(bool es) => es ? nameEs : nameEn;
  String description(bool es) => es ? descEs : descEn;

  static const List<Booster> all = [
    Booster(
      id: 'gems_moves',
      gameId: 'gems',
      icon: Icons.add_circle_rounded,
      color: Color(0xFF00E5FF),
      price: 50,
      nameEs: '+5 movimientos',
      nameEn: '+5 moves',
      descEs: 'Empiezas con 5 movimientos extra',
      descEn: 'Start with 5 extra moves',
    ),
    Booster(
      id: 'gems_nova',
      gameId: 'gems',
      icon: Icons.brightness_7_rounded,
      color: Color(0xFFFFD54F),
      price: 60,
      nameEs: 'Nova inicial',
      nameEn: 'Starting nova',
      descEs: 'Una nova y dos gemas de línea en el tablero',
      descEn: 'A nova and two line gems on the board',
    ),
    Booster(
      id: 'space_shield',
      gameId: 'space',
      icon: Icons.shield_rounded,
      color: Color(0xFF69F0AE),
      price: 50,
      nameEs: 'Escudo',
      nameEn: 'Shield',
      descEs: 'Absorbe los dos primeros impactos',
      descEn: 'Absorbs the first two hits',
    ),
    Booster(
      id: 'space_power',
      gameId: 'space',
      icon: Icons.keyboard_double_arrow_up_rounded,
      color: Color(0xFFFF4081),
      price: 60,
      nameEs: 'Disparo triple',
      nameEn: 'Triple shot',
      descEs: 'Empiezas con el arma al máximo',
      descEn: 'Start with a fully powered weapon',
    ),
    Booster(
      id: 'snake_slow',
      gameId: 'snake',
      icon: Icons.slow_motion_video_rounded,
      color: Color(0xFF80D8FF),
      price: 40,
      nameEs: 'Cámara lenta',
      nameEn: 'Slow motion',
      descEs: 'La serpiente va un 30% más lenta',
      descEn: 'The snake moves 30% slower',
    ),
    Booster(
      id: 'snake_ghost',
      gameId: 'snake',
      icon: Icons.blur_on_rounded,
      color: Color(0xFFB388FF),
      price: 60,
      nameEs: 'Fantasma',
      nameEn: 'Ghost',
      descEs: 'Atraviesa un choque sin morir',
      descEn: 'Pass through one crash without dying',
    ),
    Booster(
      id: 'stack_wide',
      gameId: 'stack',
      icon: Icons.width_wide_rounded,
      color: Color(0xFFFFAB40),
      price: 40,
      nameEs: 'Base ancha',
      nameEn: 'Wide base',
      descEs: 'La torre empieza un 30% más ancha',
      descEn: 'The tower starts 30% wider',
    ),
    Booster(
      id: 'stack_auto',
      gameId: 'stack',
      icon: Icons.auto_fix_high_rounded,
      color: Color(0xFF69F0AE),
      price: 60,
      nameEs: 'Auto-perfecto',
      nameEn: 'Auto-perfect',
      descEs: 'Tus 3 próximos bloques caen perfectos',
      descEn: 'Your next 3 blocks land perfectly',
    ),
    Booster(
      id: 'hop_shield',
      gameId: 'hop',
      icon: Icons.shield_rounded,
      color: Color(0xFF69F0AE),
      price: 60,
      nameEs: 'Burbuja',
      nameEn: 'Bubble',
      descEs: 'Te salva de un choque o una caída al agua',
      descEn: 'Saves you from one crash or splash',
    ),
    Booster(
      id: 'hop_slow',
      gameId: 'hop',
      icon: Icons.slow_motion_video_rounded,
      color: Color(0xFF80D8FF),
      price: 50,
      nameEs: 'Tráfico lento',
      nameEn: 'Slow traffic',
      descEs: 'Autos, troncos y trenes un 30% más lentos',
      descEn: 'Cars, logs and trains 30% slower',
    ),
  ];

  static List<Booster> forGame(String gameId) =>
      all.where((b) => b.gameId == gameId).toList();

  static Booster? byId(String id) {
    for (final b in all) {
      if (b.id == id) return b;
    }
    return null;
  }
}

/// Star chests: each chapter of each game holds 60 stars and pays out at
/// 20, 40 and 60 stars. Coin amounts must match `chest_reward` in
/// supabase/migrations/002_economy.sql.
class StarChest {
  static const List<int> starThresholds = [20, 40, 60];
  static const List<int> coinRewards = [30, 50, 100];

  /// Boosters handed out by tier (only for games that have boosters).
  static const List<int> boosterRewards = [0, 1, 2];

  static String id(String gameId, int chapter, int tier) =>
      '${gameId}_c${chapter}_t${tier + 1}';
}
