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

/// Lane-crossing hopper: guide Pip across roads, rivers and rail lines to the
/// finish line. Each level is a fixed course generated from its number, so a
/// level always plays the same; traffic, rivers and trains ramp up with it.
class HopScreen extends StatefulWidget {
  const HopScreen({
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
  State<HopScreen> createState() => _HopScreenState();
}

enum _LaneType { grass, road, river, rail, finish }

enum _Death { none, car, water, train }

class _Mover {
  double x; // left edge, in cells
  final double len;
  final int style;
  _Mover(this.x, this.len, this.style);
}

class _Lane {
  final _LaneType type;
  final double speed; // cells per second, signed
  final List<_Mover> movers;
  final Set<int> trees;
  final Set<int> rocks;
  final Set<int> coins;
  // Rail state.
  double trainTimer;
  double? trainX;

  _Lane(
    this.type, {
    this.speed = 0,
    List<_Mover>? movers,
    Set<int>? trees,
    Set<int>? rocks,
    Set<int>? coins,
    this.trainTimer = 0,
  }) : movers = movers ?? [],
       trees = trees ?? {},
       rocks = rocks ?? {},
       coins = coins ?? {};

  bool get warning =>
      type == _LaneType.rail && trainX == null && trainTimer < 1.3;
}

class _Particle {
  Offset pos; // in (cells, rows)
  Offset vel;
  double life;
  final double maxLife;
  final Color color;
  _Particle(this.pos, this.vel, this.life, this.color) : maxLife = life;
}

class _HopScreenState extends State<HopScreen>
    with SingleTickerProviderStateMixin {
  static const int cols = 9;
  static const double _margin = 5; // off-screen loop margin, in cells
  static const double _trainLen = 12;
  static const double _hopTime = 0.13;

  final Random _rnd = Random();
  late final Ticker _ticker;
  Duration? _last;

  late int _level;
  late int _courseLen;
  late double _parTime;
  late List<int> _targets;
  List<_Lane> _lanes = [];

  // Player.
  double _px = 4;
  int _row = 0;
  int _maxRow = 0;
  bool _hopping = false;
  double _hopT = 0;
  double _fromX = 4, _toX = 4;
  int _fromRow = 0, _toRow = 0;
  Point<int>? _queued;
  Point<int> _facing = const Point(0, 1);
  double _bump = 0;

  double _cam = 0;
  double _time = 0;
  double _clock = 0;
  int _coins = 0;
  bool _running = false;
  bool _over = false;
  _Death _death = _Death.none;
  final List<_Particle> _particles = [];

  bool _boostersUsed = false;
  int _shield = 0;
  double _invuln = 0;
  double _slow = 1;

  Offset? _panStart;
  bool _panConsumed = false;

  @override
  void initState() {
    super.initState();
    _level =
        widget.levelNumber ??
        GameLevels.freePlayLevel(widget.initialDifficulty ?? 'Fácil');
    _ticker = createTicker(_tick)..start();
    _reset();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  double get _d => (_level - 1) / 99; // difficulty 0..1

  void _reset() {
    _courseLen = 25 + (_level * 0.75).round();
    _parTime = _courseLen * 0.62;
    _targets = GameLevels.nativeTargets('hop', _level);
    _lanes = _buildCourse();
    _px = 4;
    _row = 0;
    _maxRow = 0;
    _hopping = false;
    _queued = null;
    _facing = const Point(0, 1);
    _cam = 0;
    _time = 0;
    _coins = 0;
    _running = false;
    _over = false;
    _death = _Death.none;
    _particles.clear();
    _invuln = 0;
    _shield = 0;
    _slow = 1;
    if (!_boostersUsed) {
      _boostersUsed = true;
      if (widget.boosters.contains('hop_shield')) _shield = 1;
      if (widget.boosters.contains('hop_slow')) _slow = 0.7;
    }
  }

  // ── Course generation ──

  List<_Lane> _buildCourse() {
    final rnd = Random(_level * 7919 + 17);
    final lanes = <_Lane>[];
    for (var i = 0; i < 3; i++) {
      lanes.add(_grass(rnd, start: true));
    }
    while (lanes.length < _courseLen) {
      final roll = rnd.nextDouble();
      _LaneType type;
      final riverChance = _level >= 4 ? 0.18 + _d * 0.12 : 0.0;
      final railChance = _level >= 12 ? 0.07 + _d * 0.08 : 0.0;
      if (roll < railChance) {
        type = _LaneType.rail;
      } else if (roll < railChance + riverChance) {
        type = _LaneType.river;
      } else if (roll < railChance + riverChance + 0.42 + _d * 0.1) {
        type = _LaneType.road;
      } else {
        type = _LaneType.grass;
      }
      // Bands of 1-4 lanes of the same kind; never two rails in a row.
      final band = type == _LaneType.rail
          ? 1
          : 1 + rnd.nextInt(type == _LaneType.grass ? 2 : 4);
      for (var k = 0; k < band && lanes.length < _courseLen; k++) {
        lanes.add(_make(type, rnd));
      }
      // A breather after dangerous bands.
      if (type != _LaneType.grass &&
          lanes.length < _courseLen &&
          rnd.nextDouble() < 0.6) {
        lanes.add(_grass(rnd));
      }
    }
    lanes.add(_Lane(_LaneType.finish));
    for (var i = 0; i < 12; i++) {
      lanes.add(_grass(rnd, start: true));
    }
    return lanes;
  }

  _Lane _grass(Random rnd, {bool start = false}) {
    final trees = <int>{};
    final rocks = <int>{};
    final coins = <int>{};
    if (!start) {
      final count = rnd.nextInt(3);
      for (var i = 0; i < count; i++) {
        final c = rnd.nextInt(cols);
        rnd.nextBool() ? trees.add(c) : rocks.add(c);
      }
      if (rnd.nextDouble() < 0.3) {
        final c = rnd.nextInt(cols);
        if (!trees.contains(c) && !rocks.contains(c)) coins.add(c);
      }
    } else {
      // Decorative edges only.
      if (rnd.nextBool()) trees.add(0);
      if (rnd.nextBool()) trees.add(cols - 1);
    }
    return _Lane(_LaneType.grass, trees: trees, rocks: rocks, coins: coins);
  }

  _Lane _make(_LaneType type, Random rnd) {
    final dir = rnd.nextBool() ? 1.0 : -1.0;
    final loop = cols + _margin * 2;
    switch (type) {
      case _LaneType.road:
        final speed = dir * (1.3 + _d * 2.6) * (0.75 + rnd.nextDouble() * 0.5);
        final movers = <_Mover>[];
        var x = -_margin + rnd.nextDouble() * 3;
        final minGap = 3.4 - _d * 1.4;
        while (x < loop - _margin - 2) {
          final truck = rnd.nextDouble() < 0.25;
          final len = truck ? 2.4 : 1.25;
          movers.add(_Mover(x, len, truck ? 99 : rnd.nextInt(5)));
          x += len + minGap + rnd.nextDouble() * 3.5;
        }
        final coins = <int>{};
        if (rnd.nextDouble() < 0.18) coins.add(rnd.nextInt(cols));
        return _Lane(
          _LaneType.road,
          speed: speed,
          movers: movers,
          coins: coins,
        );
      case _LaneType.river:
        final speed = dir * (0.8 + _d * 1.4) * (0.8 + rnd.nextDouble() * 0.4);
        final movers = <_Mover>[];
        var x = -_margin + rnd.nextDouble() * 2;
        while (x < loop - _margin - 1) {
          final len = (_d < 0.4 ? 3.0 : 2.0) + rnd.nextInt(2);
          movers.add(_Mover(x, len.toDouble(), 0));
          x += len + 1.0 + rnd.nextDouble() * (1.2 + _d);
        }
        return _Lane(_LaneType.river, speed: speed, movers: movers);
      case _LaneType.rail:
        return _Lane(
          _LaneType.rail,
          speed: dir * 22,
          trainTimer: 2 + rnd.nextDouble() * 4,
        );
      case _LaneType.grass:
      case _LaneType.finish:
        return _grass(rnd);
    }
  }

  _Lane _lane(int row) => _lanes[row.clamp(0, _lanes.length - 1)];

  bool _blocked(int row, int col) {
    final l = _lane(row);
    return l.trees.contains(col) || l.rocks.contains(col);
  }

  // ── Loop ──

  void _tick(Duration now) {
    final dt = _last == null
        ? 0.0
        : min(0.033, (now - _last!).inMicroseconds / 1e6);
    _last = now;
    _clock += dt;

    if (_running && !_over) _time += dt;
    final active = _running && _death == _Death.none;

    // World motion (keeps running on the start screen for ambience).
    final top = min(_lanes.length - 1, (_cam + 16).ceil());
    final bottom = max(0, _cam.floor() - 2);
    final loop = cols + _margin * 2;
    for (var r = bottom; r <= top; r++) {
      final l = _lanes[r];
      if (l.type == _LaneType.road || l.type == _LaneType.river) {
        for (final m in l.movers) {
          m.x =
              ((m.x + _margin + l.speed * _slow * dt) % loop + loop) % loop -
              _margin;
        }
      } else if (l.type == _LaneType.rail) {
        if (l.trainX == null) {
          l.trainTimer -= dt;
          if (l.trainTimer <= 0) {
            l.trainX = l.speed > 0 ? -_trainLen - 2 : cols + 2.0;
            if (active && (r - _row).abs() <= 6) {
              context.read<AppProvider>().sound.play(Sfx.train);
            }
          }
        } else {
          l.trainX = l.trainX! + l.speed * _slow * dt;
          if (l.trainX! > cols + 3 || l.trainX! < -_trainLen - 3) {
            l.trainX = null;
            l.trainTimer = 3 + _rnd.nextDouble() * (5 - _d * 2);
          }
        }
      }
    }

    if (active) _updatePlayer(dt);

    for (final p in _particles) {
      p.pos += p.vel * dt;
      p.vel = Offset(p.vel.dx * 0.95, p.vel.dy - 9 * dt);
      p.life -= dt;
    }
    _particles.removeWhere((p) => p.life <= 0);
    _bump = max(0, _bump - dt * 6);
    _invuln = max(0, _invuln - dt);

    final visualRow = _hopping
        ? _fromRow + (_toRow - _fromRow) * _hopT
        : _row.toDouble();
    final target = max(0.0, visualRow - 2.6);
    _cam += (target - _cam) * min(1, dt * 5);
    setState(() {});
  }

  void _updatePlayer(double dt) {
    if (_hopping) {
      _hopT += dt / _hopTime;
      if (_hopT >= 1) {
        _hopping = false;
        _hopT = 1;
        _land();
        if (_death != _Death.none || _over) return;
        final q = _queued;
        _queued = null;
        if (q != null) _move(q.x, q.y);
      }
    } else {
      final lane = _lane(_row);
      if (lane.type == _LaneType.river) {
        _px += lane.speed * _slow * dt;
        if (_px < -0.45 || _px > cols - 0.55) _die(_Death.water);
      }
    }
    _checkHazards();
  }

  double get _visualX => _hopping ? _fromX + (_toX - _fromX) * _hopT : _px;

  int get _hazardRow => _hopping ? (_hopT > 0.5 ? _toRow : _fromRow) : _row;

  void _checkHazards() {
    if (_death != _Death.none || _invuln > 0) return;
    final lane = _lane(_hazardRow);
    final x = _visualX;
    final left = x + 0.18, right = x + 0.82;
    if (lane.type == _LaneType.road) {
      for (final m in lane.movers) {
        if (right > m.x + 0.05 && left < m.x + m.len - 0.05) {
          _die(_Death.car);
          return;
        }
      }
    } else if (lane.type == _LaneType.rail && lane.trainX != null) {
      final t = lane.trainX!;
      if (right > t && left < t + _trainLen) _die(_Death.train);
    }
  }

  // ── Input ──

  void _move(int dx, int dy) {
    if (_over || _death != _Death.none) return;
    if (!_running) _running = true;
    if (_hopping) {
      _queued = Point(dx, dy);
      return;
    }
    final targetRow = _row + dy;
    _facing = Point(dx, dy);
    if (targetRow < 0) {
      _bump = 1;
      return;
    }
    final fromLane = _lane(_row);
    final toLane = _lane(targetRow);
    var tx = fromLane.type == _LaneType.river
        ? _px + dx
        : (_px.round() + dx).toDouble();
    if (toLane.type != _LaneType.river) tx = tx.roundToDouble();
    if (tx < -0.3 || tx > cols - 0.7) {
      _bump = 1;
      return;
    }
    if (toLane.type != _LaneType.river && _blocked(targetRow, tx.round())) {
      _bump = 1;
      return;
    }
    _fromX = _px;
    _toX = tx.clamp(0.0, cols - 1.0);
    _fromRow = _row;
    _toRow = targetRow;
    _hopT = 0;
    _hopping = true;
    context.read<AppProvider>().sound.play(Sfx.hop);
  }

  void _land() {
    _row = _toRow;
    _px = _toX;
    final lane = _lane(_row);
    final sound = context.read<AppProvider>().sound;

    if (_row > _maxRow) _maxRow = _row;

    final col = _px.round();
    if (lane.coins.remove(col) && (_px - col).abs() < 0.4) {
      _coins++;
      sound.play(Sfx.eat);
      _burst(Offset(col + 0.5, _row + 0.5), const Color(0xFFFFD54F), 10);
    }

    if (lane.type == _LaneType.river) {
      final onLog = lane.movers.any(
        (m) => _px + 0.5 > m.x && _px + 0.5 < m.x + m.len,
      );
      if (!onLog) {
        _die(_Death.water);
        return;
      }
    }
    if (lane.type == _LaneType.finish) _finish(true);
  }

  void _die(_Death kind) {
    if (_death != _Death.none || _over) return;
    final sound = context.read<AppProvider>().sound;
    if (_shield > 0) {
      // The shield pops instead of the player.
      _shield--;
      _invuln = 1.6;
      sound.play(Sfx.shield);
      _burst(
        Offset(_visualX + 0.5, _hazardRow + 0.5),
        const Color(0xFF69F0AE),
        20,
      );
      if (kind == _Death.water) _rescue();
      return;
    }
    _death = kind;
    _hopping = false;
    switch (kind) {
      case _Death.car:
        sound.play(Sfx.crash);
        _burst(Offset(_visualX + 0.5, _hazardRow + 0.5), Colors.white, 18);
      case _Death.water:
        sound.play(Sfx.splash);
        _burst(
          Offset(_visualX + 0.5, _hazardRow + 0.5),
          const Color(0xFFB3E5FC),
          24,
        );
      case _Death.train:
        sound.play(Sfx.bigExplosion);
        _burst(
          Offset(_visualX + 0.5, _hazardRow + 0.5),
          const Color(0xFFFFAB40),
          30,
        );
      case _Death.none:
        break;
    }
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) _finish(false);
    });
  }

  /// After a shielded fall into water, put Pip back on the last safe lane.
  void _rescue() {
    var r = _hazardRow;
    while (r > 0 && _lane(r).type == _LaneType.river) {
      r--;
    }
    _hopping = false;
    _row = r;
    var c = _visualX.round().clamp(0, cols - 1);
    if (_blocked(r, c)) {
      c = List.generate(
        cols,
        (i) => i,
      ).firstWhere((i) => !_blocked(r, i), orElse: () => c);
    }
    _px = c.toDouble();
  }

  void _burst(Offset at, Color color, int count) {
    for (var i = 0; i < count; i++) {
      final a = _rnd.nextDouble() * pi * 2;
      final v = 1.5 + _rnd.nextDouble() * 3;
      _particles.add(
        _Particle(
          at,
          Offset(cos(a) * v, sin(a).abs() * v + 1),
          0.5 + _rnd.nextDouble() * 0.4,
          color,
        ),
      );
    }
  }

  int get _score {
    var s = _maxRow * 10 + _coins * 30;
    if (_over && _death == _Death.none) {
      s += (max(0.0, _parTime - _time) * 15).round();
    }
    return s;
  }

  void _finish(bool won) {
    if (_over) return;
    _over = true;
    final score = _score;
    final provider = context.read<AppProvider>();
    if (won) provider.sound.play(Sfx.unlock);
    provider.recordGame(
      gameType: 'hop',
      difficulty: widget.initialDifficulty ?? GameLevels.difficultyFor(_level),
      score: score,
      won: won,
    );
    Future.delayed(Duration(milliseconds: won ? 700 : 200), () {
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => GameResultDialog(
          won: won,
          score: score,
          timeText: '${_time.toStringAsFixed(1)}s',
          gameTitle: AppStrings.of(context).gameName('hop'),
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
    const accent = Color(0xFF26C6DA);
    final progress = (_maxRow / _courseLen).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: const Color(0xFF1E2A3A),
      body: Stack(
        children: [
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) {
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (_) => _move(0, 1),
                  onPanStart: (d) {
                    _panStart = d.localPosition;
                    _panConsumed = false;
                  },
                  onPanUpdate: (d) {
                    final s = _panStart;
                    if (s == null || _panConsumed) return;
                    final delta = d.localPosition - s;
                    if (delta.distance < 22) return;
                    _panConsumed = true;
                    if (delta.dx.abs() > delta.dy.abs()) {
                      _move(delta.dx > 0 ? 1 : -1, 0);
                    } else {
                      _move(0, delta.dy < 0 ? 1 : -1);
                    }
                  },
                  child: CustomPaint(
                    size: Size(box.maxWidth, box.maxHeight),
                    painter: _HopPainter(this),
                  ),
                );
              },
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                ArcadeHud(
                  title: strings.gameName('hop'),
                  level: widget.levelNumber,
                  color: accent,
                  stats: [
                    HudStat(
                      icon: Icons.flag_rounded,
                      value: '$_maxRow/$_courseLen',
                      color: accent,
                    ),
                    HudStat(
                      icon: Icons.monetization_on_rounded,
                      value: '$_coins',
                      color: const Color(0xFFFFD54F),
                    ),
                    HudStat(
                      icon: Icons.timer_rounded,
                      value: _time.toStringAsFixed(1),
                      color: Colors.white,
                    ),
                    if (_shield > 0)
                      const HudStat(
                        icon: Icons.shield_rounded,
                        value: '1',
                        color: Color(0xFF69F0AE),
                      ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: Colors.black.withValues(alpha: 0.3),
                      valueColor: const AlwaysStoppedAnimation(
                        Color(0xFFFFD54F),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!_running && !_over)
            Positioned(
              left: 0,
              right: 0,
              bottom: 60,
              child: IgnorePointer(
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
                          Icons.touch_app_rounded,
                          color: Colors.white,
                          size: 34,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          strings.hopHint,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          strings.starsGoal(_targets[1], _targets[2]),
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.75),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HopPainter extends CustomPainter {
  final _HopScreenState s;

  _HopPainter(this.s);

  late double cw; // cell width
  late double rh; // row height
  late double oh; // object height (front face)
  late Size size;

  double rowTop(double row) => size.height - (row - s._cam + 1.8) * rh;

  static const _carColors = [
    [Color(0xFFFF8A80), Color(0xFFE5534B)],
    [Color(0xFF80DEEA), Color(0xFF26A69A)],
    [Color(0xFFFFE082), Color(0xFFF4B400)],
    [Color(0xFFCE93D8), Color(0xFF8E5CC4)],
    [Color(0xFF90CAF9), Color(0xFF4A86D8)],
  ];

  /// A box sitting on the ground: lighter top face, darker front face.
  void block(
    Canvas canvas,
    double x,
    double w,
    double groundY,
    double h,
    Color top,
    Color front, {
    double depth = 0.55,
    double radius = 6,
  }) {
    final d = rh * depth;
    final frontRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, groundY - h, w, h),
      Radius.circular(radius),
    );
    final topRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(x, groundY - h - d, w, d + radius),
      Radius.circular(radius),
    );
    // Soft contact shadow.
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + 3, groundY - h * 0.2, w, h * 0.35 + 4),
        Radius.circular(radius),
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    canvas.drawRRect(frontRect, Paint()..color = front);
    canvas.drawRRect(topRect, Paint()..color = top);
  }

  @override
  void paint(Canvas canvas, Size sz) {
    size = sz;
    cw = sz.width / _HopScreenState.cols;
    rh = cw * 0.92;
    oh = cw * 0.42;

    final first = max(0, s._cam.floor() - 2);
    final last = min(s._lanes.length - 1, (s._cam + sz.height / rh + 1).ceil());

    // Meadow behind everything, so nothing dark shows past the course ends.
    canvas.drawRect(Offset.zero & sz, Paint()..color = const Color(0xFF9CCF94));

    // Ground strips, far rows first.
    for (var r = last; r >= first; r--) {
      _ground(canvas, r);
    }
    // Objects, far rows first so nearer ones overlap them.
    final playerRow = s._hopping
        ? (s._hopT > 0.5 ? s._toRow : s._fromRow)
        : s._row;
    for (var r = last; r >= first; r--) {
      _objects(canvas, r);
      if (r == playerRow) _player(canvas);
    }
    _particles(canvas);

    // Dusk vignette for depth.
    final rect = Offset.zero & sz;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF1A2340).withValues(alpha: 0.55),
            Colors.transparent,
            Colors.transparent,
            const Color(0xFF1A2340).withValues(alpha: 0.25),
          ],
          stops: const [0, 0.28, 0.8, 1],
        ).createShader(rect),
    );
  }

  void _ground(Canvas canvas, int r) {
    final lane = s._lanes[r];
    final y = rowTop(r.toDouble());
    final rect = Rect.fromLTWH(0, y, size.width, rh + 1);
    switch (lane.type) {
      case _LaneType.grass:
        canvas.drawRect(
          rect,
          Paint()
            ..color = r.isEven
                ? const Color(0xFFA8D8A0)
                : const Color(0xFF9CCF94),
        );
        // Terrace lip where grass meets a lower, different lane.
        if (r > 0 && s._lanes[r - 1].type != _LaneType.grass) {
          canvas.drawRect(
            Rect.fromLTWH(0, y + rh - 5, size.width, 5),
            Paint()..color = const Color(0xFF7FB176),
          );
        }
      case _LaneType.road:
        canvas.drawRect(rect, Paint()..color = const Color(0xFF4B5263));
        if (r + 1 < s._lanes.length && s._lanes[r + 1].type == _LaneType.road) {
          final dash = Paint()..color = Colors.white.withValues(alpha: 0.55);
          for (var x = 0.15; x < _HopScreenState.cols; x += 1) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(x * cw, y - 2, cw * 0.5, 4),
                const Radius.circular(2),
              ),
              dash,
            );
          }
        }
      case _LaneType.river:
        canvas.drawRect(
          rect,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF6FD3EE), Color(0xFF3FB4DA)],
            ).createShader(rect),
        );
        final shimmer = Paint()
          ..color = Colors.white.withValues(alpha: 0.35)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 4; i++) {
          final x =
              ((i * 2.7 + s._clock * lane.speed * 0.6) %
                      (_HopScreenState.cols + 2) -
                  1) *
              cw;
          final yy = y + rh * (0.3 + 0.15 * (i % 3));
          canvas.drawLine(Offset(x, yy), Offset(x + cw * 0.6, yy), shimmer);
        }
      case _LaneType.rail:
        canvas.drawRect(rect, Paint()..color = const Color(0xFF9A8F84));
        final sleeper = Paint()..color = const Color(0xFF6D5A4B);
        for (var x = 0.0; x < _HopScreenState.cols; x += 0.5) {
          canvas.drawRect(
            Rect.fromLTWH(x * cw + 2, y + rh * 0.18, cw * 0.18, rh * 0.64),
            sleeper,
          );
        }
        final steel = Paint()..color = const Color(0xFFCFD8DC);
        canvas.drawRect(Rect.fromLTWH(0, y + rh * 0.3, size.width, 3), steel);
        canvas.drawRect(Rect.fromLTWH(0, y + rh * 0.68, size.width, 3), steel);
      case _LaneType.finish:
        final sq = cw / 2;
        for (var i = 0; i < _HopScreenState.cols * 2; i++) {
          for (var j = 0; j < 2; j++) {
            canvas.drawRect(
              Rect.fromLTWH(i * sq, y + j * rh / 2, sq, rh / 2 + 1),
              Paint()
                ..color = (i + j).isEven
                    ? const Color(0xFFFFF8E1)
                    : const Color(0xFFFFC94D),
            );
          }
        }
    }
  }

  void _objects(Canvas canvas, int r) {
    final lane = s._lanes[r];
    final y = rowTop(r.toDouble());
    final ground = y + rh * 0.86;

    for (final c in lane.rocks) {
      block(
        canvas,
        c * cw + cw * 0.18,
        cw * 0.64,
        ground,
        oh * 0.55,
        const Color(0xFFCFD3DA),
        const Color(0xFF9AA0AB),
        depth: 0.45,
        radius: 8,
      );
    }
    for (final c in lane.trees) {
      final x = c * cw;
      block(
        canvas,
        x + cw * 0.4,
        cw * 0.2,
        ground,
        oh * 0.5,
        const Color(0xFF8D6E63),
        const Color(0xFF6D4C41),
        depth: 0.15,
        radius: 3,
      );
      block(
        canvas,
        x + cw * 0.12,
        cw * 0.76,
        ground - oh * 0.45,
        oh * 0.9,
        const Color(0xFF6BBF73),
        const Color(0xFF4E9A5A),
        depth: 0.5,
        radius: 10,
      );
      block(
        canvas,
        x + cw * 0.24,
        cw * 0.52,
        ground - oh * 1.3,
        oh * 0.6,
        const Color(0xFF8BD38F),
        const Color(0xFF64B46C),
        depth: 0.4,
        radius: 9,
      );
    }

    // Coins: spinning gold discs.
    for (final c in lane.coins) {
      final cx = (c + 0.5) * cw;
      final cy = ground - oh * 0.9 + sin(s._clock * 3 + c) * 3;
      final squash = cos(s._clock * 4 + c).abs() * 0.8 + 0.2;
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, ground - 2),
          width: cw * 0.35,
          height: 6,
        ),
        Paint()..color = Colors.black.withValues(alpha: 0.15),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: cw * 0.36 * squash,
          height: cw * 0.36,
        ),
        Paint()..color = const Color(0xFFFFC94D),
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(cx, cy),
          width: cw * 0.2 * squash,
          height: cw * 0.2,
        ),
        Paint()..color = const Color(0xFFFFE9A6),
      );
    }

    switch (lane.type) {
      case _LaneType.road:
        for (final m in lane.movers) {
          _car(canvas, m, lane.speed > 0, ground);
        }
      case _LaneType.river:
        for (final m in lane.movers) {
          final x = m.x * cw;
          final w = m.len * cw;
          block(
            canvas,
            x + 2,
            w - 4,
            y + rh * 0.8,
            oh * 0.3,
            const Color(0xFFB08968),
            const Color(0xFF7F5539),
            depth: 0.5,
            radius: 10,
          );
          final ring = Paint()
            ..color = const Color(0xFFDDB892)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5;
          canvas.drawCircle(
            Offset(x + cw * 0.3, y + rh * 0.52),
            cw * 0.08,
            ring,
          );
          canvas.drawCircle(
            Offset(x + w - cw * 0.3, y + rh * 0.52),
            cw * 0.08,
            ring,
          );
        }
      case _LaneType.rail:
        // Signal pole with a blinking light while a train approaches.
        final px = lane.speed > 0 ? cw * 0.15 : size.width - cw * 0.3;
        canvas.drawRect(
          Rect.fromLTWH(px + 4, y - oh * 0.6, 4, oh * 1.2),
          Paint()..color = const Color(0xFF455A64),
        );
        final on = lane.warning && (s._clock * 8).floor().isEven;
        canvas.drawCircle(
          Offset(px + 6, y - oh * 0.7),
          6,
          Paint()
            ..color = on ? const Color(0xFFFF1744) : const Color(0xFF5D4037),
        );
        if (on) {
          canvas.drawCircle(
            Offset(px + 6, y - oh * 0.7),
            16,
            Paint()
              ..color = const Color(0xFFFF1744).withValues(alpha: 0.35)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
          );
          canvas.drawRect(
            Rect.fromLTWH(0, y, size.width, rh),
            Paint()..color = const Color(0xFFFF1744).withValues(alpha: 0.08),
          );
        }
        final t = lane.trainX;
        if (t != null) {
          final x = t * cw;
          final w = _HopScreenState._trainLen * cw;
          block(
            canvas,
            x,
            w,
            ground,
            oh * 1.1,
            const Color(0xFF5C7CFA),
            const Color(0xFF3B5BDB),
            depth: 0.6,
            radius: 10,
          );
          final win = Paint()..color = const Color(0xFFE7F5FF);
          for (var i = 0.5; i < _HopScreenState._trainLen - 0.5; i += 1.2) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(
                  x + i * cw,
                  ground - oh * 0.85,
                  cw * 0.6,
                  oh * 0.4,
                ),
                const Radius.circular(3),
              ),
              win,
            );
          }
          canvas.drawRect(
            Rect.fromLTWH(x, ground - oh * 0.3, w, 4),
            Paint()..color = const Color(0xFFFFD43B),
          );
        }
      case _LaneType.finish:
        // Arch with a ribbon.
        final pole = Paint()..color = const Color(0xFFFFFFFF);
        canvas.drawRect(
          Rect.fromLTWH(cw * 0.2, y - oh * 2.2, 6, oh * 2.2 + rh * 0.8),
          pole,
        );
        canvas.drawRect(
          Rect.fromLTWH(
            size.width - cw * 0.2 - 6,
            y - oh * 2.2,
            6,
            oh * 2.2 + rh * 0.8,
          ),
          pole,
        );
        final ribbon = RRect.fromRectAndRadius(
          Rect.fromLTWH(
            cw * 0.2,
            y - oh * 2.4,
            size.width - cw * 0.4,
            oh * 0.8,
          ),
          const Radius.circular(8),
        );
        canvas.drawRRect(
          ribbon,
          Paint()
            ..shader = const LinearGradient(
              colors: [Color(0xFFFF6B9D), Color(0xFFFFC94D)],
            ).createShader(ribbon.outerRect),
        );
        final tp = TextPainter(
          text: const TextSpan(
            text: '★  ★  ★',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(
          canvas,
          Offset(
            size.width / 2 - tp.width / 2,
            y - oh * 2.4 + (oh * 0.8 - tp.height) / 2,
          ),
        );
      case _LaneType.grass:
        break;
    }
  }

  void _car(Canvas canvas, _Mover m, bool right, double ground) {
    final x = m.x * cw;
    final w = m.len * cw;
    if (m.style == 99) {
      // Truck: cab + cargo box.
      final cabW = cw * 0.7;
      final cabX = right ? x + w - cabW : x;
      final boxX = right ? x : x + cabW + 3;
      block(
        canvas,
        boxX,
        w - cabW - 3,
        ground,
        oh * 1.15,
        const Color(0xFFF1F3F5),
        const Color(0xFFCED4DA),
        radius: 6,
      );
      block(
        canvas,
        cabX,
        cabW,
        ground,
        oh * 0.85,
        const Color(0xFFFF922B),
        const Color(0xFFE8590C),
        radius: 8,
      );
      _lights(canvas, right ? x + w : x, ground - oh * 0.35, right);
      return;
    }
    final colors = _carColors[m.style % _carColors.length];
    block(
      canvas,
      x + 2,
      w - 4,
      ground,
      oh * 0.6,
      colors[0],
      colors[1],
      radius: 9,
    );
    // Cabin.
    block(
      canvas,
      x + w * 0.25,
      w * 0.5,
      ground - oh * 0.6,
      oh * 0.35,
      Color.lerp(colors[0], Colors.white, 0.4)!,
      const Color(0xFF37474F),
      depth: 0.35,
      radius: 7,
    );
    // Wheels.
    final wheel = Paint()..color = const Color(0xFF263238);
    canvas.drawCircle(Offset(x + w * 0.25, ground - 2), cw * 0.09, wheel);
    canvas.drawCircle(Offset(x + w * 0.75, ground - 2), cw * 0.09, wheel);
    _lights(canvas, right ? x + w - 2 : x + 2, ground - oh * 0.35, right);
  }

  void _lights(Canvas canvas, double x, double y, bool right) {
    canvas.drawCircle(
      Offset(x, y),
      7,
      Paint()
        ..color = const Color(0xFFFFF3BF).withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(
      Offset(x - (right ? 3 : -3), y),
      3,
      Paint()..color = const Color(0xFFFFF9DB),
    );
  }

  void _player(Canvas canvas) {
    if (s._death == _Death.water) return;
    final hopT = s._hopping ? s._hopT : 0.0;
    final row = s._hopping
        ? s._fromRow + (s._toRow - s._fromRow) * hopT
        : s._row.toDouble();
    final x = s._visualX;
    final ground = rowTop(row) + rh * 0.86;
    final lift = sin(pi * hopT) * rh * 0.45;
    final bump = sin(s._bump * pi * 3) * s._bump * 4;

    // Squash & stretch.
    var sx = 1.0, sy = 1.0;
    if (s._hopping) {
      final st = sin(pi * hopT);
      sx = 1 - st * 0.12;
      sy = 1 + st * 0.18;
    }
    final flat = s._death == _Death.car || s._death == _Death.train;
    if (flat) {
      sx = 1.35;
      sy = 0.22;
    }

    final bw = cw * 0.62 * sx;
    final bh = oh * 0.95 * sy;
    final cx = (x + 0.5) * cw + bump;
    final left = cx - bw / 2;
    final base = ground - lift;

    // Shadow shrinks with height.
    final shadowW = cw * 0.6 * (1 - hopT * 0.3 * sin(pi * hopT));
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx + 2, ground - 1),
        width: shadowW,
        height: 9,
      ),
      Paint()..color = Colors.black.withValues(alpha: 0.22),
    );

    // Shield bubble.
    if (s._shield > 0 || s._invuln > 0) {
      canvas.drawCircle(
        Offset(cx, base - bh * 0.8),
        cw * 0.55,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..color = const Color(
            0xFF69F0AE,
          ).withValues(alpha: s._shield > 0 ? 0.8 : 0.4),
      );
    }

    block(
      canvas,
      left,
      bw,
      base,
      bh,
      const Color(0xFFFFFFFF),
      const Color(0xFFE3E8F0),
      depth: 0.45,
      radius: 10,
    );
    if (flat) return;

    // Face on the front.
    final eyeY = base - bh * 0.55;
    final look = s._facing.x * bw * 0.1;
    final eye = Paint()..color = const Color(0xFF263238);
    canvas.drawCircle(Offset(cx - bw * 0.2 + look, eyeY), 3.2, eye);
    canvas.drawCircle(Offset(cx + bw * 0.2 + look, eyeY), 3.2, eye);
    final blush = Paint()
      ..color = const Color(0xFFFF8FAB).withValues(alpha: 0.7);
    canvas.drawCircle(Offset(cx - bw * 0.3 + look, eyeY + 6), 3, blush);
    canvas.drawCircle(Offset(cx + bw * 0.3 + look, eyeY + 6), 3, blush);

    // Antenna with a glowing tip.
    final topY = base - bh - rh * 0.45 * 0.6;
    final tip = Offset(cx + sin(s._clock * 5) * 2, topY - 10);
    canvas.drawLine(
      Offset(cx, topY + 2),
      tip,
      Paint()
        ..color = const Color(0xFF90A4AE)
        ..strokeWidth = 2,
    );
    canvas.drawCircle(
      tip,
      7,
      Paint()
        ..color = const Color(0xFFFFC94D).withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawCircle(tip, 3.5, Paint()..color = const Color(0xFFFFC94D));
  }

  void _particles(Canvas canvas) {
    for (final p in s._particles) {
      final a = (p.life / p.maxLife).clamp(0.0, 1.0);
      final pos = Offset(p.pos.dx * cw, rowTop(p.pos.dy) + rh * 0.5);
      canvas.drawCircle(
        pos,
        2 + 3 * a,
        Paint()..color = p.color.withValues(alpha: a),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HopPainter old) => true;
}
