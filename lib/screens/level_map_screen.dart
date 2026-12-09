import 'dart:math';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/game_launcher.dart';
import '../core/sound_manager.dart';
import '../l10n/app_strings.dart';
import '../models/game_info.dart';
import '../models/game_levels.dart';
import '../providers/app_provider.dart';
import '../models/booster.dart';
import '../widgets/chest_sheet.dart';
import '../widgets/lives.dart';
import '../widgets/premium.dart';

/// Saga-style winding path of levels for one game. Level 1 sits at the
/// bottom; the player climbs through five themed chapters.
class LevelMapScreen extends StatefulWidget {
  final GameInfo game;

  const LevelMapScreen({super.key, required this.game});

  @override
  State<LevelMapScreen> createState() => _LevelMapScreenState();
}

class _LevelMapScreenState extends State<LevelMapScreen>
    with SingleTickerProviderStateMixin {
  static const double _spacing = 110;
  static const double _bottomPad = 230;
  static const double _topPad = 160;

  final ScrollController _scroll = ScrollController();
  late final AnimationController _bob;

  int get _count => GameLevels.levelsPerGame;
  double get _height => _bottomPad + _topPad + (_count - 1) * _spacing;

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scrollToCurrent(animate: false),
    );
  }

  @override
  void dispose() {
    _bob.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Distance of level [n] from the bottom of the content.
  double _fromBottom(int n) => _bottomPad + (n - 1) * _spacing;

  Offset _nodeCenter(int n, double width) {
    final y = _height - _fromBottom(n);
    final amp = min(width * 0.28, 130.0);
    final x = width / 2 + sin(n * 0.85) * amp;
    return Offset(x, y);
  }

  void _scrollToLevel(int n, {bool animate = true}) {
    if (!_scroll.hasClients) return;
    final viewport = _scroll.position.viewportDimension;
    final target = (_fromBottom(n) - viewport * 0.4).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    if (animate) {
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
      );
    } else {
      _scroll.jumpTo(target);
    }
  }

  void _scrollToCurrent({bool animate = true}) {
    final provider = context.read<AppProvider>();
    _scrollToLevel(provider.unlockedLevel(widget.game.id), animate: animate);
  }

  Future<void> _play(LevelSpec level, Set<String> boosters) async {
    await GameLauncher.play(
      context,
      widget.game,
      level: level,
      boosters: boosters,
    );
    if (!mounted) return;
    final next = context.read<AppProvider>().consumeNextLevelRequest();
    if (next != null && next.gameId == widget.game.id) {
      context.read<AppProvider>().sound.play(Sfx.unlock);
      _scrollToLevel(next.number);
      await Future.delayed(const Duration(milliseconds: 450));
      if (!mounted) return;
      _openLevel(next.number);
    } else {
      _scrollToCurrent();
    }
  }

  void _openLevel(int n) {
    final provider = context.read<AppProvider>();
    final strings = AppStrings.of(context);
    if (n > provider.unlockedLevel(widget.game.id)) {
      provider.sound.playError();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(strings.levelLocked),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    provider.sound.playTap();
    final level = LevelSpec(widget.game.id, n);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _LevelSheet(
        game: widget.game,
        level: level,
        stars: provider.starsFor(widget.game.id, n),
        onPlay: (boosters) {
          Navigator.pop(context);
          _play(level, boosters);
        },
      ),
    );
  }

  void _openFreePlay() {
    final strings = AppStrings.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: GlassCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  strings.freePlay,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 16),
                for (final d in const ['Fácil', 'Medio', 'Difícil'])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: SizedBox(
                      width: double.infinity,
                      child: GlowButton(
                        label: strings.difficultyLabel(d),
                        colors: d == 'Fácil'
                            ? const [Color(0xFF00C853), Color(0xFF64DD17)]
                            : d == 'Medio'
                            ? const [Color(0xFFFF9100), Color(0xFFFFC400)]
                            : const [Color(0xFFD50000), Color(0xFFFF4081)],
                        onTap: () {
                          Navigator.pop(sheetContext);
                          GameLauncher.play(
                            context,
                            widget.game,
                            difficulty: d,
                          );
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final strings = AppStrings.of(context);
    final game = widget.game;
    final current = provider.unlockedLevel(game.id);
    final width = MediaQuery.of(context).size.width;
    final completed = provider.levelsCompleted(game.id);

    final stars = List.generate(
      _count,
      (i) => provider.starsFor(game.id, i + 1),
    );
    final centers = List.generate(_count, (i) => _nodeCenter(i + 1, width));

    return Scaffold(
      backgroundColor: const Color(0xFF0E0B24),
      body: Stack(
        children: [
          SingleChildScrollView(
            controller: _scroll,
            reverse: true,
            physics: const BouncingScrollPhysics(),
            child: SizedBox(
              width: width,
              height: _height,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _MapPainter(
                        centers: centers,
                        current: current,
                        height: _height,
                        spacing: _spacing,
                        bottomPad: _bottomPad,
                        accent: game.color,
                      ),
                    ),
                  ),
                  // Chapter banners.
                  for (var c = 0; c < GameLevels.chapters.length; c++)
                    Positioned(
                      left: 0,
                      right: 0,
                      top:
                          _height -
                          _fromBottom(c * GameLevels.perChapter + 1) +
                          52,
                      child: Center(
                        child: _ChapterBanner(
                          index: c,
                          chapter: GameLevels.chapters[c],
                          locked: c * GameLevels.perChapter + 1 > current,
                          stars: provider.chapterStars(game.id, c),
                          readyChests: provider.readyChests(game.id, c),
                          onTap: () => showChestSheet(context, game, c),
                        ),
                      ),
                    ),
                  // Decorative sparkles.
                  for (var c = 0; c < GameLevels.chapters.length; c++)
                    Positioned(
                      left: c.isEven ? 8 : width - 128,
                      top:
                          _height - _fromBottom(c * GameLevels.perChapter + 10),
                      child: const Opacity(
                        opacity: 0.7,
                        child: LottieFx('sparkles', size: 120),
                      ),
                    ),
                  // Level nodes.
                  for (var n = 1; n <= _count; n++)
                    Positioned(
                      left: centers[n - 1].dx - 45,
                      top: centers[n - 1].dy - 45,
                      child: _LevelNode(
                        number: n,
                        stars: stars[n - 1],
                        state: n < current || stars[n - 1] > 0
                            ? _NodeState.done
                            : (n == current
                                  ? _NodeState.current
                                  : _NodeState.locked),
                        boss: n % GameLevels.perChapter == 0,
                        color: game.color,
                        colorEnd: game.gradientEnd,
                        bob: _bob,
                        avatar: provider.equippedAvatar.icon,
                        onTap: () => _openLevel(n),
                      ),
                    ),
                ],
              ),
            ),
          ),
          // Top bar.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: GlassCard(
                radius: 22,
                padding: const EdgeInsets.fromLTRB(4, 6, 14, 6),
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.black.withValues(alpha: 0.2),
                  ],
                ),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.arrow_back_ios_new_rounded,
                        color: Colors.white,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [game.color, game.gradientEnd],
                        ),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(game.icon, color: Colors.white, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            strings.gameName(game.id),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                            ),
                          ),
                          Text(
                            strings.levelsDone(completed, _count),
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.7),
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const LivesPill(onDark: true),
                    const SizedBox(width: 8),
                    const Icon(
                      Icons.star_rounded,
                      color: Color(0xFFFFD54F),
                      size: 20,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      '${provider.totalStars(game.id)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // Bottom actions.
          Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: GlowButton(
                        label:
                            '${strings.continueLabel} · ${strings.levelShort(current)}',
                        icon: Icons.play_arrow_rounded,
                        colors: [game.color, game.gradientEnd],
                        onTap: () {
                          _scrollToCurrent();
                          _openLevel(current);
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    PressableScale(
                      onTap: _openFreePlay,
                      child: Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.15),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.4),
                          ),
                        ),
                        child: const Icon(
                          Icons.sports_esports_rounded,
                          color: Colors.white,
                        ),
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
  }
}

enum _NodeState { done, current, locked }

class _LevelNode extends StatelessWidget {
  final int number;
  final int stars;
  final _NodeState state;
  final bool boss;
  final Color color;
  final Color colorEnd;
  final Animation<double> bob;
  final IconData avatar;
  final VoidCallback onTap;

  const _LevelNode({
    required this.number,
    required this.stars,
    required this.state,
    required this.boss,
    required this.color,
    required this.colorEnd,
    required this.bob,
    required this.avatar,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final size = boss ? 74.0 : 62.0;
    final locked = state == _NodeState.locked;
    final current = state == _NodeState.current;
    final faceColors = locked
        ? const [Color(0xFF5C5F7A), Color(0xFF3E4058)]
        : boss
        ? const [Color(0xFFFFD54F), Color(0xFFFF8F00)]
        : [colorEnd, color];

    return SizedBox(
      width: 90,
      height: 90,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (current) const LottieFx('level_pulse', size: 130),
          PressableScale(
            onTap: onTap,
            pressedScale: 0.88,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                // 3D "coin" look: darker rim at the bottom.
                boxShadow: [
                  BoxShadow(
                    color: Color.lerp(faceColors.last, Colors.black, 0.45)!,
                    offset: const Offset(0, 6),
                  ),
                  if (!locked)
                    BoxShadow(
                      color: faceColors.first.withValues(
                        alpha: current ? 0.9 : 0.45,
                      ),
                      blurRadius: current ? 26 : 14,
                    ),
                ],
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: faceColors,
                ),
                border: Border.all(
                  color: Colors.white.withValues(alpha: locked ? 0.25 : 0.85),
                  width: 3,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Glossy highlight.
                  Positioned(
                    top: 5,
                    child: Container(
                      width: size * 0.55,
                      height: size * 0.22,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(size),
                        color: Colors.white.withValues(
                          alpha: locked ? 0.08 : 0.35,
                        ),
                      ),
                    ),
                  ),
                  if (locked)
                    Icon(
                      Icons.lock_rounded,
                      color: Colors.white.withValues(alpha: 0.6),
                      size: 24,
                    )
                  else
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (boss)
                          const Icon(
                            Icons.workspace_premium_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        Text(
                          '$number',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: boss ? 20 : 22,
                            shadows: const [
                              Shadow(
                                color: Colors.black38,
                                offset: Offset(0, 2),
                                blurRadius: 2,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
          if (state == _NodeState.done)
            Positioned(
              top: boss ? -10 : -4,
              child: StarRow(stars: stars, size: 20, raised: true),
            ),
          if (current)
            AnimatedBuilder(
              animation: bob,
              builder: (context, child) =>
                  Positioned(top: -44 - bob.value * 10, child: child!),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  boxShadow: [
                    BoxShadow(
                      color: color.withValues(alpha: 0.7),
                      blurRadius: 12,
                    ),
                  ],
                ),
                child: CircleAvatar(
                  radius: 16,
                  backgroundColor: color,
                  child: Icon(avatar, color: Colors.white, size: 18),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ChapterBanner extends StatelessWidget {
  final int index;
  final LevelChapter chapter;
  final bool locked;
  final int stars;
  final int readyChests;
  final VoidCallback onTap;

  const _ChapterBanner({
    required this.index,
    required this.chapter,
    required this.locked,
    required this.stars,
    required this.readyChests,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PressableScale(
      onTap: onTap,
      child: Opacity(
        opacity: locked ? 0.55 : 1,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [chapter.colors.last, chapter.colors.first],
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.5),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: chapter.colors.last.withValues(alpha: 0.6),
                blurRadius: 18,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(chapter.icon, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '${strings.chapterLabel(index + 1)} · ${strings.isSpanish ? chapter.nameEs : chapter.nameEn}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: readyChests > 0
                      ? const Color(0xFFFFC107)
                      : Colors.black.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.inventory_2_rounded,
                      size: 15,
                      color: readyChests > 0
                          ? const Color(0xFF3E2723)
                          : Colors.white,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      readyChests > 0
                          ? '!' * readyChests
                          : '$stars/${GameLevels.perChapter * 3}',
                      style: TextStyle(
                        color: readyChests > 0
                            ? const Color(0xFF3E2723)
                            : Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paints chapter skies, a starfield and the road connecting every level.
class _MapPainter extends CustomPainter {
  final List<Offset> centers;
  final int current;
  final double height;
  final double spacing;
  final double bottomPad;
  final Color accent;

  _MapPainter({
    required this.centers,
    required this.current,
    required this.height,
    required this.spacing,
    required this.bottomPad,
    required this.accent,
  });

  @override
  void paint(Canvas canvas, Size size) {
    // Chapter skies, blended into each other.
    final chapters = GameLevels.chapters;
    final chapterHeight = GameLevels.perChapter * spacing;
    for (var c = 0; c < chapters.length; c++) {
      final bottom =
          height - (c == 0 ? 0 : bottomPad - spacing / 2 + c * chapterHeight);
      final top = c == chapters.length - 1
          ? 0.0
          : height - (bottomPad - spacing / 2 + (c + 1) * chapterHeight);
      final rect = Rect.fromLTRB(0, top, size.width, bottom);
      final next = c + 1 < chapters.length
          ? chapters[c + 1].colors.first
          : chapters[c].colors.first;
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [chapters[c].colors.last, chapters[c].colors.first, next],
            stops: const [0, 0.75, 1],
          ).createShader(rect),
      );
    }

    // Starfield / ambient particles.
    final rnd = Random(42);
    final dot = Paint();
    for (var i = 0; i < (height / 14).round(); i++) {
      final p = Offset(
        rnd.nextDouble() * size.width,
        rnd.nextDouble() * height,
      );
      final r = rnd.nextDouble() * 1.8 + 0.4;
      dot.color = Colors.white.withValues(alpha: rnd.nextDouble() * 0.5 + 0.1);
      canvas.drawCircle(p, r, dot);
    }

    // Soft glowing blobs for depth.
    for (var i = 0; i < 12; i++) {
      final p = Offset(
        rnd.nextDouble() * size.width,
        rnd.nextDouble() * height,
      );
      canvas.drawCircle(
        p,
        60 + rnd.nextDouble() * 60,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.04)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 40),
      );
    }

    if (centers.length < 2) return;

    Path pathFor(List<Offset> pts) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (var i = 1; i < pts.length; i++) {
        final a = pts[i - 1];
        final b = pts[i];
        final midY = (a.dy + b.dy) / 2;
        path.cubicTo(a.dx, midY, b.dx, midY, b.dx, b.dy);
      }
      return path;
    }

    final full = pathFor(centers);
    // Road shadow, body and edge.
    canvas.drawPath(
      full.shift(const Offset(0, 6)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 30
        ..strokeCap = StrokeCap.round
        ..color = Colors.black.withValues(alpha: 0.3),
    );
    canvas.drawPath(
      full,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 30
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.16),
    );

    // Completed stretch glows in gold.
    final doneCount = current.clamp(1, centers.length);
    if (doneCount > 1) {
      final done = pathFor(centers.sublist(0, doneCount));
      canvas.drawPath(
        done,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 18
          ..strokeCap = StrokeCap.round
          ..color = const Color(0xFFFFC107).withValues(alpha: 0.35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawPath(
        done,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 10
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [const Color(0xFFFFE082), accent],
          ).createShader(Rect.fromLTWH(0, 0, size.width, height)),
      );
    }

    // Dashed center line on the remaining road.
    final dash = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    final rest = pathFor(centers.sublist(doneCount - 1));
    for (final metric in rest.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 22) {
        final seg = metric.extractPath(d, min(d + 10, metric.length));
        canvas.drawPath(seg, dash..style = PaintingStyle.stroke);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _MapPainter old) =>
      old.current != current ||
      old.centers.length != centers.length ||
      old.accent != accent;
}

class _LevelSheet extends StatefulWidget {
  final GameInfo game;
  final LevelSpec level;
  final int stars;
  final ValueChanged<Set<String>> onPlay;

  const _LevelSheet({
    required this.game,
    required this.level,
    required this.stars,
    required this.onPlay,
  });

  @override
  State<_LevelSheet> createState() => _LevelSheetState();
}

class _LevelSheetState extends State<_LevelSheet> {
  final Set<String> _selected = {};

  GameInfo get game => widget.game;
  LevelSpec get level => widget.level;
  int get stars => widget.stars;

  Future<void> _tapBooster(Booster booster) async {
    final provider = context.read<AppProvider>();
    final strings = AppStrings.of(context);
    if (provider.boosterCount(booster.id) > 0) {
      provider.sound.playTap();
      setState(() {
        if (!_selected.remove(booster.id)) _selected.add(booster.id);
      });
      return;
    }
    final ok = await provider.buyBooster(booster);
    if (!mounted) return;
    if (ok) {
      provider.sound.playCoin();
      setState(() => _selected.add(booster.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(strings.boughtBooster(booster.name(strings.isSpanish))),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 1),
        ),
      );
    } else {
      provider.sound.playError();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(strings.notEnoughCoins),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final provider = context.watch<AppProvider>();
    final boosters = Booster.forGame(game.id);
    final chapter = GameLevels
        .chapters[level.chapter.clamp(0, GameLevels.chapters.length - 1)];
    final native = GameLevels.nativeLevelGames.contains(game.id);
    final targets = native
        ? GameLevels.nativeTargets(game.id, level.number)
        : null;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: chapter.colors,
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.35),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: chapter.colors.last.withValues(alpha: 0.5),
                blurRadius: 30,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.white38,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(height: 16),
              if (level.isBoss)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFC107),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    strings.bossLevel.toUpperCase(),
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 11,
                      letterSpacing: 1.5,
                      color: Color(0xFF3E2723),
                    ),
                  ),
                ),
              Text(
                strings.levelNumber(level.number),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 32,
                ),
              ),
              Text(
                '${strings.gameName(game.id)} · ${strings.isSpanish ? chapter.nameEs : chapter.nameEn}',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
              ),
              const SizedBox(height: 16),
              StarRow(stars: stars, size: 46, raised: true, spacing: 4),
              const SizedBox(height: 18),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.22),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.flag_rounded,
                          color: Colors.white,
                          size: 18,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            native
                                ? strings.targetPoints(targets![0])
                                : strings.winToPass,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (game.id != 'tic_tac_toe') ...[
                      const SizedBox(height: 6),
                      Text(
                        native
                            ? strings.starsGoal(targets![1], targets[2])
                            : strings.starsGoal(
                                level.twoStarScore,
                                level.threeStarScore,
                              ),
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 13,
                        ),
                      ),
                    ],
                    if (!native) ...[
                      const SizedBox(height: 6),
                      Text(
                        strings.difficultyLabel(level.difficulty),
                        style: const TextStyle(
                          color: Color(0xFFFFE082),
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (boosters.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  strings.boosters,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (final b in boosters)
                      Expanded(
                        child: _BoosterChip(
                          booster: b,
                          count: provider.boosterCount(b.id),
                          selected: _selected.contains(b.id),
                          onTap: () => _tapBooster(b),
                        ),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const LivesPill(onDark: true),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      strings.lifeCostHint,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.75),
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: GlowButton(
                  label: strings.playLevel,
                  icon: Icons.play_arrow_rounded,
                  colors: const [Color(0xFF00E676), Color(0xFF00B0FF)],
                  fontSize: 20,
                  onTap: () => widget.onPlay(Set.of(_selected)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BoosterChip extends StatelessWidget {
  final Booster booster;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  const _BoosterChip({
    required this.booster,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return PressableScale(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.symmetric(horizontal: 5),
        padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
        decoration: BoxDecoration(
          color: selected
              ? booster.color.withValues(alpha: 0.35)
              : Colors.black.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? Colors.white
                : booster.color.withValues(alpha: 0.5),
            width: selected ? 2 : 1,
          ),
          boxShadow: selected
              ? [
                  BoxShadow(
                    color: booster.color.withValues(alpha: 0.6),
                    blurRadius: 14,
                  ),
                ]
              : null,
        ),
        child: Column(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Icon(booster.icon, color: booster.color, size: 30),
                Positioned(
                  right: -14,
                  top: -8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: count > 0
                          ? const Color(0xFF00C853)
                          : const Color(0xFFFFB300),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      count > 0 ? '$count' : '+',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ),
                if (selected)
                  const Positioned(
                    left: -10,
                    top: -8,
                    child: Icon(
                      Icons.check_circle_rounded,
                      color: Colors.white,
                      size: 16,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              booster.name(strings.isSpanish),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            ),
            Text(
              count > 0
                  ? booster.description(strings.isSpanish)
                  : '🪙 ${booster.price}',
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.75),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
