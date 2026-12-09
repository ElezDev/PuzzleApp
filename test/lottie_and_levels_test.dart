import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lottie/lottie.dart';
import 'package:puzlessapp/models/game_levels.dart';

void main() {
  group('bundled Lottie animations', () {
    for (final name in [
      'star_pop',
      'level_pulse',
      'confetti',
      'sparkles',
      'trophy',
      'chest',
    ]) {
      test('$name decodes', () async {
        final bytes = await File('assets/lottie/$name.json').readAsBytes();
        final comp = await LottieComposition.fromBytes(bytes);
        expect(comp.duration.inMilliseconds, greaterThan(0));
        expect(comp.layers, isNotEmpty);
      });
    }
  });

  group('GameLevels', () {
    test('difficulty tiers', () {
      expect(GameLevels.difficultyFor(1), 'Fácil');
      expect(GameLevels.difficultyFor(31), 'Medio');
      expect(GameLevels.difficultyFor(100), 'Difícil');
    });

    test('losing gives no stars, winning at least one', () {
      const level = LevelSpec('memory', 1);
      expect(GameLevels.starsFor(level, false, 9999), 0);
      expect(GameLevels.starsFor(level, true, 0), 1);
      expect(GameLevels.starsFor(level, true, level.threeStarScore), 3);
    });

    test('hard tic-tac-toe draw passes', () {
      const level = LevelSpec('tic_tac_toe', 80);
      expect(GameLevels.starsFor(level, false, 30), 1);
    });

    test('native targets grow with level', () {
      for (final id in GameLevels.nativeLevelGames) {
        final a = GameLevels.nativeTargets(id, 1);
        final b = GameLevels.nativeTargets(id, 100);
        expect(b[0], greaterThan(a[0]), reason: id);
        expect(a[2], greaterThan(a[1]), reason: id);
      }
    });
  });
}
