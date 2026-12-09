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

/// Vertical shooter. Destroy the wave quota to clear the level; every 10th
/// level ends with a boss. Lives left at the end become bonus points.
class SpaceScreen extends StatefulWidget {
  const SpaceScreen({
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
  State<SpaceScreen> createState() => _SpaceScreenState();
}

enum _EnemyKind { drone, tank, gunner, boss }

class _Enemy {
  _EnemyKind kind;
  Offset pos;
  double hp;
  double maxHp;
  double phase;
  double fireCd;
  double flash = 0;
  _Enemy(this.kind, this.pos, this.hp, this.phase, this.fireCd) : maxHp = hp;

  double get radius => switch (kind) {
    _EnemyKind.drone => 16,
    _EnemyKind.tank => 22,
    _EnemyKind.gunner => 18,
    _EnemyKind.boss => 56,
  };
}

class _Shot {
  Offset pos;
  Offset vel;
  final bool enemy;
  _Shot(this.pos, this.vel, {this.enemy = false});
}

class _Particle {
  Offset pos;
  Offset vel;
  double life;
  final double maxLife;
  final Color color;
  final double size;
  _Particle(this.pos, this.vel, this.life, this.color, this.size)
    : maxLife = life;
}

class _PowerUp {
  Offset pos;
  _PowerUp(this.pos);
}

class _SpaceScreenState extends State<SpaceScreen>
    with SingleTickerProviderStateMixin {
  final Random _rnd = Random();
  late final Ticker _ticker;
  Duration? _last;
  Size _world = Size.zero;

  late int _level;
  late List<int> _targets;
  late int _quota;
  late bool _bossLevel;

  Offset _ship = Offset.zero;
  Offset? _shipTarget;
  int _lives = 3;
  int _power = 1;
  int _shield = 0;
  bool _boostersUsed = false;
  double _fireCd = 0;
  double _spawnCd = 1;
  double _invuln = 0;
  int _kills = 0;
  int _score = 0;
  bool _bossSpawned = false;
  bool _running = false;
  bool _over = false;
  double _time = 0;
  double _shake = 0;
  String? _banner;
  double _bannerTtl = 0;

  final List<_Enemy> _enemies = [];
  final List<_Shot> _shots = [];
  final List<_Particle> _particles = [];
  final List<_PowerUp> _powerUps = [];
  late List<Offset> _stars;

  @override
  void initState() {
    super.initState();
    _level =
        widget.levelNumber ??
        GameLevels.freePlayLevel(widget.initialDifficulty ?? 'Fácil');
    _stars = List.generate(
      70,
      (_) => Offset(_rnd.nextDouble(), _rnd.nextDouble()),
    );
    _ticker = createTicker(_tick)..start();
    _reset();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _reset() {
    _targets = GameLevels.nativeTargets('space', _level);
    _quota = 12 + _level ~/ 2;
    _bossLevel = _level % 10 == 0;
    _lives = 3;
    _power = 1;
    _shield = 0;
    if (!_boostersUsed) {
      _boostersUsed = true;
      if (widget.boosters.contains('space_power')) _power = 3;
      if (widget.boosters.contains('space_shield')) _shield = 2;
    }
    _kills = 0;
    _score = 0;
    _bossSpawned = false;
    _running = false;
    _over = false;
    _invuln = 0;
    _spawnCd = 1;
    _enemies.clear();
    _shots.clear();
    _particles.clear();
    _powerUps.clear();
    _banner = null;
    if (_world != Size.zero) {
      _ship = Offset(_world.width / 2, _world.height - 90);
    }
    _shipTarget = null;
  }

  double get _difficulty => (_level - 1) / 99; // 0..1

  void _tick(Duration now) {
    final dt = _last == null
        ? 0.0
        : min(0.033, (now - _last!).inMicroseconds / 1e6);
    _last = now;
    if (_world == Size.zero) return;
    _time += dt;
    if (_ship == Offset.zero) {
      _ship = Offset(_world.width / 2, _world.height - 90);
    }

    // Particles and the starfield always animate (also on the start screen).
    for (final p in _particles) {
      p.pos += p.vel * dt;
      p.vel *= 0.96;
      p.life -= dt;
    }
    _particles.removeWhere((p) => p.life <= 0);
    _shake = max(0, _shake - dt * 30);
    if (_bannerTtl > 0) {
      _bannerTtl -= dt;
      if (_bannerTtl <= 0) _banner = null;
    }

    if (_running && !_over) _update(dt);
    setState(() {});
  }

  void _update(double dt) {
    final w = _world.width, h = _world.height;

    // Ship eases toward the finger.
    final target = _shipTarget;
    if (target != null) {
      _ship = Offset.lerp(_ship, target, min(1, dt * 14))!;
    }
    _invuln = max(0, _invuln - dt);

    // Auto-fire.
    _fireCd -= dt;
    if (_fireCd <= 0) {
      _fireCd = 0.2;
      context.read<AppProvider>().sound.play(Sfx.laser);
      const speed = -720.0;
      final origin = _ship + const Offset(0, -26);
      _shots.add(_Shot(origin, const Offset(0, speed)));
      if (_power >= 2) {
        _shots.add(
          _Shot(origin + const Offset(-14, 8), const Offset(-60, speed)),
        );
        _shots.add(
          _Shot(origin + const Offset(14, 8), const Offset(60, speed)),
        );
      }
      if (_power >= 3) {
        _shots.add(
          _Shot(
            origin + const Offset(-22, 14),
            const Offset(-160, speed * 0.95),
          ),
        );
        _shots.add(
          _Shot(origin + const Offset(22, 14), const Offset(160, speed * 0.95)),
        );
      }
    }

    // Spawning.
    final quotaDone = _kills >= _quota;
    if (!quotaDone) {
      _spawnCd -= dt;
      if (_spawnCd <= 0) {
        _spawnCd =
            max(0.35, 1.25 - _difficulty * 0.8) *
            (0.7 + _rnd.nextDouble() * 0.6);
        _spawnEnemy();
      }
    } else if (_bossLevel && !_bossSpawned && _enemies.isEmpty) {
      _bossSpawned = true;
      _banner = AppStrings.of(context).bossIncoming;
      _bannerTtl = 2;
      context.read<AppProvider>().sound.play(Sfx.bossAlarm);
      _enemies.add(
        _Enemy(_EnemyKind.boss, Offset(w / 2, -80), 40.0 + _level * 2, 0, 1.5),
      );
    } else if (_enemies.isEmpty) {
      _finish(true);
      return;
    }

    // Enemies.
    for (final e in _enemies) {
      e.phase += dt;
      e.flash = max(0, e.flash - dt * 6);
      switch (e.kind) {
        case _EnemyKind.drone:
          e.pos += Offset(
            cos(e.phase * 2.4) * 90 * dt,
            (90 + _difficulty * 110) * dt,
          );
        case _EnemyKind.tank:
          e.pos += Offset(0, (55 + _difficulty * 60) * dt);
        case _EnemyKind.gunner:
          final stopY = h * 0.28;
          final dy = e.pos.dy < stopY ? 110 * dt : 0.0;
          e.pos += Offset(sin(e.phase * 1.3) * 70 * dt, dy);
        case _EnemyKind.boss:
          final y = e.pos.dy < h * 0.2 ? 60 * dt : 0.0;
          e.pos = Offset(w / 2 + sin(e.phase * 0.9) * (w * 0.32), e.pos.dy + y);
      }
      if (e.kind == _EnemyKind.gunner || e.kind == _EnemyKind.boss) {
        e.fireCd -= dt;
        if (e.fireCd <= 0 && e.pos.dy > 0) {
          final aim = (_ship - e.pos);
          final dir = aim / aim.distance;
          final speed = 220 + _difficulty * 140;
          if (e.kind == _EnemyKind.boss) {
            e.fireCd = max(0.5, 1.3 - _difficulty * 0.6);
            for (var k = -2; k <= 2; k++) {
              final a = atan2(dir.dy, dir.dx) + k * 0.22;
              _shots.add(
                _Shot(
                  e.pos + const Offset(0, 40),
                  Offset(cos(a), sin(a)) * speed,
                  enemy: true,
                ),
              );
            }
          } else {
            e.fireCd = max(0.9, 2.4 - _difficulty * 1.2) + _rnd.nextDouble();
            _shots.add(
              _Shot(e.pos + const Offset(0, 16), dir * speed, enemy: true),
            );
          }
        }
      }
    }
    // Enemies leaving the screen escape (no penalty besides no points).
    _enemies.removeWhere((e) => e.pos.dy > h + 60);

    // Shots.
    for (final s in _shots) {
      s.pos += s.vel * dt;
    }
    _shots.removeWhere(
      (s) =>
          s.pos.dy < -20 ||
          s.pos.dy > h + 20 ||
          s.pos.dx < -20 ||
          s.pos.dx > w + 20,
    );

    // Player shots vs enemies.
    final deadShots = <_Shot>{};
    for (final s in _shots.where((s) => !s.enemy)) {
      for (final e in _enemies) {
        if ((s.pos - e.pos).distance < e.radius + 4) {
          deadShots.add(s);
          e.hp -= 1;
          e.flash = 1;
          _burst(s.pos, const Color(0xFF80D8FF), 3, 120);
          break;
        }
      }
    }
    _shots.removeWhere(deadShots.contains);

    final dead = _enemies.where((e) => e.hp <= 0).toList();
    for (final e in dead) {
      _enemies.remove(e);
      _kills += e.kind == _EnemyKind.boss ? 0 : 1;
      _score += switch (e.kind) {
        _EnemyKind.drone => 10,
        _EnemyKind.tank => 30,
        _EnemyKind.gunner => 25,
        _EnemyKind.boss => 300 + _level * 5,
      };
      final color = _enemyColor(e.kind);
      _burst(
        e.pos,
        color,
        e.kind == _EnemyKind.boss ? 60 : 18,
        e.kind == _EnemyKind.boss ? 380 : 220,
      );
      _shake = e.kind == _EnemyKind.boss ? 14 : 4;
      context.read<AppProvider>().sound.play(
        e.kind == _EnemyKind.boss ? Sfx.bigExplosion : Sfx.explosion,
      );
      if (_rnd.nextDouble() < 0.08 && _power < 3) {
        _powerUps.add(_PowerUp(e.pos));
      }
    }

    // Power-ups.
    for (final p in _powerUps) {
      p.pos += Offset(0, 120 * dt);
    }
    _powerUps.removeWhere((p) {
      if ((p.pos - _ship).distance < 30) {
        _power = min(3, _power + 1);
        _score += 5;
        context.read<AppProvider>().sound.play(Sfx.powerUp);
        return true;
      }
      return p.pos.dy > h + 20;
    });

    // Hits on the player.
    if (_invuln <= 0) {
      final hitShot = _shots
          .where((s) => s.enemy && (s.pos - _ship).distance < 18)
          .toList();
      final hitEnemy = _enemies
          .where((e) => (e.pos - _ship).distance < e.radius + 16)
          .toList();
      if (hitShot.isNotEmpty || hitEnemy.isNotEmpty) {
        _shots.removeWhere(hitShot.contains);
        for (final e in hitEnemy) {
          if (e.kind != _EnemyKind.boss) e.hp = 0;
        }
        _enemies.removeWhere((e) => e.hp <= 0);
        if (_shield > 0) {
          _shield--;
          _invuln = 1.0;
          _shake = 6;
          _burst(_ship, const Color(0xFF69F0AE), 22, 220);
          context.read<AppProvider>().sound.play(Sfx.shield);
        } else {
          _lives--;
          _power = max(1, _power - 1);
          _invuln = 1.6;
          _shake = 12;
          _burst(_ship, const Color(0xFFFF5252), 26, 260);
          context.read<AppProvider>().sound.play(Sfx.hurt);
          if (_lives <= 0) _finish(false);
        }
      }
    }
  }

  void _spawnEnemy() {
    final w = _world.width;
    final roll = _rnd.nextDouble();
    _EnemyKind kind = _EnemyKind.drone;
    if (_level > 5 && roll < 0.25 + _difficulty * 0.15) kind = _EnemyKind.tank;
    if (_level > 12 && roll > 0.8 - _difficulty * 0.2) kind = _EnemyKind.gunner;
    final hp = switch (kind) {
      _EnemyKind.drone => 1.0 + (_difficulty > 0.6 ? 1 : 0),
      _EnemyKind.tank => 4.0 + _difficulty * 4,
      _EnemyKind.gunner => 2.0 + _difficulty * 2,
      _EnemyKind.boss => 1.0,
    };
    _enemies.add(
      _Enemy(
        kind,
        Offset(30 + _rnd.nextDouble() * (w - 60), -30),
        hp,
        _rnd.nextDouble() * pi * 2,
        1 + _rnd.nextDouble() * 1.5,
      ),
    );
  }

  Color _enemyColor(_EnemyKind k) => switch (k) {
    _EnemyKind.drone => const Color(0xFFFF4081),
    _EnemyKind.tank => const Color(0xFFFFAB40),
    _EnemyKind.gunner => const Color(0xFFB388FF),
    _EnemyKind.boss => const Color(0xFFFF1744),
  };

  void _burst(Offset at, Color color, int count, double speed) {
    for (var i = 0; i < count; i++) {
      final a = _rnd.nextDouble() * pi * 2;
      final v = speed * (0.3 + _rnd.nextDouble() * 0.7);
      _particles.add(
        _Particle(
          at,
          Offset(cos(a), sin(a)) * v,
          0.4 + _rnd.nextDouble() * 0.5,
          color,
          1.5 + _rnd.nextDouble() * 2.5,
        ),
      );
    }
  }

  void _finish(bool cleared) {
    if (_over) return;
    _over = true;
    _running = false;
    if (cleared) _score += _lives * 150;
    final provider = context.read<AppProvider>();
    if (cleared) provider.sound.playWin();
    provider.recordGame(
      gameType: 'space',
      difficulty: widget.initialDifficulty ?? GameLevels.difficultyFor(_level),
      score: _score,
      won: cleared,
    );
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => GameResultDialog(
          won: cleared,
          score: _score,
          gameTitle: AppStrings.of(context).gameName('space'),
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

  void _onDrag(Offset local) {
    if (_over) return;
    if (!_running) _running = true;
    final x = local.dx.clamp(20.0, _world.width - 20);
    final y = (local.dy - 60).clamp(_world.height * 0.35, _world.height - 40);
    _shipTarget = Offset(x, y);
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    const accent = Color(0xFF00B0FF);
    final remaining = max(0, _quota - _kills);

    return Scaffold(
      backgroundColor: const Color(0xFF05061A),
      body: SafeArea(
        child: Column(
          children: [
            ArcadeHud(
              title: strings.gameName('space'),
              level: widget.levelNumber,
              color: accent,
              stats: [
                HudStat(
                  icon: Icons.star_rounded,
                  value: '$_score',
                  color: const Color(0xFFFFD54F),
                ),
                HudStat(
                  icon: Icons.favorite_rounded,
                  value: '$_lives',
                  color: const Color(0xFFFF5252),
                ),
                if (_shield > 0)
                  HudStat(
                    icon: Icons.shield_rounded,
                    value: '$_shield',
                    color: const Color(0xFF69F0AE),
                  ),
                HudStat(
                  icon: _bossLevel && remaining == 0
                      ? Icons.whatshot_rounded
                      : Icons.gps_fixed_rounded,
                  value: _bossLevel && remaining == 0 ? 'BOSS' : '$remaining',
                  color: accent,
                ),
              ],
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, box) {
                  final size = Size(box.maxWidth, box.maxHeight);
                  if (_world != size) {
                    _world = size;
                    _ship = Offset(size.width / 2, size.height - 90);
                  }
                  final shake = _shake > 0
                      ? Offset(
                          (_rnd.nextDouble() - 0.5) * _shake,
                          (_rnd.nextDouble() - 0.5) * _shake,
                        )
                      : Offset.zero;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onPanDown: (d) => _onDrag(d.localPosition),
                    onPanUpdate: (d) => _onDrag(d.localPosition),
                    child: ClipRect(
                      child: Stack(
                        children: [
                          Transform.translate(
                            offset: shake,
                            child: CustomPaint(
                              size: size,
                              painter: _SpacePainter(this),
                            ),
                          ),
                          if (_banner != null)
                            Center(
                              child: Text(
                                _banner!,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 2,
                                  shadows: [
                                    Shadow(
                                      color: Color(0xFFFF1744),
                                      blurRadius: 24,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          if (!_running && !_over)
                            Center(
                              child: GlassCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                  vertical: 18,
                                ),
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.black.withValues(alpha: 0.55),
                                    Colors.black.withValues(alpha: 0.3),
                                  ],
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.pan_tool_alt_rounded,
                                      color: Colors.white,
                                      size: 36,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      strings.dragToFly,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 17,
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
                                    if (_bossLevel) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        strings.bossLevel,
                                        style: const TextStyle(
                                          color: Color(0xFFFF8A80),
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SpacePainter extends CustomPainter {
  final _SpaceScreenState s;

  _SpacePainter(this.s);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF0B0530), Color(0xFF1A0B4A), Color(0xFF05061A)],
        ).createShader(rect),
    );

    // Nebula glows.
    canvas.drawCircle(
      Offset(size.width * 0.2, size.height * 0.3),
      size.width * 0.5,
      Paint()
        ..color = const Color(0xFF7C4DFF).withValues(alpha: 0.12)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 80),
    );
    canvas.drawCircle(
      Offset(size.width * 0.9, size.height * 0.7),
      size.width * 0.45,
      Paint()
        ..color = const Color(0xFF00B0FF).withValues(alpha: 0.1)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 80),
    );

    // Parallax starfield.
    final star = Paint();
    for (var i = 0; i < s._stars.length; i++) {
      final layer = 1 + i % 3;
      final speed = 20.0 * layer;
      final p = s._stars[i];
      final y = (p.dy * size.height + s._time * speed) % size.height;
      star.color = Colors.white.withValues(alpha: 0.2 + layer * 0.2);
      canvas.drawCircle(Offset(p.dx * size.width, y), layer * 0.7, star);
    }

    // Power-ups.
    for (final p in s._powerUps) {
      canvas.drawCircle(
        p.pos,
        16,
        Paint()
          ..color = const Color(0xFF69F0AE).withValues(alpha: 0.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawCircle(p.pos, 10, Paint()..color = const Color(0xFF69F0AE));
      final tp = TextPainter(
        text: const TextSpan(
          text: 'P',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.w900,
            fontSize: 12,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, p.pos - Offset(tp.width / 2, tp.height / 2));
    }

    // Enemies.
    for (final e in s._enemies) {
      final color = Color.lerp(s._enemyColor(e.kind), Colors.white, e.flash)!;
      final r = e.radius;
      canvas.drawCircle(
        e.pos,
        r * 1.3,
        Paint()
          ..color = color.withValues(alpha: 0.3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12),
      );
      final body = Path();
      switch (e.kind) {
        case _EnemyKind.drone:
          body
            ..moveTo(e.pos.dx, e.pos.dy + r)
            ..lineTo(e.pos.dx - r, e.pos.dy - r * 0.6)
            ..lineTo(e.pos.dx, e.pos.dy - r * 0.2)
            ..lineTo(e.pos.dx + r, e.pos.dy - r * 0.6)
            ..close();
        case _EnemyKind.tank:
          body.addRRect(
            RRect.fromRectAndRadius(
              Rect.fromCenter(center: e.pos, width: r * 2, height: r * 1.6),
              Radius.circular(r * 0.4),
            ),
          );
        case _EnemyKind.gunner:
          for (var k = 0; k < 6; k++) {
            final a = k * pi / 3 + e.phase;
            final pt = e.pos + Offset(cos(a), sin(a)) * r;
            k == 0 ? body.moveTo(pt.dx, pt.dy) : body.lineTo(pt.dx, pt.dy);
          }
          body.close();
        case _EnemyKind.boss:
          body
            ..moveTo(e.pos.dx, e.pos.dy + r * 0.9)
            ..lineTo(e.pos.dx - r, e.pos.dy)
            ..lineTo(e.pos.dx - r * 0.7, e.pos.dy - r * 0.7)
            ..lineTo(e.pos.dx + r * 0.7, e.pos.dy - r * 0.7)
            ..lineTo(e.pos.dx + r, e.pos.dy)
            ..close();
      }
      canvas.drawPath(
        body,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(color, Colors.white, 0.35)!, color],
          ).createShader(Rect.fromCircle(center: e.pos, radius: r)),
      );
      canvas.drawCircle(
        e.pos,
        r * 0.22,
        Paint()..color = Colors.white.withValues(alpha: 0.85),
      );
      if (e.kind == _EnemyKind.boss || e.kind == _EnemyKind.tank) {
        final barW = r * 1.8;
        final top = e.pos - Offset(barW / 2, r + 12);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(top.dx, top.dy, barW, 5),
            const Radius.circular(3),
          ),
          Paint()..color = Colors.white24,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(
              top.dx,
              top.dy,
              barW * (e.hp / e.maxHp).clamp(0, 1),
              5,
            ),
            const Radius.circular(3),
          ),
          Paint()..color = const Color(0xFF69F0AE),
        );
      }
    }

    // Shots.
    for (final shot in s._shots) {
      final c = shot.enemy ? const Color(0xFFFF5252) : const Color(0xFF80D8FF);
      canvas.drawCircle(
        shot.pos,
        shot.enemy ? 7 : 6,
        Paint()
          ..color = c.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
      if (shot.enemy) {
        canvas.drawCircle(shot.pos, 4, Paint()..color = c);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: shot.pos, width: 4, height: 16),
            const Radius.circular(2),
          ),
          Paint()..color = Colors.white,
        );
      }
    }

    // Player ship.
    final blink = s._invuln > 0 && (s._time * 12).floor().isEven;
    if (!blink && s._lives > 0) {
      final p = s._ship;
      final flame = 10 + sin(s._time * 40) * 4;
      canvas.drawPath(
        Path()
          ..moveTo(p.dx - 7, p.dy + 18)
          ..lineTo(p.dx, p.dy + 18 + flame * 1.6)
          ..lineTo(p.dx + 7, p.dy + 18)
          ..close(),
        Paint()
          ..color = const Color(0xFFFFAB40)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(
        p,
        34,
        Paint()
          ..color = const Color(0xFF00B0FF).withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
      final ship = Path()
        ..moveTo(p.dx, p.dy - 28)
        ..lineTo(p.dx + 9, p.dy - 6)
        ..lineTo(p.dx + 26, p.dy + 14)
        ..lineTo(p.dx + 8, p.dy + 18)
        ..lineTo(p.dx, p.dy + 12)
        ..lineTo(p.dx - 8, p.dy + 18)
        ..lineTo(p.dx - 26, p.dy + 14)
        ..lineTo(p.dx - 9, p.dy - 6)
        ..close();
      canvas.drawPath(
        ship,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFE1F5FE), Color(0xFF00B0FF), Color(0xFF304FFE)],
          ).createShader(Rect.fromCircle(center: p, radius: 28)),
      );
      canvas.drawOval(
        Rect.fromCenter(center: p + const Offset(0, -6), width: 8, height: 14),
        Paint()..color = const Color(0xFF263238),
      );
    }

    // Shield bubble.
    if (s._shield > 0 && s._lives > 0) {
      canvas.drawCircle(
        s._ship,
        36 + sin(s._time * 6) * 2,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 + s._shield
          ..color = const Color(0xFF69F0AE).withValues(alpha: 0.7),
      );
      canvas.drawCircle(
        s._ship,
        36,
        Paint()..color = const Color(0xFF69F0AE).withValues(alpha: 0.08),
      );
    }

    // Particles.
    for (final p in s._particles) {
      final a = (p.life / p.maxLife).clamp(0.0, 1.0);
      canvas.drawCircle(
        p.pos,
        p.size * (0.5 + a),
        Paint()..color = p.color.withValues(alpha: a),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SpacePainter old) => true;
}
