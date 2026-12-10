import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../models/game_info.dart';
import '../models/game_levels.dart';
import '../providers/app_provider.dart';
import '../screens/games/breakout_screen.dart';
import '../screens/games/color_match_screen.dart';
import '../screens/games/game_2048_screen.dart';
import '../screens/games/gems_screen.dart';
import '../screens/games/hangman_screen.dart';
import '../screens/games/hop_screen.dart';
import '../screens/games/memory_screen.dart';
import '../screens/games/minesweeper_screen.dart';
import '../screens/games/pattern_screen.dart';
import '../screens/games/slide_puzzle_screen.dart';
import '../screens/games/snake_screen.dart';
import '../screens/games/space_screen.dart';
import '../screens/games/stack_screen.dart';
import '../screens/games/sudoku_screen.dart';
import '../screens/games/tetris_screen.dart';
import '../screens/games/tic_tac_toe_screen.dart';
import '../screens/level_map_screen.dart';
import '../widgets/game_background.dart';
import '../widgets/lives.dart';

/// Single place that knows how to build and open every game.
class GameLauncher {
  static Widget? buildScreen(
    String id, {
    String? difficulty,
    int? levelNumber,
    Set<String> boosters = const {},
  }) {
    switch (id) {
      case 'tic_tac_toe':
        return TicTacToeScreen(initialDifficulty: difficulty);
      case 'memory':
        return MemoryScreen(initialDifficulty: difficulty);
      case 'slide_puzzle':
        return SlidePuzzleScreen(initialDifficulty: difficulty);
      case 'pattern':
        return PatternScreen(initialDifficulty: difficulty);
      case 'sudoku':
        return SudokuScreen(initialDifficulty: difficulty);
      case 'color_match':
        return ColorMatchScreen(initialDifficulty: difficulty);
      case '2048':
        return Game2048Screen(initialDifficulty: difficulty);
      case 'minesweeper':
        return MinesweeperScreen(initialDifficulty: difficulty);
      case 'breakout':
        return BreakoutScreen(initialDifficulty: difficulty);
      case 'hangman':
        return HangmanScreen(initialDifficulty: difficulty);
      case 'tetris':
        return TetrisScreen(initialDifficulty: difficulty);
      case 'gems':
        return GemsScreen(
          initialDifficulty: difficulty,
          levelNumber: levelNumber,
          boosters: boosters,
        );
      case 'snake':
        return SnakeScreen(
          initialDifficulty: difficulty,
          levelNumber: levelNumber,
          boosters: boosters,
        );
      case 'space':
        return SpaceScreen(
          initialDifficulty: difficulty,
          levelNumber: levelNumber,
          boosters: boosters,
        );
      case 'hop':
        return HopScreen(
          initialDifficulty: difficulty,
          levelNumber: levelNumber,
          boosters: boosters,
        );
      case 'stack':
        return StackScreen(
          initialDifficulty: difficulty,
          levelNumber: levelNumber,
          boosters: boosters,
        );
    }
    return null;
  }

  static Route<T> _route<T>(Widget screen) => PageRouteBuilder<T>(
    pageBuilder: (_, _, _) => screen,
    transitionsBuilder: (_, a, _, child) {
      final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween(begin: 0.94, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
    transitionDuration: const Duration(milliseconds: 380),
  );

  static bool _checkUnlocked(BuildContext context, GameInfo game) {
    final provider = context.read<AppProvider>();
    if (provider.level >= game.requiredLevel) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          AppStrings.of(context).lockedUntilLevel(game.requiredLevel),
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
    return false;
  }

  /// Opens the level path for [game] (the default entry point from home).
  static Future<void> openLevelMap(BuildContext context, GameInfo game) async {
    if (!_checkUnlocked(context, game)) return;
    await Navigator.of(context).push(_route(LevelMapScreen(game: game)));
  }

  /// Opens [game] directly. With [level], the run counts toward the path.
  static Future<void> play(
    BuildContext context,
    GameInfo game, {
    LevelSpec? level,
    String? difficulty,
    Set<String> boosters = const {},
  }) async {
    if (!_checkUnlocked(context, game)) return;
    final provider = context.read<AppProvider>();
    if (level != null && provider.lives <= 0) {
      final hasLife = await showLivesSheet(context);
      if (!hasLife || !context.mounted) return;
    }
    final used = level != null
        ? provider.useBoosters(boosters)
        : const <String>{};
    final screen = buildScreen(
      game.id,
      difficulty: level?.difficulty ?? difficulty,
      levelNumber: level?.number,
      boosters: used,
    );
    if (screen == null) return;
    if (level != null) {
      provider.startLevel(level);
      provider.consumeLife();
    } else {
      provider.endLevelSession();
    }
    provider.sound.playGameMusic(game.id);
    await Navigator.of(
      context,
    ).push(_route(GameBackground(slot: game.id, child: screen)));
    provider.endLevelSession();
    provider.sound.playMenuMusic();
  }
}
