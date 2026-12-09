import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/sound_manager.dart';
import '../l10n/app_strings.dart';
import '../models/booster.dart';
import '../models/game_info.dart';
import '../models/game_levels.dart';
import '../providers/app_provider.dart';
import 'premium.dart';

/// Star chests of one chapter: three tiers unlocked at 20/40/60 stars.
Future<void> showChestSheet(BuildContext context, GameInfo game, int chapter) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (_) => _ChestSheet(game: game, chapter: chapter),
  );
}

class _ChestSheet extends StatelessWidget {
  final GameInfo game;
  final int chapter;

  const _ChestSheet({required this.game, required this.chapter});

  Future<void> _open(BuildContext context, int tier) async {
    final provider = context.read<AppProvider>();
    final boosters = await provider.claimChest(game.id, chapter, tier);
    if (boosters == null || !context.mounted) return;
    provider.sound.play(Sfx.chestOpen);
    await showDialog(
      context: context,
      builder: (_) => _ChestOpenedDialog(
        coins: StarChest.coinRewards[tier],
        boosters: boosters,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final provider = context.watch<AppProvider>();
    final info = GameLevels.chapters[chapter];
    final stars = provider.chapterStars(game.id, chapter);
    const maxStars = GameLevels.perChapter * 3;
    final hasBoosters = Booster.forGame(game.id).isNotEmpty;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: info.colors,
            ),
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                strings.chestTitle,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 24,
                ),
              ),
              Text(
                '${strings.chapterLabel(chapter + 1)} · ${strings.isSpanish ? info.nameEs : info.nameEn}',
                style: TextStyle(color: Colors.white.withValues(alpha: 0.8)),
              ),
              const SizedBox(height: 16),
              // Progress bar with the three chest markers.
              LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth;
                  return SizedBox(
                    height: 44,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.centerLeft,
                      children: [
                        Container(
                          height: 12,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.3),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 500),
                          width: w * (stars / maxStars).clamp(0.0, 1.0),
                          height: 12,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFFE082), Color(0xFFFFA000)],
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        for (var t = 0; t < 3; t++)
                          Positioned(
                            left:
                                w * StarChest.starThresholds[t] / maxStars - 18,
                            child: Icon(
                              provider.chestClaimed(game.id, chapter, t)
                                  ? Icons.inventory_2_outlined
                                  : Icons.inventory_2_rounded,
                              size: 34,
                              color: stars >= StarChest.starThresholds[t]
                                  ? const Color(0xFFFFD54F)
                                  : Colors.white.withValues(alpha: 0.4),
                              shadows: const [
                                Shadow(color: Colors.black54, blurRadius: 6),
                              ],
                            ),
                          ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 6),
              Text(
                strings.chapterStarsProgress(stars, maxStars),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              for (var t = 0; t < 3; t++)
                _TierRow(
                  tier: t,
                  stars: stars,
                  claimed: provider.chestClaimed(game.id, chapter, t),
                  boosterCount: hasBoosters ? StarChest.boosterRewards[t] : 0,
                  onOpen: () => _open(context, t),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TierRow extends StatelessWidget {
  final int tier;
  final int stars;
  final bool claimed;
  final int boosterCount;
  final VoidCallback onOpen;

  const _TierRow({
    required this.tier,
    required this.stars,
    required this.claimed,
    required this.boosterCount,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final need = StarChest.starThresholds[tier];
    final ready = !claimed && stars >= need;
    const tierColors = [
      [Color(0xFFBCAAA4), Color(0xFF6D4C41)],
      [Color(0xFFE0E0E0), Color(0xFF78909C)],
      [Color(0xFFFFE082), Color(0xFFFF8F00)],
    ];

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: ready ? 0.15 : 0.25),
        borderRadius: BorderRadius.circular(18),
        border: ready
            ? Border.all(color: const Color(0xFFFFD54F), width: 2)
            : null,
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: tierColors[tier]),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              claimed ? Icons.inventory_2_outlined : Icons.inventory_2_rounded,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  strings.starsNeeded(need),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    const Icon(
                      Icons.monetization_on_rounded,
                      color: Color(0xFFFFD54F),
                      size: 15,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      strings.coinsReward(StarChest.coinRewards[tier]),
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (boosterCount > 0) ...[
                      const SizedBox(width: 10),
                      const Icon(
                        Icons.rocket_launch_rounded,
                        color: Color(0xFF80D8FF),
                        size: 15,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        'x$boosterCount',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (claimed)
            Text(
              strings.claimed,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.6),
                fontWeight: FontWeight.w700,
              ),
            )
          else if (ready)
            GlowButton(
              label: strings.claim,
              colors: const [Color(0xFFFFB300), Color(0xFFFF6D00)],
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              fontSize: 14,
              onTap: onOpen,
            )
          else
            Icon(
              Icons.lock_rounded,
              color: Colors.white.withValues(alpha: 0.5),
            ),
        ],
      ),
    );
  }
}

class _ChestOpenedDialog extends StatelessWidget {
  final int coins;
  final List<Booster> boosters;

  const _ChestOpenedDialog({required this.coins, required this.boosters});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF3D2C8D), Color(0xFF0A0A23)],
          ),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: const Color(0xFFFFD54F), width: 2),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFFD54F).withValues(alpha: 0.35),
              blurRadius: 40,
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LottieFx('chest', size: 200, repeat: false),
            Text(
              strings.chestOpened,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 24,
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                _RewardChip(
                  icon: Icons.monetization_on_rounded,
                  color: const Color(0xFFFFD54F),
                  label: '+$coins',
                ),
                for (final b in boosters)
                  _RewardChip(
                    icon: b.icon,
                    color: b.color,
                    label: b.name(strings.isSpanish),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: GlowButton(
                label: strings.awesome,
                onTap: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RewardChip extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;

  const _RewardChip({
    required this.icon,
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.6)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
