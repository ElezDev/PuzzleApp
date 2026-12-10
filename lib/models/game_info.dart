import 'package:flutter/material.dart';

class GameInfo {
  final String id;
  final String name;
  final String description;
  final IconData icon;
  final Color color;
  final Color gradientEnd;
  final String category;
  final bool supportsMultiplayer;
  final int requiredLevel;

  /// Highlighted in the home carousel as a premium arcade title.
  final bool featured;

  const GameInfo({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.color,
    required this.gradientEnd,
    required this.category,
    this.supportsMultiplayer = false,
    this.requiredLevel = 1,
    this.featured = false,
  });

  static GameInfo byId(String id) =>
      allGames.firstWhere((g) => g.id == id, orElse: () => allGames.first);

  /// Games unlock one at a time: [requiredLevel] equals the player level
  /// needed to play it. Triqui is available from the start (level 1) and the
  /// "top" games sit at the highest levels to reward progression.
  static const List<GameInfo> allGames = [
    GameInfo(
      id: 'hop',
      name: 'Salto Urbano',
      description: 'Cruza calles, ríos y vías hasta la meta',
      icon: Icons.directions_walk_rounded,
      color: Color(0xFF26C6DA),
      gradientEnd: Color(0xFF5C7CFA),
      category: 'Arcade Pro',
      // TEMPORAL para pruebas: el valor final es 15 (juego de nivel máximo).
      requiredLevel: 1,
      featured: true,
    ),
    GameInfo(
      id: 'gems',
      name: 'Joyas Neón',
      description: 'Combina 3 o más gemas y desata combos',
      icon: Icons.diamond_rounded,
      color: Color(0xFFE040FB),
      gradientEnd: Color(0xFF7C4DFF),
      category: 'Arcade Pro',
      requiredLevel: 1,
      featured: true,
    ),
    GameInfo(
      id: 'space',
      name: 'Galaxia',
      description: 'Pilota tu nave y destruye oleadas enemigas',
      icon: Icons.rocket_launch_rounded,
      color: Color(0xFF00B0FF),
      gradientEnd: Color(0xFF304FFE),
      category: 'Arcade Pro',
      requiredLevel: 1,
      featured: true,
    ),
    GameInfo(
      id: 'snake',
      name: 'Serpiente Neón',
      description: 'Come, crece y esquiva los muros',
      icon: Icons.timeline_rounded,
      color: Color(0xFF00E676),
      gradientEnd: Color(0xFF00897B),
      category: 'Arcade Pro',
      requiredLevel: 2,
      featured: true,
    ),
    GameInfo(
      id: 'stack',
      name: 'Torre',
      description: 'Apila bloques perfectos hasta el cielo',
      icon: Icons.layers_rounded,
      color: Color(0xFFFF9100),
      gradientEnd: Color(0xFFFF3D00),
      category: 'Arcade Pro',
      requiredLevel: 3,
      featured: true,
    ),
    GameInfo(
      id: 'tic_tac_toe',
      name: 'Triqui',
      description: 'El clásico tres en raya',
      icon: Icons.grid_3x3_rounded,
      color: Color(0xFF6C63FF),
      gradientEnd: Color(0xFF8B83FF),
      category: 'Clásicos',
      supportsMultiplayer: true,
      requiredLevel: 1,
    ),
    GameInfo(
      id: 'memory',
      name: 'Memoria',
      description: 'Encuentra los pares ocultos',
      icon: Icons.psychology_rounded,
      color: Color(0xFFFF6B9D),
      gradientEnd: Color(0xFFFF8FB1),
      category: 'Memoria',
      requiredLevel: 2,
    ),
    GameInfo(
      id: 'slide_puzzle',
      name: 'Deslizar',
      description: 'Ordena las piezas deslizando',
      icon: Icons.view_comfy_rounded,
      color: Color(0xFF4ECDC4),
      gradientEnd: Color(0xFF6EE7DE),
      category: 'Lógica',
      requiredLevel: 3,
    ),
    GameInfo(
      id: 'pattern',
      name: 'Patrones',
      description: 'Repite la secuencia de colores',
      icon: Icons.palette_rounded,
      color: Color(0xFFFFBE76),
      gradientEnd: Color(0xFFFFD093),
      category: 'Memoria',
      requiredLevel: 4,
    ),
    GameInfo(
      id: 'sudoku',
      name: 'Sudoku',
      description: 'Completa la cuadrícula numérica',
      icon: Icons.apps_rounded,
      color: Color(0xFF45B7D1),
      gradientEnd: Color(0xFF6CCFE0),
      category: 'Lógica',
      requiredLevel: 5,
    ),
    GameInfo(
      id: 'color_match',
      name: 'Color Match',
      description: 'Acierta el color correcto',
      icon: Icons.colorize_rounded,
      color: Color(0xFFFF6B6B),
      gradientEnd: Color(0xFFFF8E8E),
      category: 'Reflejos',
      requiredLevel: 6,
    ),
    GameInfo(
      id: '2048',
      name: '2048',
      description: 'Une los números y llega a 2048',
      icon: Icons.grid_on_rounded,
      color: Color(0xFFF97F51),
      gradientEnd: Color(0xFFFFA26B),
      category: 'Números',
      requiredLevel: 7,
    ),
    GameInfo(
      id: 'breakout',
      name: 'Breakout',
      description: 'Rompe los bloques, la pelota acelera',
      icon: Icons.sports_baseball_rounded,
      color: Color(0xFFFF5252),
      gradientEnd: Color(0xFFFF7B7B),
      category: 'Arcade',
      requiredLevel: 8,
    ),
    GameInfo(
      id: 'minesweeper',
      name: 'Buscaminas',
      description: 'Despeja el campo sin pisar minas',
      icon: Icons.flag_rounded,
      color: Color(0xFF2C3E50),
      gradientEnd: Color(0xFF4A6572),
      category: 'Lógica',
      requiredLevel: 9,
    ),
    GameInfo(
      id: 'hangman',
      name: 'Adivina la palabra',
      description: 'Adivina la palabra letra a letra',
      icon: Icons.spellcheck_rounded,
      color: Color(0xFF9B51E0),
      gradientEnd: Color(0xFFB983FF),
      category: 'Palabras',
      requiredLevel: 10,
    ),
    GameInfo(
      id: 'tetris',
      name: 'Tetris',
      description: 'Completa líneas mientras todo cae más rápido',
      icon: Icons.view_module_rounded,
      color: Color(0xFF00BCD4),
      gradientEnd: Color(0xFF4DD0E1),
      category: 'Arcade Pro',
      requiredLevel: 11,
    ),
  ];
}
