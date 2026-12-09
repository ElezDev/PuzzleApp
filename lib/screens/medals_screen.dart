import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_theme.dart';
import '../l10n/app_strings.dart';
import '../models/leaderboard_entry.dart';
import '../models/medal.dart';
import '../models/shop_item.dart';
import '../providers/app_provider.dart';
import 'auth_screen.dart';

class MedalsScreen extends StatefulWidget {
  const MedalsScreen({super.key});

  @override
  State<MedalsScreen> createState() => _MedalsScreenState();
}

class _MedalsScreenState extends State<MedalsScreen> {
  List<LeaderboardEntry> _ranking = const [];
  bool _loadingRank = false;
  bool _rankFailed = false;

  @override
  void initState() {
    super.initState();
    _loadRanking();
  }

  Future<void> _loadRanking() async {
    final provider = context.read<AppProvider>();
    if (!provider.cloudEnabled || !provider.isSignedIn) {
      setState(() {
        _ranking = const [];
        _rankFailed = false;
        _loadingRank = false;
      });
      return;
    }
    setState(() {
      _loadingRank = true;
      _rankFailed = false;
    });
    try {
      final rows = await provider.loadLeaderboard();
      if (!mounted) return;
      setState(() {
        _ranking = rows;
        _loadingRank = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingRank = false;
        _rankFailed = true;
      });
    }
  }

  Future<void> _refresh() async {
    await context.read<AppProvider>().refreshCloud();
    await _loadRanking();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);
    final progress = provider.medalProgress;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.medals),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _MetalCount(
                      label: strings.gold,
                      value: provider.medalCount(MedalMetal.gold),
                      color: const Color(0xFFE0A100),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetalCount(
                      label: strings.silver,
                      value: provider.medalCount(MedalMetal.silver),
                      color: const Color(0xFF8D9AAB),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _MetalCount(
                      label: strings.bronze,
                      value: provider.medalCount(MedalMetal.bronze),
                      color: const Color(0xFFCD7F32),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Text(strings.yourMedals, style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: MedalCatalog.all.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.15,
                ),
                itemBuilder: (context, index) {
                  final medal = MedalCatalog.all[index];
                  return _MedalCard(
                    medal: medal,
                    earned: medal.isEarned(progress),
                    title: strings.medalTitle(medal.id),
                    how: strings.medalHow(medal.id),
                  );
                },
              ),
              const SizedBox(height: 24),
              Text(strings.ranking, style: theme.textTheme.titleMedium),
              const SizedBox(height: 12),
              _RankingSection(
                provider: provider,
                ranking: _ranking,
                loading: _loadingRank,
                failed: _rankFailed,
                onRetry: _loadRanking,
                onSignIn: () async {
                  await Navigator.of(
                    context,
                  ).push(MaterialPageRoute(builder: (_) => const AuthScreen()));
                  if (mounted) await _loadRanking();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetalCount extends StatelessWidget {
  final String label;
  final int value;
  final Color color;

  const _MetalCount({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(Icons.workspace_premium_rounded, color: color, size: 22),
          const SizedBox(height: 4),
          Text(
            '$value',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 20,
              color: theme.textTheme.headlineSmall?.color,
            ),
          ),
          Text(label, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _MedalCard extends StatelessWidget {
  final MedalDef medal;
  final bool earned;
  final String title;
  final String how;

  const _MedalCard({
    required this.medal,
    required this.earned,
    required this.title,
    required this.how,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = earned ? medal.color : theme.disabledColor;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            earned ? medal.icon : Icons.lock_rounded,
            color: color,
            size: 26,
          ),
          const Spacer(),
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: earned
                  ? theme.textTheme.headlineSmall?.color
                  : theme.disabledColor,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            how,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _RankingSection extends StatelessWidget {
  final AppProvider provider;
  final List<LeaderboardEntry> ranking;
  final bool loading;
  final bool failed;
  final VoidCallback onRetry;
  final VoidCallback onSignIn;

  const _RankingSection({
    required this.provider,
    required this.ranking,
    required this.loading,
    required this.failed,
    required this.onRetry,
    required this.onSignIn,
  });

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);

    if (!provider.cloudEnabled) {
      return _Note(text: strings.cloudRankingHint);
    }
    if (!provider.isSignedIn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Note(text: strings.signInToRank),
          const SizedBox(height: 12),
          ElevatedButton(onPressed: onSignIn, child: Text(strings.signIn)),
        ],
      );
    }
    if (loading && ranking.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (failed && ranking.isEmpty) {
      return Column(
        children: [
          _Note(text: strings.couldNotLoadRanking),
          TextButton(onPressed: onRetry, child: Text(strings.retry)),
        ],
      );
    }
    if (ranking.isEmpty) {
      return _Note(text: strings.rankingEmpty);
    }

    return Column(
      children: [
        for (var i = 0; i < ranking.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _RankTile(
            place: i + 1,
            entry: ranking[i],
            mine: ranking[i].id == provider.userId,
          ),
        ],
      ],
    );
  }
}

class _Note extends StatelessWidget {
  final String text;

  const _Note({required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Text(text, style: theme.textTheme.bodyMedium),
    );
  }
}

class _RankTile extends StatelessWidget {
  final int place;
  final LeaderboardEntry entry;
  final bool mine;

  const _RankTile({
    required this.place,
    required this.entry,
    required this.mine,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final strings = AppStrings.of(context);
    final avatar = ShopItem.byId(entry.avatarId);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: theme.cardColor,
        borderRadius: BorderRadius.circular(16),
        border: mine
            ? Border.all(color: AppTheme.primaryLight.withValues(alpha: 0.7))
            : null,
      ),
      child: Row(
        children: [
          SizedBox(
            width: 28,
            child: Text(
              '$place',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          CircleAvatar(
            radius: 16,
            backgroundColor: avatar.color,
            child: Icon(avatar.icon, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.username,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${strings.levelShort(entry.level)} · ${entry.totalXp} XP',
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ),
          ),
          _CountDot(value: entry.gold, color: const Color(0xFFE0A100)),
          _CountDot(value: entry.silver, color: const Color(0xFF8D9AAB)),
          _CountDot(value: entry.bronze, color: const Color(0xFFCD7F32)),
        ],
      ),
    );
  }
}

class _CountDot extends StatelessWidget {
  final int value;
  final Color color;

  const _CountDot({required this.value, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Column(
        children: [
          Icon(Icons.circle, size: 8, color: color),
          Text(
            '$value',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}
