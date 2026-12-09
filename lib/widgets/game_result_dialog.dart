import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/sound_manager.dart';
import '../l10n/app_strings.dart';
import '../models/game_levels.dart';
import '../providers/app_provider.dart';
import 'lives.dart';
import 'premium.dart';

class GameResultDialog extends StatefulWidget {
  final bool won;
  final int score;
  final String? timeText;
  final String gameTitle;
  final VoidCallback onPlayAgain;
  final VoidCallback onGoHome;

  const GameResultDialog({
    super.key,
    required this.won,
    required this.score,
    this.timeText,
    required this.gameTitle,
    required this.onPlayAgain,
    required this.onGoHome,
  });

  @override
  State<GameResultDialog> createState() => _GameResultDialogState();
}

class _GameResultDialogState extends State<GameResultDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 650),
    );
    _scale = CurvedAnimation(parent: _anim, curve: Curves.elasticOut);
    _anim.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => _playIntro());
  }

  /// In a level, every retry costs a life (refunded if the level is passed).
  Future<void> _retry() async {
    final provider = context.read<AppProvider>();
    if (provider.activeLevel != null) {
      if (provider.lives <= 0) {
        final hasLife = await showLivesSheet(context);
        if (!hasLife || !mounted) return;
      }
      provider.consumeLife();
    }
    widget.onPlayAgain();
  }

  final List<Timer> _timers = [];

  /// Stars ding one by one (synced with their Lottie pop), then the fanfare.
  void _playIntro() {
    if (!mounted) return;
    final provider = context.read<AppProvider>();
    final sound = provider.sound;
    final active = provider.activeLevel;
    final outcome = provider.lastLevelOutcome;
    final inLevel =
        active != null &&
        outcome != null &&
        outcome.level.number == active.number &&
        outcome.level.gameId == active.gameId;
    final success = inLevel ? outcome.passed : widget.won;
    if (!success) {
      sound.play(Sfx.gameOver);
      return;
    }
    if (!inLevel) {
      sound.play(Sfx.fanfare);
      return;
    }
    for (var i = 0; i < outcome.stars; i++) {
      _timers.add(
        Timer(
          Duration(milliseconds: 370 + i * 320),
          () => sound.playStar(i + 1),
        ),
      );
    }
    _timers.add(
      Timer(
        Duration(milliseconds: 420 + outcome.stars * 320),
        () => sound.play(Sfx.fanfare),
      ),
    );
  }

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final provider = context.watch<AppProvider>();
    final active = provider.activeLevel;
    final outcome = provider.lastLevelOutcome;
    final LevelOutcome? levelOutcome =
        (active != null &&
            outcome != null &&
            outcome.level.number == active.number &&
            outcome.level.gameId == active.gameId)
        ? outcome
        : null;
    final inLevel = levelOutcome != null;
    final success = inLevel ? levelOutcome.passed : widget.won;
    final hasNext =
        inLevel &&
        levelOutcome.passed &&
        levelOutcome.level.number < GameLevels.levelsPerGame;

    final colors = success
        ? const [Color(0xFF7C4DFF), Color(0xFFFF4081)]
        : const [Color(0xFF37474F), Color(0xFF546E7A)];

    return Stack(
      alignment: Alignment.center,
      children: [
        if (success)
          const Positioned.fill(
            child: LottieFx('confetti', repeat: false, fit: BoxFit.cover),
          ),
        Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.symmetric(horizontal: 28),
          child: ScaleTransition(
            scale: _scale,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.topCenter,
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 56),
                  padding: const EdgeInsets.fromLTRB(22, 70, 22, 22),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Theme.of(context).cardColor,
                        Theme.of(context).cardColor.withValues(alpha: 0.96),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(30),
                    border: Border.all(
                      color: colors.first.withValues(alpha: 0.5),
                      width: 2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: colors.first.withValues(alpha: 0.45),
                        blurRadius: 40,
                        offset: const Offset(0, 16),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (inLevel)
                        Text(
                          strings
                              .levelNumber(levelOutcome.level.number)
                              .toUpperCase(),
                          style: TextStyle(
                            letterSpacing: 2,
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: colors.first,
                          ),
                        ),
                      const SizedBox(height: 4),
                      Text(
                        inLevel
                            ? (success
                                  ? strings.levelCleared
                                  : strings.levelFailed)
                            : (success
                                  ? strings.congratulations
                                  : strings.keepTrying),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        success
                            ? strings.completedGame(widget.gameTitle)
                            : strings.dontGiveUp,
                        style: Theme.of(context).textTheme.bodyMedium,
                        textAlign: TextAlign.center,
                      ),
                      if (inLevel) ...[
                        const SizedBox(height: 16),
                        _AnimatedStars(stars: levelOutcome.stars),
                        if (levelOutcome.newBest && levelOutcome.stars > 0)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              strings.newRecordStars,
                              style: const TextStyle(
                                color: Color(0xFFFFA000),
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                      const SizedBox(height: 18),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _StatChip(
                            label: strings.points,
                            value: '${widget.score}',
                            icon: Icons.star_rounded,
                            color: AppTheme.warning,
                          ),
                          if (widget.timeText != null) ...[
                            const SizedBox(width: 12),
                            _StatChip(
                              label: strings.time,
                              value: widget.timeText!,
                              icon: Icons.timer_rounded,
                              color: AppTheme.primaryLight,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 22),
                      if (hasNext) ...[
                        SizedBox(
                          width: double.infinity,
                          child: GlowButton(
                            label: strings.goNextLevel,
                            icon: Icons.play_arrow_rounded,
                            colors: colors,
                            onTap: () {
                              context.read<AppProvider>().requestNextLevel();
                              widget.onGoHome();
                            },
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Row(
                        children: [
                          Expanded(
                            child: _SoftButton(
                              icon: inLevel
                                  ? Icons.map_rounded
                                  : Icons.home_rounded,
                              label: inLevel ? strings.levelPath : strings.home,
                              onTap: widget.onGoHome,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: hasNext
                                ? _SoftButton(
                                    icon: Icons.replay_rounded,
                                    label: strings.retry,
                                    onTap: _retry,
                                  )
                                : GlowButton(
                                    label: inLevel
                                        ? strings.retry
                                        : strings.play,
                                    icon: Icons.replay_rounded,
                                    colors: colors,
                                    fontSize: 15,
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    onTap: _retry,
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                // Hero badge overlapping the top edge.
                SizedBox(
                  width: 120,
                  height: 120,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 96,
                        height: 96,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: colors),
                          border: Border.all(color: Colors.white, width: 4),
                          boxShadow: [
                            BoxShadow(
                              color: colors.first.withValues(alpha: 0.6),
                              blurRadius: 24,
                            ),
                          ],
                        ),
                        child: success
                            ? const Padding(
                                padding: EdgeInsets.all(6),
                                child: LottieFx('trophy', repeat: false),
                              )
                            : const Icon(
                                Icons.replay_rounded,
                                color: Colors.white,
                                size: 44,
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _AnimatedStars extends StatelessWidget {
  final int stars;

  const _AnimatedStars({required this.stars});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(3, (i) {
        final earned = i < stars;
        final size = i == 1 ? 74.0 : 58.0;
        return Padding(
          padding: EdgeInsets.only(bottom: i == 1 ? 12 : 0),
          child: SizedBox(
            width: size,
            height: size,
            child: earned
                ? FutureBuilder<void>(
                    future: Future.delayed(
                      Duration(milliseconds: 250 + i * 320),
                    ),
                    builder: (context, snap) =>
                        snap.connectionState == ConnectionState.done
                        ? const LottieFx('star_pop', repeat: false)
                        : Icon(
                            Icons.star_rounded,
                            size: size * 0.8,
                            color: Colors.grey.withValues(alpha: 0.3),
                          ),
                  )
                : Icon(
                    Icons.star_rounded,
                    size: size * 0.8,
                    color: Colors.grey.withValues(alpha: 0.3),
                  ),
          ),
        );
      }),
    );
  }
}

class _SoftButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _SoftButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    return PressableScale(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 18),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: color, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _StatChip({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 17,
              color: color,
            ),
          ),
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              color: color.withValues(alpha: 0.75),
            ),
          ),
        ],
      ),
    );
  }
}
