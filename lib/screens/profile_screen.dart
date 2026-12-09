import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/medal.dart';
import '../providers/app_provider.dart';
import '../core/app_theme.dart';
import '../l10n/app_strings.dart';
import 'auth_screen.dart';
import 'medals_screen.dart';
import 'shop_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);
    final avatar = provider.equippedAvatar;

    return SafeArea(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 8),
            // Avatar
            Container(
              width: 90,
              height: 90,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [avatar.color, avatar.gradientEnd],
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: avatar.color.withValues(alpha: 0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                child: Icon(avatar.icon, color: Colors.white, size: 44),
              ),
            ),
            const SizedBox(height: 14),
            GestureDetector(
              onTap: () => _editUsername(context, provider),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(provider.username, style: theme.textTheme.headlineSmall),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.edit_rounded,
                    size: 18,
                    color: theme.colorScheme.primary,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${strings.profileLevelLabel} ${provider.level}',
              style: theme.textTheme.bodyMedium,
            ),
            if (provider.cloudEnabled && provider.isSignedIn) ...[
              const SizedBox(height: 2),
              Text(
                provider.accountEmail ?? '',
                style: theme.textTheme.bodySmall,
              ),
            ],
            if (provider.cloudEnabled && !provider.isSignedIn) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const AuthScreen())),
                icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                label: Text(strings.saveProgressTitle),
              ),
            ],

            const SizedBox(height: 24),

            // XP Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.primaryLight, AppTheme.primaryDark],
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  Text(
                    strings.totalExperience,
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${provider.totalXp} XP',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: provider.levelProgress,
                      minHeight: 8,
                      backgroundColor: Colors.white.withValues(alpha: 0.2),
                      valueColor: const AlwaysStoppedAnimation(Colors.white),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    strings.nextLevel(provider.level + 1),
                    style: const TextStyle(color: Colors.white60, fontSize: 12),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Stats grid
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.sports_esports_rounded,
                    value: '${provider.gamesPlayed}',
                    label: strings.matchesPlayed,
                    color: AppTheme.primaryLight,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    icon: Icons.emoji_events_rounded,
                    value: '${provider.gamesWon}',
                    label: strings.victories,
                    color: AppTheme.success,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.local_fire_department_rounded,
                    value: '${provider.currentStreak}',
                    label: strings.currentStreak,
                    color: AppTheme.warning,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _StatCard(
                    icon: Icons.star_rounded,
                    value: '${provider.bestStreak}',
                    label: strings.bestStreak,
                    color: AppTheme.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _StatCard(
              icon: Icons.percent_rounded,
              value: provider.gamesPlayed > 0
                  ? '${((provider.gamesWon / provider.gamesPlayed) * 100).toStringAsFixed(1)}%'
                  : '0%',
              label: strings.winRate,
              color: AppTheme.primaryLight,
            ),
            const SizedBox(height: 12),
            _MedalsEntry(
              gold: provider.medalCount(MedalMetal.gold),
              silver: provider.medalCount(MedalMetal.silver),
              bronze: provider.medalCount(MedalMetal.bronze),
              onOpen: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const MedalsScreen())),
            ),
            const SizedBox(height: 12),
            _CoinsCard(
              coins: provider.coins,
              onOpenShop: () => Navigator.of(
                context,
              ).push(MaterialPageRoute(builder: (_) => const ShopScreen())),
            ),
          ],
        ),
      ),
    );
  }

  void _editUsername(BuildContext context, AppProvider provider) {
    final strings = AppStrings.of(context);
    final controller = TextEditingController(text: provider.username);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(strings.changeName),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 20,
          decoration: InputDecoration(
            hintText: strings.yourName,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(strings.cancel),
          ),
          ElevatedButton(
            onPressed: () {
              final name = controller.text.trim();
              if (name.isNotEmpty) {
                provider.updateUsername(name);
              }
              Navigator.pop(ctx);
            },
            child: Text(strings.save),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;

  const _StatCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                    color: theme.textTheme.headlineSmall?.color,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MedalsEntry extends StatelessWidget {
  final int gold;
  final int silver;
  final int bronze;
  final VoidCallback onOpen;

  const _MedalsEntry({
    required this.gold,
    required this.silver,
    required this.bronze,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);
    return Material(
      color: theme.cardColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0A100).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.emoji_events_rounded,
                  color: Color(0xFFE0A100),
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.medals,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                        color: theme.textTheme.headlineSmall?.color,
                      ),
                    ),
                    Text(
                      '${strings.gold} $gold · ${strings.silver} $silver · ${strings.bronze} $bronze',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CoinsCard extends StatelessWidget {
  final int coins;
  final VoidCallback onOpenShop;

  const _CoinsCard({required this.coins, required this.onOpenShop});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppTheme.warning.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.monetization_on_rounded,
              color: AppTheme.warning,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$coins',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                    color: theme.textTheme.headlineSmall?.color,
                  ),
                ),
                Text(strings.coins, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          ElevatedButton.icon(
            onPressed: onOpenShop,
            icon: const Icon(Icons.storefront_rounded, size: 18),
            label: Text(strings.shop),
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
