import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/sound_manager.dart';
import '../../l10n/app_strings.dart';
import '../../models/game_levels.dart';
import '../../providers/app_provider.dart';
import '../../widgets/game_result_dialog.dart';
import '../../widgets/premium.dart';

/// Match-3: swap neighbouring gems to line up 3+ of a kind. Lines of 4 create
/// a "line" gem that clears its whole row or column when matched; lines of 5
/// create a nova that clears every gem of that colour.
class GemsScreen extends StatefulWidget {
  const GemsScreen({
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
  State<GemsScreen> createState() => _GemsScreenState();
}

enum _Special { none, row, col, nova }

class _Gem {
  final int id;
  int type;
  int row;
  int col;
  double drawRow;
  bool clearing = false;
  _Special special = _Special.none;

  _Gem(this.id, this.type, this.row, this.col) : drawRow = row.toDouble();
}

class _GemStyle {
  final IconData icon;
  final List<Color> colors;
  const _GemStyle(this.icon, this.colors);
}

const _styles = [
  _GemStyle(Icons.diamond_rounded, [Color(0xFFFF80AB), Color(0xFFC51162)]),
  _GemStyle(Icons.circle, [Color(0xFF80D8FF), Color(0xFF0091EA)]),
  _GemStyle(Icons.hexagon_rounded, [Color(0xFFB9F6CA), Color(0xFF00C853)]),
  _GemStyle(Icons.star_rounded, [Color(0xFFFFFF8D), Color(0xFFFFAB00)]),
  _GemStyle(Icons.favorite_rounded, [Color(0xFFFF8A80), Color(0xFFD50000)]),
  _GemStyle(Icons.square_rounded, [Color(0xFFEA80FC), Color(0xFF6200EA)]),
];

class _GemsScreenState extends State<GemsScreen> {
  static const int _size = 8;
  final Random _rnd = Random();

  late int _level;
  late List<int> _targets;
  late int _types;
  late List<List<_Gem?>> _grid;
  int _nextId = 0;

  int _score = 0;
  int _moves = 0;
  bool _busy = false;
  bool _over = false;
  Point<int>? _selected;
  Offset? _panStart;
  Point<int>? _panCell;

  bool _boostersUsed = false;
  String? _popup;
  int _popupKey = 0;

  @override
  void initState() {
    super.initState();
    _level =
        widget.levelNumber ??
        GameLevels.freePlayLevel(widget.initialDifficulty ?? 'Fácil');
    _start();
  }

  void _start() {
    _targets = GameLevels.nativeTargets('gems', _level);
    _types = _level <= 25 ? 5 : 6;
    _moves = max(14, 26 - _level ~/ 8);
    _score = 0;
    _over = false;
    _busy = false;
    _selected = null;
    _popup = null;
    _grid = List.generate(_size, (_) => List<_Gem?>.filled(_size, null));
    for (var r = 0; r < _size; r++) {
      for (var c = 0; c < _size; c++) {
        int type;
        do {
          type = _rnd.nextInt(_types);
        } while ((c >= 2 &&
                _grid[r][c - 1]!.type == type &&
                _grid[r][c - 2]!.type == type) ||
            (r >= 2 &&
                _grid[r - 1][c]!.type == type &&
                _grid[r - 2][c]!.type == type));
        _grid[r][c] = _Gem(_nextId++, type, r, c);
      }
    }
    if (!_hasMoves()) {
      _start();
      return;
    }
    if (!_boostersUsed) {
      _boostersUsed = true;
      if (widget.boosters.contains('gems_moves')) _moves += 5;
      if (widget.boosters.contains('gems_nova')) {
        final gems = _allGems.toList()..shuffle(_rnd);
        gems[0].special = _Special.nova;
        gems[1].special = _Special.row;
        gems[2].special = _Special.col;
      }
    }
  }

  Iterable<_Gem> get _allGems sync* {
    for (final row in _grid) {
      for (final g in row) {
        if (g != null) yield g;
      }
    }
  }

  // ── Matching ──

  /// Each run is a list of cells of length >= 3, plus its orientation.
  List<({List<Point<int>> cells, bool horizontal})> _findRuns() {
    final runs = <({List<Point<int>> cells, bool horizontal})>[];
    for (var r = 0; r < _size; r++) {
      var c = 0;
      while (c < _size) {
        final t = _grid[r][c]?.type;
        var e = c + 1;
        while (e < _size && t != null && _grid[r][e]?.type == t) {
          e++;
        }
        if (t != null && e - c >= 3) {
          runs.add((
            cells: [for (var i = c; i < e; i++) Point(r, i)],
            horizontal: true,
          ));
        }
        c = e;
      }
    }
    for (var c = 0; c < _size; c++) {
      var r = 0;
      while (r < _size) {
        final t = _grid[r][c]?.type;
        var e = r + 1;
        while (e < _size && t != null && _grid[e][c]?.type == t) {
          e++;
        }
        if (t != null && e - r >= 3) {
          runs.add((
            cells: [for (var i = r; i < e; i++) Point(i, c)],
            horizontal: false,
          ));
        }
        r = e;
      }
    }
    return runs;
  }

  bool _hasMoves() {
    for (var r = 0; r < _size; r++) {
      for (var c = 0; c < _size; c++) {
        for (final d in const [Point(0, 1), Point(1, 0)]) {
          final r2 = r + d.x, c2 = c + d.y;
          if (r2 >= _size || c2 >= _size) continue;
          _swapCells(Point(r, c), Point(r2, c2));
          final ok = _findRuns().isNotEmpty;
          _swapCells(Point(r, c), Point(r2, c2));
          if (ok) return true;
        }
      }
    }
    return false;
  }

  void _swapCells(Point<int> a, Point<int> b) {
    final ga = _grid[a.x][a.y];
    final gb = _grid[b.x][b.y];
    _grid[a.x][a.y] = gb;
    _grid[b.x][b.y] = ga;
    gb
      ?..row = a.x
      ..col = a.y;
    ga
      ?..row = b.x
      ..col = b.y;
  }

  Future<void> _wait(int ms) => Future.delayed(Duration(milliseconds: ms));

  // ── Turn resolution ──

  Future<void> _trySwap(Point<int> a, Point<int> b) async {
    if (_busy || _over) return;
    if ((a.x - b.x).abs() + (a.y - b.y).abs() != 1) return;
    _busy = true;
    _selected = null;
    final sound = context.read<AppProvider>().sound;
    sound.play(Sfx.swap);

    _swapCells(a, b);
    _syncDraw();
    setState(() {});
    await _wait(200);
    if (!mounted) return;

    // Two specials swapped together, or a nova swapped with any gem.
    final ga = _grid[a.x][a.y]!, gb = _grid[b.x][b.y]!;
    final novaSwap = ga.special == _Special.nova || gb.special == _Special.nova;

    var runs = _findRuns();
    if (runs.isEmpty && !novaSwap) {
      sound.playError();
      _swapCells(a, b);
      _syncDraw();
      setState(() {});
      await _wait(200);
      _busy = false;
      return;
    }

    _moves--;
    var combo = 0;
    Set<Point<int>>? forced;
    if (novaSwap) {
      final nova = ga.special == _Special.nova ? ga : gb;
      final other = identical(nova, ga) ? gb : ga;
      forced = {Point(nova.row, nova.col)};
      for (final g in _allGems) {
        if (g.type == other.type) forced.add(Point(g.row, g.col));
      }
    }

    while (runs.isNotEmpty || forced != null) {
      if (!mounted) return;
      combo++;
      final clear = <Point<int>>{...?forced};
      forced = null;
      final creations = <Point<int>, _Special>{};
      for (final run in runs) {
        clear.addAll(run.cells);
        if (run.cells.length >= 4) {
          // Place the special where the player swapped, when possible.
          final anchor = run.cells.contains(a)
              ? a
              : (run.cells.contains(b) ? b : run.cells[run.cells.length ~/ 2]);
          creations[anchor] = run.cells.length >= 5
              ? _Special.nova
              : (run.horizontal ? _Special.col : _Special.row);
        }
      }
      final firedKinds = _expandSpecials(clear, creations.keys.toSet());
      clear.removeAll(creations.keys);

      final gained = (clear.length + creations.length) * 20 * combo;
      _score += gained;
      _showPopup(combo > 1 ? '+$gained  x$combo' : '+$gained');
      // Chains climb in pitch; specials add their own blast on top.
      if (combo > 1) {
        sound.playCombo(combo - 1);
      } else {
        sound.play(Sfx.pop);
      }
      if (novaSwap && combo == 1 || firedKinds.contains(_Special.nova)) {
        sound.play(Sfx.nova);
      } else if (firedKinds.isNotEmpty) {
        sound.play(Sfx.special);
      } else if (creations.isNotEmpty) {
        sound.play(Sfx.powerUp);
      }

      for (final p in clear) {
        _grid[p.x][p.y]?.clearing = true;
      }
      creations.forEach((p, s) => _grid[p.x][p.y]?.special = s);
      setState(() {});
      await _wait(200);
      if (!mounted) return;

      for (final p in clear) {
        _grid[p.x][p.y] = null;
      }
      await _collapse();
      if (!mounted) return;
      runs = _findRuns();
    }

    if (!_hasMoves()) {
      _showPopup(AppStrings.of(context).shuffle);
      sound.play(Sfx.whoosh);
      await _wait(500);
      _reshuffle();
    }
    _busy = false;
    _checkEnd();
  }

  /// Specials caught in [clear] blast their row/column/colour too.
  /// Returns which kinds of special gems went off.
  Set<_Special> _expandSpecials(Set<Point<int>> clear, Set<Point<int>> keep) {
    final queue = clear.toList();
    final fired = <Point<int>>{};
    final kinds = <_Special>{};
    while (queue.isNotEmpty) {
      final p = queue.removeLast();
      if (fired.contains(p) || keep.contains(p)) continue;
      final g = _grid[p.x][p.y];
      if (g == null || g.special == _Special.none) continue;
      fired.add(p);
      kinds.add(g.special);
      final extra = <Point<int>>[];
      switch (g.special) {
        case _Special.row:
          for (var c = 0; c < _size; c++) {
            extra.add(Point(p.x, c));
          }
        case _Special.col:
          for (var r = 0; r < _size; r++) {
            extra.add(Point(r, p.y));
          }
        case _Special.nova:
          for (final o in _allGems) {
            if (o.type == g.type) extra.add(Point(o.row, o.col));
          }
        case _Special.none:
          break;
      }
      for (final e in extra) {
        if (clear.add(e)) queue.add(e);
      }
    }
    return kinds;
  }

  void _syncDraw() {
    for (final g in _allGems) {
      g.drawRow = g.row.toDouble();
    }
  }

  Future<void> _collapse() async {
    for (var c = 0; c < _size; c++) {
      var write = _size - 1;
      for (var r = _size - 1; r >= 0; r--) {
        final g = _grid[r][c];
        if (g != null) {
          _grid[r][c] = null;
          _grid[write][c] = g..row = write;
          write--;
        }
      }
      final missing = write + 1;
      for (var r = write; r >= 0; r--) {
        final g = _Gem(_nextId++, _rnd.nextInt(_types), r, c);
        g.drawRow = (r - missing).toDouble(); // start above the board
        _grid[r][c] = g;
      }
    }
    setState(() {}); // new gems appear above the board
    await _wait(20);
    if (!mounted) return;
    _syncDraw();
    setState(() {}); // everything falls into place
    await _wait(280);
  }

  void _reshuffle() {
    final gems = _allGems.toList();
    do {
      final types = gems.map((g) => g.type).toList()..shuffle(_rnd);
      for (var i = 0; i < gems.length; i++) {
        gems[i].type = types[i];
      }
    } while (_findRuns().isNotEmpty || !_hasMoves());
    setState(() {});
  }

  void _showPopup(String text) {
    setState(() {
      _popup = text;
      _popupKey++;
    });
  }

  void _checkEnd() {
    if (_over) return;
    final threeStars = _score >= _targets[2];
    if (_moves > 0 && !threeStars) {
      setState(() {});
      return;
    }
    // Leftover moves become bonus points when the level is crushed early.
    if (threeStars && _moves > 0) _score += _moves * 60;
    _over = true;
    final won = _score >= _targets[0];
    final provider = context.read<AppProvider>();
    if (won) provider.sound.playWin();
    provider.recordGame(
      gameType: 'gems',
      difficulty: widget.initialDifficulty ?? GameLevels.difficultyFor(_level),
      score: _score,
      won: won,
    );
    setState(() {});
    Future.delayed(const Duration(milliseconds: 600), () {
      if (!mounted) return;
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => GameResultDialog(
          won: won,
          score: _score,
          gameTitle: AppStrings.of(context).gameName('gems'),
          onPlayAgain: () {
            Navigator.pop(context);
            setState(_start);
          },
          onGoHome: () {
            Navigator.pop(context);
            Navigator.pop(context);
          },
        ),
      );
    });
  }

  // ── Input ──

  Point<int>? _cellAt(Offset local, double cell) {
    final r = (local.dy / cell).floor();
    final c = (local.dx / cell).floor();
    if (r < 0 || c < 0 || r >= _size || c >= _size) return null;
    return Point(r, c);
  }

  void _onTap(Point<int> p) {
    if (_busy || _over) return;
    final sel = _selected;
    if (sel == null) {
      setState(() => _selected = p);
    } else if (sel == p) {
      setState(() => _selected = null);
    } else if ((sel.x - p.x).abs() + (sel.y - p.y).abs() == 1) {
      _trySwap(sel, p);
    } else {
      setState(() => _selected = p);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final progress = (_score / _targets[2]).clamp(0.0, 1.0);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF1A0B3D), Color(0xFF3B1472), Color(0xFF12082B)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              ArcadeHud(
                title: strings.gameName('gems'),
                level: widget.levelNumber,
                color: const Color(0xFFE040FB),
                stats: [
                  HudStat(
                    icon: Icons.star_rounded,
                    value: '$_score',
                    color: const Color(0xFFFFD54F),
                  ),
                  HudStat(
                    icon: Icons.touch_app_rounded,
                    value: '$_moves',
                    color: _moves <= 3
                        ? const Color(0xFFFF5252)
                        : const Color(0xFF80D8FF),
                  ),
                  HudStat(
                    icon: Icons.flag_rounded,
                    value: '${_targets[0]}',
                    color: const Color(0xFF69F0AE),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: _StarProgress(progress: progress, targets: _targets),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final side = min(box.maxWidth - 24, box.maxHeight - 24);
                    final cell = side / _size;
                    return Center(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            width: side + 12,
                            height: side + 12,
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.3),
                              borderRadius: BorderRadius.circular(22),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.15),
                                width: 1.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFFE040FB,
                                  ).withValues(alpha: 0.25),
                                  blurRadius: 30,
                                ),
                              ],
                            ),
                          ),
                          GestureDetector(
                            onTapUp: (d) {
                              final p = _cellAt(d.localPosition, cell);
                              if (p != null) _onTap(p);
                            },
                            onPanStart: (d) {
                              _panStart = d.localPosition;
                              _panCell = _cellAt(d.localPosition, cell);
                            },
                            onPanUpdate: (d) {
                              final start = _panStart, from = _panCell;
                              if (start == null || from == null) return;
                              final delta = d.localPosition - start;
                              if (delta.distance < cell * 0.35) return;
                              final to = delta.dx.abs() > delta.dy.abs()
                                  ? Point(
                                      from.x,
                                      from.y + delta.dx.sign.toInt(),
                                    )
                                  : Point(
                                      from.x + delta.dy.sign.toInt(),
                                      from.y,
                                    );
                              _panStart = null;
                              if (to.x >= 0 &&
                                  to.y >= 0 &&
                                  to.x < _size &&
                                  to.y < _size) {
                                _trySwap(from, to);
                              }
                            },
                            child: SizedBox(
                              width: side,
                              height: side,
                              child: ClipRect(
                                child: Stack(
                                  children: [
                                    // Checkerboard cells.
                                    for (var r = 0; r < _size; r++)
                                      for (var c = 0; c < _size; c++)
                                        Positioned(
                                          left: c * cell,
                                          top: r * cell,
                                          width: cell,
                                          height: cell,
                                          child: Container(
                                            margin: const EdgeInsets.all(1),
                                            decoration: BoxDecoration(
                                              color: Colors.white.withValues(
                                                alpha: (r + c).isEven
                                                    ? 0.07
                                                    : 0.03,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                            ),
                                          ),
                                        ),
                                    for (final g in _allGems)
                                      AnimatedPositioned(
                                        key: ValueKey(g.id),
                                        duration: const Duration(
                                          milliseconds: 240,
                                        ),
                                        curve: Curves.easeInCubic,
                                        left: g.col * cell,
                                        top: g.drawRow * cell,
                                        width: cell,
                                        height: cell,
                                        child: _GemTile(
                                          gem: g,
                                          selected:
                                              _selected == Point(g.row, g.col),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (_popup != null)
                            IgnorePointer(
                              child: TweenAnimationBuilder<double>(
                                key: ValueKey(_popupKey),
                                tween: Tween(begin: 0, end: 1),
                                duration: const Duration(milliseconds: 900),
                                builder: (context, t, child) => Opacity(
                                  opacity: (1 - t).clamp(0, 1),
                                  child: Transform.translate(
                                    offset: Offset(0, -40 * t),
                                    child: Transform.scale(
                                      scale:
                                          0.8 +
                                          0.5 *
                                              Curves.elasticOut.transform(
                                                min(1, t * 2),
                                              ),
                                      child: child,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  _popup!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 34,
                                    fontWeight: FontWeight.w900,
                                    shadows: [
                                      Shadow(
                                        color: Color(0xFFE040FB),
                                        blurRadius: 18,
                                      ),
                                      Shadow(
                                        color: Colors.black54,
                                        offset: Offset(0, 3),
                                        blurRadius: 4,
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
      ),
    );
  }
}

class _GemTile extends StatelessWidget {
  final _Gem gem;
  final bool selected;

  const _GemTile({required this.gem, required this.selected});

  @override
  Widget build(BuildContext context) {
    final style = _styles[gem.type % _styles.length];
    final special = gem.special;
    return AnimatedScale(
      scale: gem.clearing ? 0 : (selected ? 1.12 : 1),
      duration: Duration(milliseconds: gem.clearing ? 200 : 150),
      curve: gem.clearing ? Curves.easeInBack : Curves.easeOut,
      child: AnimatedOpacity(
        opacity: gem.clearing ? 0 : 1,
        duration: const Duration(milliseconds: 200),
        child: Container(
          margin: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            gradient: RadialGradient(
              center: const Alignment(-0.3, -0.4),
              radius: 1.0,
              colors: [
                style.colors.first.withValues(alpha: selected ? 0.55 : 0.35),
                style.colors.last.withValues(alpha: 0.12),
              ],
            ),
            border: selected
                ? Border.all(color: Colors.white, width: 2)
                : (special != _Special.none
                      ? Border.all(color: style.colors.first, width: 1.5)
                      : null),
            boxShadow: special != _Special.none || selected
                ? [
                    BoxShadow(
                      color: style.colors.first.withValues(alpha: 0.8),
                      blurRadius: 12,
                    ),
                  ]
                : null,
          ),
          child: LayoutBuilder(
            builder: (context, box) {
              final s = box.maxWidth;
              return Stack(
                alignment: Alignment.center,
                children: [
                  ShaderMask(
                    shaderCallback: (rect) => LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: special == _Special.nova
                          ? const [
                              Colors.white,
                              Color(0xFFFFD54F),
                              Color(0xFFE040FB),
                            ]
                          : [
                              Colors.white,
                              style.colors.first,
                              style.colors.last,
                            ],
                      stops: const [0, 0.35, 1],
                    ).createShader(rect),
                    child: Icon(
                      special == _Special.nova
                          ? Icons.brightness_7_rounded
                          : style.icon,
                      size: s * 0.82,
                      color: Colors.white,
                      shadows: const [
                        Shadow(
                          color: Colors.black45,
                          offset: Offset(0, 2),
                          blurRadius: 3,
                        ),
                      ],
                    ),
                  ),
                  if (special == _Special.row || special == _Special.col)
                    RotatedBox(
                      quarterTurns: special == _Special.col ? 1 : 0,
                      child: Icon(
                        Icons.swap_horiz_rounded,
                        size: s * 0.5,
                        color: Colors.white,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StarProgress extends StatelessWidget {
  final double progress;
  final List<int> targets;

  const _StarProgress({required this.progress, required this.targets});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        return SizedBox(
          height: 30,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.centerLeft,
            children: [
              Container(
                height: 12,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                curve: Curves.easeOutCubic,
                width: max(12.0, w * progress),
                height: 12,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFE040FB), Color(0xFFFFD54F)],
                  ),
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFFD54F).withValues(alpha: 0.5),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
              for (var i = 0; i < 3; i++)
                Positioned(
                  left: w * (targets[i] / targets[2]) - 14,
                  child: Icon(
                    Icons.star_rounded,
                    size: 28,
                    color: progress * targets[2] >= targets[i]
                        ? const Color(0xFFFFD54F)
                        : Colors.white.withValues(alpha: 0.35),
                    shadows: const [
                      Shadow(color: Colors.black54, blurRadius: 4),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
