import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_strings.dart';
import '../providers/app_provider.dart';
import 'premium.dart';

String _mmss(Duration d) {
  final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
  final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
  return d.inHours > 0 ? '${d.inHours}:$m:$s' : '$m:$s';
}

/// Rebuilds every second so regen countdowns stay live.
class _Ticking extends StatefulWidget {
  final WidgetBuilder builder;
  const _Ticking({required this.builder});

  @override
  State<_Ticking> createState() => _TickingState();
}

class _TickingState extends State<_Ticking> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// Heart + count + countdown to the next life. Tapping opens the refill sheet.
class LivesPill extends StatelessWidget {
  final bool onDark;

  const LivesPill({super.key, this.onDark = false});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return _Ticking(
      builder: (context) {
        final provider = context.watch<AppProvider>();
        final lives = provider.lives;
        final next = provider.nextLifeIn;
        const heart = Color(0xFFFF1744);
        final textColor = onDark ? Colors.white : heart;
        return PressableScale(
          onTap: () => showLivesSheet(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: heart.withValues(alpha: onDark ? 0.3 : 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: heart.withValues(alpha: 0.5)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.favorite_rounded, color: heart, size: 16),
                const SizedBox(width: 4),
                Text(
                  '$lives',
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w900,
                    fontSize: 13,
                  ),
                ),
                if (next != null) ...[
                  const SizedBox(width: 6),
                  Text(
                    _mmss(next),
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ] else ...[
                  const SizedBox(width: 4),
                  Text(
                    strings.livesFull,
                    style: TextStyle(
                      color: textColor.withValues(alpha: 0.85),
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Shows lives status with a coin refill. Resolves to true when the player
/// has at least one life afterwards.
Future<bool> showLivesSheet(BuildContext context) async {
  await showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    builder: (_) => const _LivesSheet(),
  );
  if (!context.mounted) return false;
  return context.read<AppProvider>().lives > 0;
}

class _LivesSheet extends StatelessWidget {
  const _LivesSheet();

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: _Ticking(
          builder: (context) {
            final provider = context.watch<AppProvider>();
            final lives = provider.lives;
            final next = provider.nextLifeIn;
            final full = lives >= AppProvider.maxLives;
            return Container(
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF4A0D1F), Color(0xFFC2185B)],
                ),
                borderRadius: BorderRadius.circular(30),
                border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    lives == 0 ? strings.outOfLives : strings.livesTitle,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 26,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(AppProvider.maxLives, (i) {
                      final on = i < lives;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: AnimatedScale(
                          scale: on ? 1 : 0.8,
                          duration: const Duration(milliseconds: 300),
                          child: Icon(
                            Icons.favorite_rounded,
                            size: 40,
                            color: on
                                ? const Color(0xFFFF5252)
                                : Colors.black.withValues(alpha: 0.3),
                            shadows: on
                                ? const [
                                    Shadow(
                                      color: Color(0xFFFF1744),
                                      blurRadius: 14,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    full
                        ? strings.livesFullLong
                        : strings.nextLifeIn(_mmss(next ?? Duration.zero)),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.9),
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (!full)
                    SizedBox(
                      width: double.infinity,
                      child: GlowButton(
                        label: strings.refillLives(AppProvider.refillPrice),
                        icon: Icons.monetization_on_rounded,
                        colors: const [Color(0xFFFFB300), Color(0xFFFF6D00)],
                        onTap: () async {
                          final ok = await provider.refillLives();
                          if (!context.mounted) return;
                          if (ok) {
                            provider.sound.playCoin();
                            Navigator.pop(context);
                          } else {
                            provider.sound.playError();
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(strings.notEnoughCoins),
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      strings.close,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Lives as a stat column (icon, value, countdown) for dark cards.
class LivesStat extends StatelessWidget {
  const LivesStat({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return _Ticking(
      builder: (context) {
        final provider = context.watch<AppProvider>();
        final next = provider.nextLifeIn;
        return PressableScale(
          onTap: () => showLivesSheet(context),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.favorite_rounded,
                color: Color(0xFFFF5470),
                size: 20,
              ),
              const SizedBox(height: 4),
              Text(
                '${provider.lives}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                ),
              ),
              Text(
                next == null ? strings.livesTitle : _mmss(next),
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.6),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
