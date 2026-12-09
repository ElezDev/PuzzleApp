import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../../core/sound_manager.dart';
import '../../l10n/app_strings.dart';
import '../../models/game_levels.dart';
import '../../providers/app_provider.dart';
import '../../widgets/game_result_dialog.dart';
import '../../widgets/premium.dart';

/// Neon snake. Speed, obstacles and wall rules scale with the level:
/// early levels wrap around the edges, later ones make the walls deadly.
class SnakeScreen extends StatefulWidget {
  const SnakeScreen({
    super.key,
    this.initialDifficulty,
    this.levelNumber,
    this.boosters = const {},
  });

  final String? initialDifficulty;
  final int? levelNumber;

  /// Boosters bought for this run; they only apply to the first attempt.
  final Set<String> boosters;

  @override
  State<SnakeScreen> createState() => _SnakeScreenState();
}

class _SnakeScreenState extends State<SnakeScreen>
    with SingleTickerProviderStateMixin {
  static const int _cols = 17;
  static const int _rows = 23;

  final Random _rnd = Random();
  late final Ticker _ticker;
  Duration? _last;
  double _acc = 0;
  double _clock = 0; // seconds, for pulsing effects

  late int _level;
  late List<int> _targets;
  late double _stepMs;
  late bool _wrap;

  List<Point<int>> _snake = [];
  List<Point<int>> _prevSnake = [];
  Point<int> _dir = const Point(1, 0);
  final List<Point<int>> _queued = [];
  Set<Point<int>> _walls = {};
  Point<int> _food = const Point(0, 0);
  Point<int>? _golden;
  double _goldenTtl = 0;

  int _score = 0;
  int _combo = 0;
  double _sinceEat = 99;
  bool _running = false;
  bool _over = false;
  Offset? _panStart;
  bool _boostersUsed = false;
  int _ghost = 0;

  @override
  void initState() {
    super.initState();
    _level =
        widget.levelNumber ??
        GameLevels.freePlayLevel(widget.initialDifficulty ?? 'Fácil');
    _ticker = createTicker(_tick);
    _reset();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _reset() {
    _targets = GameLevels.nativeTargets('snake', _level);
    _stepMs = max(65, 175 - _level * 1.1);
    _ghost = 0;
    if (!_boostersUsed) {
      _boostersUsed = true;
      if (widget.boosters.contains('snake_slow')) _stepMs *= 1.3;
      if (widget.boosters.contains('snake_ghost')) _ghost = 1;
    }
    _wrap = _level <= 20;
    final cy = _rows ~/ 2;
    _snake = [Point(5, cy), Point(4, cy), Point(3, cy)];
    _prevSnake = List.of(_snake);
    _dir = const Point(1, 0);
    _queued.clear();
    _walls = _buildWalls();
    _score = 0;
    _combo = 0;
    _sinceEat = 99;
    _golden = null;
    _running = false;
    _over = false;
    _acc = 0;
    _food = _freeCell();
    if (_ticker.isActive) _ticker.stop();
    _last = null;
  }

  Set<Point<int>> _buildWalls() {
    final walls = <Point<int>>{};
    if (_level <= 8) return walls;
    // Deterministic per level so a level always has the same layout.
    final rnd = Random(_level * 7919);
    final pieces = min(14, 1 + (_level - 8) ~/ 6);
    for (var i = 0; i < pieces; i++) {
      final horizontal = rnd.nextBool();
      final len = 3 + rnd.nextInt(4);
      final x = 1 + rnd.nextInt(_cols - 2 - (horizontal ? len : 0));
      final y = 1 + rnd.nextInt(_rows - 2 - (horizontal ? 0 : len));
      for (var k = 0; k < len; k++) {
        final p = horizontal ? Point(x + k, y) : Point(x, y + k);
        // Keep the starting lane clear.
        if ((p.y - _rows ~/ 2).abs() <= 1) continue;
        walls.add(p);
      }
    }
    return walls;
  }

  Point<int> _freeCell() {
    while (true) {
      final p = Point(_rnd.nextInt(_cols), _rnd.nextInt(_rows));
      if (!_snake.contains(p) &&
          !_walls.contains(p) &&
          p != _golden &&
          p != _food) {
        return p;
      }
    }
  }

  void _steer(Point<int> d) {
    if (_over) return;
    if (!_running) {
      _running = true;
      _ticker.start();
    }
    final last = _queued.isNotEmpty ? _queued.last : _dir;
    if (d == last || (d.x == -last.x && d.y == -last.y)) return;
    if (_queued.length < 2) _queued.add(d);
  }

  void _tick(Duration now) {
    final dt = _last == null ? 0.0 : (now - _last!).inMicroseconds / 1e6;
    _last = now;
    _clock += dt;
    if (!_running || _over) return;
    _acc += dt * 1000;
    _sinceEat += dt;
    if (_golden != null) {
      _goldenTtl -= dt;
      if (_goldenTtl <= 0) _golden = null;
    }
    while (_acc >= _stepMs && !_over) {
      _acc -= _stepMs;
      _step();
    }
    setState(() {});
  }

  void _step() {
    if (_queued.isNotEmpty) _dir = _queued.removeAt(0);
    final head = _snake.first;
    var next = Point(head.x + _dir.x, head.y + _dir.y);
    if (_wrap) {
      next = Point((next.x + _cols) % _cols, (next.y + _rows) % _rows);
    } else if (next.x < 0 || next.y < 0 || next.x >= _cols || next.y >= _rows) {
      if (!_useGhost()) {
        _die();
        return;
      }
      next = Point((next.x + _cols) % _cols, (next.y + _rows) % _rows);
    }
    final grows = next == _food || next == _golden;
    final body = grows ? _snake : _snake.sublist(0, _snake.length - 1);
    if ((body.contains(next) || _walls.contains(next)) && !_useGhost()) {
      _die();
      return;
    }
    _prevSnake = List.of(_snake);
    _snake = [next, ...body];

    final sound = context.read<AppProvider>().sound;
    if (next == _food) {
      _combo = _sinceEat < 3.5 ? _combo + 1 : 1;
      _sinceEat = 0;
      _score += 10 * min(_combo, 5);
      _food = _freeCell();
      sound.play(Sfx.eat);
      if (_combo >= 2) sound.playCombo(_combo - 1);
      if (_golden == null && _rnd.nextDouble() < 0.22) {
        _golden = _freeCell();
        _goldenTtl = 6;
      }
    } else if (next == _golden) {
      _score += 50;
      _golden = null;
      sound.play(Sfx.golden);
    }
    if (_score >= _targets[2]) _finish(true);
  }

  /// Spends the ghost booster to survive one crash.
  bool _useGhost() {
    if (_ghost <= 0) return false;
    _ghost--;
    context.read<AppProvider>().sound.play(Sfx.shield);
    return true;
  }

  void _die() {
    context.read<AppProvider>().sound.play(Sfx.crash);
    _finish(_score >= _targets[0]);
  }

  void _finish(bool won) {
    if (_over) return;
    _over = true;
    _running = false;
    _ticker.stop();
    final provider = context.read<AppProvider>();
    if (won) provider.sound.playWin();
    provider.recordGame(
      gameType: 'snake',
      difficulty: widget.initialDifficulty ?? GameLevels.difficultyFor(_level),
      score: _score,
      won: won,
    );
    Future.delayed(const Duration(milliseconds: 700), () {
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => GameResultDialog(
          won: won,
          score: _score,
          gameTitle: AppStrings.of(context).gameName('snake'),
          onPlayAgain: () {
            Navigator.pop(context);
            setState(_reset);
          },
          onGoHome: () {
            Navigator.pop(context);
            Navigator.pop(context);
          },
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    const neon = Color(0xFF00E676);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF001F1A), Color(0xFF00332B), Color(0xFF000F0D)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              ArcadeHud(
                title: strings.gameName('snake'),
                level: widget.levelNumber,
                color: neon,
                stats: [
                  HudStat(
                    icon: Icons.star_rounded,
                    value: '$_score',
                    color: const Color(0xFFFFD54F),
                  ),
                  HudStat(
                    icon: Icons.flag_rounded,
                    value: '${_targets[0]}',
                    color: neon,
                  ),
                  HudStat(
                    icon: Icons.local_fire_department_rounded,
                    value: 'x${max(1, min(_combo, 5))}',
                    color: const Color(0xFFFF6E40),
                  ),
                  if (_ghost > 0)
                    const HudStat(
                      icon: Icons.blur_on_rounded,
                      value: '1',
                      color: Color(0xFFB388FF),
                    ),
                ],
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final cell = min(
                      (box.maxWidth - 24) / _cols,
                      (box.maxHeight - 24) / _rows,
                    );
                    final w = cell * _cols, h = cell * _rows;
                    final t = _running ? (_acc / _stepMs).clamp(0.0, 1.0) : 1.0;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _steer(_dir),
                      onPanStart: (d) => _panStart = d.localPosition,
                      onPanUpdate: (d) {
                        final s = _panStart;
                        if (s == null) return;
                        final delta = d.localPosition - s;
                        if (delta.distance < 18) return;
                        _steer(
                          delta.dx.abs() > delta.dy.abs()
                              ? Point(delta.dx.sign.toInt(), 0)
                              : Point(0, delta.dy.sign.toInt()),
                        );
                        _panStart = d.localPosition;
                      },
                      child: Center(
                        child: Container(
                          width: w + 8,
                          height: h + 8,
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            color: Colors.black.withValues(alpha: 0.4),
                            border: Border.all(
                              color: _wrap
                                  ? neon.withValues(alpha: 0.25)
                                  : const Color(
                                      0xFFFF5252,
                                    ).withValues(alpha: 0.7),
                              width: 2,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: neon.withValues(alpha: 0.15),
                                blurRadius: 24,
                              ),
                            ],
                          ),
                          child: Stack(
                            children: [
                              CustomPaint(
                                size: Size(w, h),
                                painter: _SnakePainter(
                                  snake: _snake,
                                  prev: _prevSnake,
                                  t: t,
                                  cell: cell,
                                  food: _food,
                                  golden: _golden,
                                  walls: _walls,
                                  clock: _clock,
                                  cols: _cols,
                                  rows: _rows,
                                ),
                              ),
                              if (!_running && !_over)
                                Positioned.fill(
                                  child: Center(
                                    child: GlassCard(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 22,
                                        vertical: 16,
                                      ),
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.black.withValues(alpha: 0.55),
                                          Colors.black.withValues(alpha: 0.35),
                                        ],
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          const Icon(
                                            Icons.swipe_rounded,
                                            color: Colors.white,
                                            size: 36,
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            strings.swipeToMove,
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 16,
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            strings.starsGoal(
                                              _targets[1],
                                              _targets[2],
                                            ),
                                            style: TextStyle(
                                              color: Colors.white.withValues(
                                                alpha: 0.75,
                                              ),
                                              fontSize: 12,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SnakePainter extends CustomPainter {
  final List<Point<int>> snake;
  final List<Point<int>> prev;
  final double t;
  final double cell;
  final Point<int> food;
  final Point<int>? golden;
  final Set<Point<int>> walls;
  final double clock;
  final int cols;
  final int rows;

  _SnakePainter({
    required this.snake,
    required this.prev,
    required this.t,
    required this.cell,
    required this.food,
    required this.golden,
    required this.walls,
    required this.clock,
    required this.cols,
    required this.rows,
  });

  Offset _center(Point<int> p) =>
      Offset((p.x + 0.5) * cell, (p.y + 0.5) * cell);

  @override
  void paint(Canvas canvas, Size size) {
    // Grid dots.
    final dot = Paint()..color = Colors.white.withValues(alpha: 0.06);
    for (var x = 0; x < cols; x++) {
      for (var y = 0; y < rows; y++) {
        canvas.drawCircle(_center(Point(x, y)), 1.2, dot);
      }
    }

    // Walls.
    for (final w in walls) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(w.x * cell + 1, w.y * cell + 1, cell - 2, cell - 2),
        Radius.circular(cell * 0.2),
      );
      canvas.drawRRect(r, Paint()..color = const Color(0xFF263238));
      canvas.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0xFFFF5252).withValues(alpha: 0.6),
      );
    }

    // Food with pulse + glow.
    final pulse = 0.85 + sin(clock * 6) * 0.12;
    void orb(Point<int> p, Color c, double scale) {
      final center = _center(p);
      canvas.drawCircle(
        center,
        cell * 0.6 * scale,
        Paint()
          ..color = c.withValues(alpha: 0.45)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawCircle(
        center,
        cell * 0.38 * scale,
        Paint()
          ..shader = RadialGradient(colors: [Colors.white, c]).createShader(
            Rect.fromCircle(center: center, radius: cell * 0.38 * scale),
          ),
      );
    }

    orb(food, const Color(0xFFFF4081), pulse);
    if (golden != null) orb(golden!, const Color(0xFFFFD54F), pulse * 1.15);

    // Snake, interpolated between the previous and current step.
    final n = snake.length;
    final points = <Offset>[];
    for (var i = 0; i < n; i++) {
      final cur = _center(snake[i]);
      final from = i < prev.length ? _center(prev[i]) : cur;
      final jump = (cur - from).distance > cell * 1.5; // wrap-around
      points.add(jump ? cur : Offset.lerp(from, cur, t)!);
    }

    for (var i = n - 1; i >= 0; i--) {
      final f = i / max(1, n - 1);
      final color = Color.lerp(
        const Color(0xFF00E676),
        const Color(0xFF00B8D4),
        f,
      )!;
      final radius = cell * (0.46 - f * 0.12);
      canvas.drawCircle(
        points[i],
        radius + 3,
        Paint()
          ..color = color.withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      canvas.drawCircle(points[i], radius, Paint()..color = color);
      canvas.drawCircle(
        points[i] - Offset(radius * 0.3, radius * 0.3),
        radius * 0.35,
        Paint()..color = Colors.white.withValues(alpha: 0.3),
      );
    }

    // Eyes.
    if (n > 1) {
      final head = points.first;
      final dir = (points.first - points[1]);
      final d = dir.distance == 0 ? const Offset(1, 0) : dir / dir.distance;
      final side = Offset(-d.dy, d.dx);
      for (final s in [-1.0, 1.0]) {
        final eye = head + d * cell * 0.15 + side * s * cell * 0.2;
        canvas.drawCircle(eye, cell * 0.12, Paint()..color = Colors.white);
        canvas.drawCircle(
          eye + d * cell * 0.04,
          cell * 0.06,
          Paint()..color = Colors.black,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SnakePainter old) => true;
}
