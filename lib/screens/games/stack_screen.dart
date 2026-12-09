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

/// Timing arcade: a block slides back and forth, tap to drop it on the
/// tower. Whatever overhangs is sliced off; perfect drops build combos.
class StackScreen extends StatefulWidget {
  const StackScreen({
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
  State<StackScreen> createState() => _StackScreenState();
}

class _Block {
  double x;
  double w;
  final int index;
  _Block(this.x, this.w, this.index);
}

class _Debris {
  Offset pos;
  double w;
  double vy = 0;
  double rot = 0;
  final double spin;
  final int index;
  _Debris(this.pos, this.w, this.index, this.spin);
}

class _StackScreenState extends State<StackScreen>
    with SingleTickerProviderStateMixin {
  static const double _blockH = 28;
  static const double _perfectTolerance = 6;

  late final Ticker _ticker;
  Duration? _last;
  Size _world = Size.zero;

  late int _level;
  late List<int> _targets;
  late double _speed;
  late double _baseWidth;

  final List<_Block> _tower = [];
  final List<_Debris> _debris = [];
  _Block? _moving;
  double _dir = 1;
  double _camera = 0;
  double _time = 0;
  int _score = 0;
  int _combo = 0;
  bool _running = false;
  bool _over = false;
  double _perfectFlash = 0;
  bool _boostersUsed = false;
  int _autoPerfect = 0;

  @override
  void initState() {
    super.initState();
    _level =
        widget.levelNumber ??
        GameLevels.freePlayLevel(widget.initialDifficulty ?? 'Fácil');
    _targets = GameLevels.nativeTargets('stack', _level);
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _reset() {
    _targets = GameLevels.nativeTargets('stack', _level);
    _speed = min(560, 170 + _level * 3.6);
    _baseWidth = _world.width * (_level > 60 ? 0.5 : 0.6);
    _autoPerfect = 0;
    if (!_boostersUsed) {
      _boostersUsed = true;
      if (widget.boosters.contains('stack_wide')) {
        _baseWidth = min(_world.width * 0.85, _baseWidth * 1.3);
      }
      if (widget.boosters.contains('stack_auto')) _autoPerfect = 3;
    }
    _tower
      ..clear()
      ..add(_Block((_world.width - _baseWidth) / 2, _baseWidth, 0));
    _debris.clear();
    _score = 0;
    _combo = 0;
    _camera = 0;
    _over = false;
    _running = false;
    _spawnMoving();
  }

  void _spawnMoving() {
    final top = _tower.last;
    final fromLeft = _tower.length.isOdd;
    _dir = fromLeft ? 1 : -1;
    _moving = _Block(fromLeft ? -top.w : _world.width, top.w, _tower.length);
  }

  void _tick(Duration now) {
    final dt = _last == null
        ? 0.0
        : min(0.033, (now - _last!).inMicroseconds / 1e6);
    _last = now;
    if (_world == Size.zero) return;
    _time += dt;

    final m = _moving;
    if (m != null && _running && !_over) {
      m.x += _dir * _speed * dt;
      final maxX = _world.width - m.w * 0.15;
      final minX = -m.w * 0.85;
      if (m.x > maxX) {
        m.x = maxX;
        _dir = -1;
      } else if (m.x < minX) {
        m.x = minX;
        _dir = 1;
      }
    }

    for (final d in _debris) {
      d.vy += 1400 * dt;
      d.pos += Offset(0, d.vy * dt);
      d.rot += d.spin * dt;
    }
    _debris.removeWhere((d) => d.pos.dy > _world.height + _camera + 400);

    // Keep the top of the tower around the middle of the screen.
    final targetCam = max(0.0, (_tower.length - 6) * _blockH);
    _camera += (targetCam - _camera) * min(1, dt * 6);
    _perfectFlash = max(0, _perfectFlash - dt * 1.8);
    setState(() {});
  }

  void _drop() {
    if (_over) return;
    if (!_running) {
      _running = true;
      return;
    }
    final m = _moving;
    if (m == null) return;
    final top = _tower.last;
    final sound = context.read<AppProvider>().sound;

    if (_autoPerfect > 0) {
      _autoPerfect--;
      m.x = top.x;
    }
    final diff = m.x - top.x;
    if (diff.abs() <= _perfectTolerance) {
      // Perfect: snap and maybe grow back a little.
      _combo++;
      var w = top.w;
      if (_combo >= 3) w = min(_baseWidth, w + 10);
      final x = top.x - (w - top.w) / 2;
      _tower.add(_Block(x, w, m.index));
      _score += 10 + min(_combo, 5) * 5;
      _perfectFlash = 1;
      sound.play(Sfx.place);
      sound.playCombo(_combo);
    } else {
      _combo = 0;
      final left = max(m.x, top.x);
      final right = min(m.x + m.w, top.x + top.w);
      final overlap = right - left;
      if (overlap <= 0) {
        _debris.add(
          _Debris(Offset(m.x, _yFor(m.index)), m.w, m.index, diff.sign * 2),
        );
        _moving = null;
        sound.play(Sfx.crash);
        _finish(_score >= _targets[0]);
        return;
      }
      _tower.add(_Block(left, overlap, m.index));
      final cutX = diff > 0 ? right : m.x;
      _debris.add(
        _Debris(
          Offset(cutX, _yFor(m.index)),
          m.w - overlap,
          m.index,
          diff.sign * 3,
        ),
      );
      _score += 10;
      sound.play(Sfx.place);
      sound.play(Sfx.slice);
    }
    if (_score >= _targets[2]) {
      _moving = null;
      _finish(true);
      return;
    }
    _spawnMoving();
  }

  /// World y (from top of the canvas, before camera) of block [index].
  double _yFor(int index) => _world.height - 120 - index * _blockH;

  void _finish(bool won) {
    if (_over) return;
    _over = true;
    final provider = context.read<AppProvider>();
    if (won) provider.sound.playWin();
    provider.recordGame(
      gameType: 'stack',
      difficulty: widget.initialDifficulty ?? GameLevels.difficultyFor(_level),
      score: _score,
      won: won,
    );
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => GameResultDialog(
          won: won,
          score: _score,
          gameTitle: AppStrings.of(context).gameName('stack'),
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
    const accent = Color(0xFFFF9100);
    final height = _tower.isEmpty ? 0 : _tower.length - 1;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, outer) {
          // Sky darkens as the tower climbs.
          final t = (height / 60).clamp(0.0, 1.0);
          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.lerp(
                    const Color(0xFFFF8A65),
                    const Color(0xFF1A237E),
                    t,
                  )!,
                  Color.lerp(
                    const Color(0xFFFFCC80),
                    const Color(0xFF4A148C),
                    t,
                  )!,
                ],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  ArcadeHud(
                    title: strings.gameName('stack'),
                    level: widget.levelNumber,
                    color: accent,
                    stats: [
                      HudStat(
                        icon: Icons.star_rounded,
                        value: '$_score',
                        color: const Color(0xFFFFD54F),
                      ),
                      HudStat(
                        icon: Icons.layers_rounded,
                        value: '$height',
                        color: Colors.white,
                      ),
                      if (_autoPerfect > 0)
                        HudStat(
                          icon: Icons.auto_fix_high_rounded,
                          value: '$_autoPerfect',
                          color: const Color(0xFF69F0AE),
                        ),
                      HudStat(
                        icon: Icons.flag_rounded,
                        value: '${_targets[0]}',
                        color: const Color(0xFF69F0AE),
                      ),
                    ],
                  ),
                  Expanded(
                    child: LayoutBuilder(
                      builder: (context, box) {
                        final size = Size(box.maxWidth, box.maxHeight);
                        if (_world != size) {
                          final first = _world == Size.zero;
                          _world = size;
                          if (first) _reset();
                        }
                        return GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTapDown: (_) => _drop(),
                          child: Stack(
                            children: [
                              CustomPaint(
                                size: size,
                                painter: _StackPainter(this),
                              ),
                              // Score in the sky.
                              Positioned(
                                top: 30,
                                left: 0,
                                right: 0,
                                child: Center(
                                  child: Text(
                                    '$height',
                                    style: TextStyle(
                                      fontSize: 72,
                                      fontWeight: FontWeight.w900,
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                      shadows: const [
                                        Shadow(
                                          color: Colors.black26,
                                          blurRadius: 12,
                                          offset: Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              if (_perfectFlash > 0)
                                Positioned(
                                  top: 120,
                                  left: 0,
                                  right: 0,
                                  child: Opacity(
                                    opacity: _perfectFlash.clamp(0.0, 1.0),
                                    child: Transform.scale(
                                      scale: 1 + (1 - _perfectFlash) * 0.4,
                                      child: Text(
                                        _combo > 1
                                            ? '${strings.perfect}  x$_combo'
                                            : strings.perfect,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 28,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 2,
                                          shadows: [
                                            Shadow(
                                              color: Color(0xFFFFD54F),
                                              blurRadius: 20,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              if (!_running && !_over && _world != Size.zero)
                                Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: 30,
                                  child: Center(
                                    child: GlassCard(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 22,
                                        vertical: 14,
                                      ),
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.black.withValues(alpha: 0.45),
                                          Colors.black.withValues(alpha: 0.25),
                                        ],
                                      ),
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            strings.tapToDrop,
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
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _StackPainter extends CustomPainter {
  final _StackScreenState s;

  _StackPainter(this.s);

  static const double depth = 14;

  Color _colorFor(int index) =>
      HSVColor.fromAHSV(1, (20 + index * 7.0) % 360, 0.65, 0.95).toColor();

  void _drawBlock(
    Canvas canvas,
    double x,
    double y,
    double w,
    int index, {
    double alpha = 1,
  }) {
    final h = _StackScreenState._blockH;
    final base = _colorFor(index);
    final top = Color.lerp(base, Colors.white, 0.35)!.withValues(alpha: alpha);
    final front = base.withValues(alpha: alpha);
    final side = Color.lerp(base, Colors.black, 0.3)!.withValues(alpha: alpha);

    // Front face.
    canvas.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = front);
    // Top face (parallelogram going "into" the screen).
    canvas.drawPath(
      Path()
        ..moveTo(x, y)
        ..lineTo(x + depth, y - depth)
        ..lineTo(x + w + depth, y - depth)
        ..lineTo(x + w, y)
        ..close(),
      Paint()..color = top,
    );
    // Right side.
    canvas.drawPath(
      Path()
        ..moveTo(x + w, y)
        ..lineTo(x + w + depth, y - depth)
        ..lineTo(x + w + depth, y + h - depth)
        ..lineTo(x + w, y + h)
        ..close(),
      Paint()..color = side,
    );
    // Gloss line.
    canvas.drawRect(
      Rect.fromLTWH(x, y, w, 3),
      Paint()..color = Colors.white.withValues(alpha: 0.25 * alpha),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Clouds drifting by.
    final cloud = Paint()
      ..color = Colors.white.withValues(alpha: 0.18)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18);
    for (var i = 0; i < 5; i++) {
      final x =
          ((i * 137.0 + s._time * (10 + i * 4)) % (size.width + 200)) - 100;
      final y = ((i * 211.0 + s._camera * 0.4) % (size.height + 100)) - 50;
      canvas.drawOval(
        Rect.fromCenter(center: Offset(x, y), width: 160, height: 46),
        cloud,
      );
    }

    canvas.save();
    canvas.translate(-depth / 2, s._camera);

    // Ground pillar under the base block.
    if (s._tower.isNotEmpty) {
      final b = s._tower.first;
      final y = s._yFor(0) + _StackScreenState._blockH;
      canvas.drawRect(
        Rect.fromLTWH(b.x, y, b.w, 400),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.25),
              Colors.black.withValues(alpha: 0.05),
            ],
          ).createShader(Rect.fromLTWH(b.x, y, b.w, 400)),
      );
    }

    for (final b in s._tower) {
      final y = s._yFor(b.index);
      if (y + s._camera > size.height + 40) continue;
      _drawBlock(canvas, b.x, y, b.w, b.index);
    }

    final m = s._moving;
    if (m != null && !s._over) {
      _drawBlock(canvas, m.x, s._yFor(m.index), m.w, m.index);
    }

    for (final d in s._debris) {
      canvas.save();
      canvas.translate(
        d.pos.dx + d.w / 2,
        d.pos.dy + _StackScreenState._blockH / 2,
      );
      canvas.rotate(d.rot);
      _drawBlock(
        canvas,
        -d.w / 2,
        -_StackScreenState._blockH / 2,
        d.w,
        d.index,
        alpha: 0.9,
      );
      canvas.restore();
    }

    // Perfect glow outline on the top block.
    if (s._perfectFlash > 0 && s._tower.isNotEmpty) {
      final t = s._tower.last;
      canvas.drawRect(
        Rect.fromLTWH(
          t.x - 4,
          s._yFor(t.index) - 4,
          t.w + 8,
          _StackScreenState._blockH + 8,
        ),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Colors.white.withValues(alpha: s._perfectFlash),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StackPainter old) => true;
}
