import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import '../core/database_helper.dart';
import '../core/sound_manager.dart';
import '../models/shop_item.dart';
import '../models/app_background.dart';
import '../models/game_info.dart';
import '../models/booster.dart';
import '../models/game_levels.dart';
import '../models/game_record.dart';
import '../models/leaderboard_entry.dart';
import '../models/medal.dart';
import '../services/cloud_sync.dart';

class AppProvider extends ChangeNotifier {
  static const String globalBackgroundSlot = 'global';

  static final GlobalKey<ScaffoldMessengerState> messengerKey =
      GlobalKey<ScaffoldMessengerState>();

  final DatabaseHelper _db = DatabaseHelper();
  final CloudSync _sync = CloudSync(DatabaseHelper());
  final SoundManager _sound = SoundManager();
  final Random _ids = Random();

  bool _isDarkMode = false;
  bool _soundEnabled = true;
  bool _musicEnabled = false;
  bool _hapticEnabled = true;
  String _languageCode = 'system';
  Map<String, dynamic> _profile = {};
  List<String> _purchases = [];
  String _equippedAvatar = ShopItem.defaultAvatar.id;
  final Map<String, String> _backgrounds = {};
  Map<String, GameRecord> _records = {};
  int _dailyCompleted = 0;
  String? _dailyGameId;
  String? _dailyDate;
  bool _isLoaded = false;

  /// Stars earned per level, per game: {gameId: [stars for level 1, 2, ...]}.
  final Map<String, List<int>> _levelStars = {};
  LevelSpec? _activeLevel;
  LevelOutcome? _lastLevelOutcome;
  LevelSpec? _pendingNextLevel;

  // Lives: one is charged when a level starts and refunded when it's passed.
  static const int maxLives = 5;
  static const Duration lifeRegen = Duration(minutes: 20);
  static const int refillPrice = 60;
  int _lives = maxLives;
  int _livesStamp = 0; // ms epoch the current regen countdown started
  bool _attemptCharged = false;

  final Map<String, int> _boosters = {};
  final Set<String> _claimedChests = {};

  bool get isDarkMode => _isDarkMode;
  bool get soundEnabled => _soundEnabled;
  bool get musicEnabled => _musicEnabled;
  bool get hapticEnabled => _hapticEnabled;
  String get languageCode => _languageCode;
  Locale? get locale =>
      _languageCode == 'system' ? null : Locale(_languageCode);
  Map<String, dynamic> get profile => _profile;
  bool get isLoaded => _isLoaded;
  DatabaseHelper get db => _db;
  SoundManager get sound => _sound;
  List<String> get purchases => List.unmodifiable(_purchases);

  int get level => (_profile['level'] as int?) ?? 1;
  int get totalXp => (_profile['total_xp'] as int?) ?? 0;
  int get coins => (_profile['coins'] as int?) ?? 0;
  int get gamesPlayed => (_profile['games_played'] as int?) ?? 0;
  int get gamesWon => (_profile['games_won'] as int?) ?? 0;
  int get currentStreak => (_profile['current_streak'] as int?) ?? 0;
  int get bestStreak => (_profile['best_streak'] as int?) ?? 0;
  String get username => (_profile['username'] as String?) ?? 'Jugador';
  bool get cloudEnabled => _sync.isReady;
  bool get isSignedIn => _sync.isSignedIn;
  String? get accountEmail => _sync.email;
  String? get userId => _sync.userId;

  MedalProgress get medalProgress => MedalProgress(
    wins: gamesWon,
    bestStreak: bestStreak,
    level: level,
    dailyCompleted: _dailyCompleted,
    distinctWins: _records.values.where((record) => record.wins > 0).length,
  );

  int medalCount(MedalMetal metal) => MedalCatalog.earned(
    medalProgress,
  ).where((medal) => medal.metal == metal).length;

  GameRecord? recordFor(String gameId) => _records[gameId];

  // ── Level path ──

  LevelSpec? get activeLevel => _activeLevel;
  LevelOutcome? get lastLevelOutcome => _lastLevelOutcome;

  List<int> _starsList(String gameId) =>
      _levelStars.putIfAbsent(gameId, () => <int>[]);

  /// Stars earned on [level] (0 when never passed).
  int starsFor(String gameId, int level) {
    final list = _levelStars[gameId];
    if (list == null || level < 1 || level > list.length) return 0;
    return list[level - 1];
  }

  /// Highest level the player may enter (first not-yet-passed level).
  int unlockedLevel(String gameId) {
    final list = _levelStars[gameId] ?? const <int>[];
    var passed = 0;
    while (passed < list.length && list[passed] > 0) {
      passed++;
    }
    return min(passed + 1, GameLevels.levelsPerGame);
  }

  int levelsCompleted(String gameId) =>
      (_levelStars[gameId] ?? const <int>[]).where((s) => s > 0).length;

  int totalStars(String gameId) =>
      (_levelStars[gameId] ?? const <int>[]).fold(0, (a, b) => a + b);

  int get allStars =>
      _levelStars.values.fold(0, (sum, l) => sum + l.fold(0, (a, b) => a + b));

  /// Marks [level] as the one being played so the next [recordGame] for that
  /// game (at the level's difficulty) is scored against the level.
  void startLevel(LevelSpec level) {
    _activeLevel = level;
    _attemptCharged = false;
    _lastLevelOutcome = null;
  }

  void endLevelSession() {
    _activeLevel = null;
  }

  /// Asks the level map to open [level] once the game screen closes.
  void requestNextLevel() {
    final outcome = _lastLevelOutcome;
    if (outcome == null || !outcome.passed) return;
    final next = outcome.level.number + 1;
    if (next > GameLevels.levelsPerGame) return;
    _pendingNextLevel = LevelSpec(outcome.level.gameId, next);
  }

  LevelSpec? consumeNextLevelRequest() {
    final next = _pendingNextLevel;
    _pendingNextLevel = null;
    return next;
  }

  // ── Lives ──

  int get _nowMs => DateTime.now().millisecondsSinceEpoch;

  void _regenLives() {
    if (_lives >= maxLives) return;
    final elapsed = _nowMs - _livesStamp;
    final gained = elapsed ~/ lifeRegen.inMilliseconds;
    if (gained <= 0) return;
    _lives = min(maxLives, _lives + gained);
    _livesStamp += gained * lifeRegen.inMilliseconds;
    if (_lives >= maxLives) _livesStamp = _nowMs;
    unawaited(_saveLives());
  }

  int get lives {
    _regenLives();
    return _lives;
  }

  /// Time until the next life, or null when lives are full.
  Duration? get nextLifeIn {
    _regenLives();
    if (_lives >= maxLives) return null;
    final left = lifeRegen.inMilliseconds - (_nowMs - _livesStamp);
    return Duration(milliseconds: max(0, left));
  }

  /// Charges one life for a level attempt. False when none are left.
  bool consumeLife() {
    _regenLives();
    if (_lives <= 0) return false;
    if (_lives >= maxLives) _livesStamp = _nowMs;
    _lives--;
    _attemptCharged = true;
    unawaited(_saveLives());
    notifyListeners();
    return true;
  }

  void _refundLife() {
    _lives = min(maxLives, _lives + 1);
    unawaited(_saveLives());
  }

  Future<bool> refillLives() async {
    _regenLives();
    if (_lives >= maxLives) return true;
    if (!await _spendCoins(refillPrice, 'lives:refill')) return false;
    _lives = maxLives;
    _livesStamp = _nowMs;
    await _saveLives();
    notifyListeners();
    return true;
  }

  Future<void> _saveLives() async {
    await _db.setSetting('lives_count', '$_lives');
    await _db.setSetting('lives_stamp', '$_livesStamp');
  }

  // ── Boosters ──

  int boosterCount(String id) => _boosters[id] ?? 0;

  Future<bool> buyBooster(Booster booster) async {
    final paid = await _spendCoins(booster.price, 'booster:${booster.id}');
    if (!paid) return false;
    _boosters[booster.id] = boosterCount(booster.id) + 1;
    await _saveBoosters();
    notifyListeners();
    return true;
  }

  /// Takes the chosen boosters out of the inventory for one level run.
  Set<String> useBoosters(Set<String> ids) {
    final used = <String>{};
    for (final id in ids) {
      final count = boosterCount(id);
      if (count <= 0) continue;
      _boosters[id] = count - 1;
      used.add(id);
    }
    if (used.isNotEmpty) {
      unawaited(_saveBoosters());
      notifyListeners();
    }
    return used;
  }

  Future<void> _saveBoosters() =>
      _db.setSetting('boosters', jsonEncode(_boosters));

  // ── Star chests ──

  int chapterStars(String gameId, int chapter) {
    final first = chapter * GameLevels.perChapter + 1;
    var total = 0;
    for (var n = first; n < first + GameLevels.perChapter; n++) {
      total += starsFor(gameId, n);
    }
    return total;
  }

  bool chestClaimed(String gameId, int chapter, int tier) =>
      _claimedChests.contains(StarChest.id(gameId, chapter, tier));

  bool chestReady(String gameId, int chapter, int tier) =>
      !chestClaimed(gameId, chapter, tier) &&
      chapterStars(gameId, chapter) >= StarChest.starThresholds[tier];

  int readyChests(String gameId, int chapter) =>
      [0, 1, 2].where((tier) => chestReady(gameId, chapter, tier)).length;

  /// Opens a chest. Returns the boosters granted (coins are fixed per tier),
  /// or null when the chest isn't ready.
  Future<List<Booster>?> claimChest(
    String gameId,
    int chapter,
    int tier,
  ) async {
    if (!chestReady(gameId, chapter, tier)) return null;
    final id = StarChest.id(gameId, chapter, tier);
    _claimedChests.add(id);
    await _db.setSetting('chests_claimed', jsonEncode(_claimedChests.toList()));

    await _db.addCoins(StarChest.coinRewards[tier]);
    if (await _shouldQueue()) {
      await _db.enqueueSync('chest', jsonEncode({'chest_id': id}));
    }

    final pool = Booster.forGame(gameId);
    final granted = <Booster>[];
    if (pool.isNotEmpty) {
      for (var i = 0; i < StarChest.boosterRewards[tier]; i++) {
        final b = pool[_ids.nextInt(pool.length)];
        _boosters[b.id] = boosterCount(b.id) + 1;
        granted.add(b);
      }
      await _saveBoosters();
    }
    await _reloadProgress();
    notifyListeners();
    _scheduleFlush();
    return granted;
  }

  /// Spends coins locally and queues the same spend for the server, which
  /// owns the balance for signed-in players.
  Future<bool> _spendCoins(int amount, String reason) async {
    if (!await _db.spendCoins(amount)) return false;
    if (await _shouldQueue()) {
      await _db.enqueueSync(
        'spend',
        jsonEncode({
          'client_id': _newClientId(),
          'amount': amount,
          'reason': reason,
        }),
      );
    }
    await _reloadProgress();
    notifyListeners();
    _scheduleFlush();
    return true;
  }

  Future<void> _loadEconomy() async {
    final livesRaw = await _db.getSetting('lives_count');
    final stampRaw = await _db.getSetting('lives_stamp');
    _lives = int.tryParse(livesRaw ?? '') ?? maxLives;
    _livesStamp = int.tryParse(stampRaw ?? '') ?? _nowMs;
    _regenLives();

    _boosters.clear();
    final boostersRaw = await _db.getSetting('boosters');
    if (boostersRaw != null && boostersRaw.isNotEmpty) {
      try {
        (jsonDecode(boostersRaw) as Map<String, dynamic>).forEach((k, v) {
          _boosters[k] = (v as num).toInt();
        });
      } catch (_) {}
    }

    _claimedChests.clear();
    final chestsRaw = await _db.getSetting('chests_claimed');
    if (chestsRaw != null && chestsRaw.isNotEmpty) {
      try {
        _claimedChests.addAll((jsonDecode(chestsRaw) as List).cast<String>());
      } catch (_) {}
    }
  }

  void _applyLevelResult(
    String gameType,
    String difficulty,
    int score,
    bool won,
  ) {
    final level = _activeLevel;
    if (level == null || level.gameId != gameType) return;
    // Native games scale with the level number, not the difficulty tier.
    if (!GameLevels.nativeLevelGames.contains(gameType) &&
        level.difficulty != difficulty) {
      return; // player switched difficulty mid-level: free play
    }
    final stars = GameLevels.starsFor(level, won, score);
    if (_attemptCharged) {
      _attemptCharged = false;
      if (stars > 0) _refundLife();
    }
    final list = _starsList(gameType);
    while (list.length < level.number) {
      list.add(0);
    }
    final previous = list[level.number - 1];
    final wasUnlocked = unlockedLevel(gameType);
    if (stars > previous) list[level.number - 1] = stars;
    _lastLevelOutcome = LevelOutcome(
      level: level,
      stars: stars,
      passed: stars > 0,
      newBest: stars > previous,
      unlockedNext: unlockedLevel(gameType) > wasUnlocked,
    );
    if (stars > previous) {
      unawaited(_db.setSetting('level_stars', jsonEncode(_levelStars)));
    }
  }

  Future<void> _loadLevelStars() async {
    _levelStars.clear();
    final raw = await _db.getSetting('level_stars');
    if (raw == null || raw.isEmpty) return;
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      decoded.forEach((key, value) {
        _levelStars[key] = (value as List)
            .map((e) => (e as num).toInt())
            .toList();
      });
    } catch (_) {}
  }

  ShopItem get equippedAvatar => ShopItem.byId(_equippedAvatar);

  /// The background used across the whole app (fallback for every screen).
  AppBackground get globalBackground => AppBackground.byId(
    _backgrounds[globalBackgroundSlot] ?? AppBackground.defaultBackground.id,
  );

  /// The background equipped specifically for [slot], or null when the slot
  /// should fall back to the global background.
  AppBackground? backgroundFor(String slot) {
    if (slot == globalBackgroundSlot) return globalBackground;
    final id = _backgrounds[slot];
    return id == null ? null : AppBackground.byId(id);
  }

  String resolvedBackgroundId(String slot) {
    if (slot == globalBackgroundSlot) return globalBackground.id;
    return _backgrounds[slot] ?? globalBackground.id;
  }

  bool isPurchased(String itemId) =>
      itemId == ShopItem.defaultAvatar.id ||
      itemId == AppBackground.defaultBackground.id ||
      _purchases.contains(itemId);

  bool isEquipped(String itemId) => _equippedAvatar == itemId;

  bool isBackgroundEquipped(String slot, String itemId) =>
      resolvedBackgroundId(slot) == itemId;

  bool isBackgroundInherited(String slot, String itemId) =>
      slot != globalBackgroundSlot &&
      _backgrounds[slot] == null &&
      globalBackground.id == itemId;

  double get levelProgress {
    final current = _db.xpInCurrentLevel(totalXp);
    final required = _db.xpRequiredForCurrentLevel(totalXp);
    return required > 0 ? current / required : 0;
  }

  Future<void> initialize() async {
    final darkMode = await _db.getSetting('dark_mode');
    _isDarkMode = darkMode == 'true';

    final sound = await _db.getSetting('sound_enabled');
    _soundEnabled = sound != 'false';
    _sound.setSoundEnabled(_soundEnabled);

    final music = await _db.getSetting('music_enabled');
    _musicEnabled = music == 'true';
    _sound.setMusicEnabled(_musicEnabled);

    final haptic = await _db.getSetting('haptic_enabled');
    _hapticEnabled = haptic != 'false';
    _sound.setHapticEnabled(_hapticEnabled);

    final languageCode = await _db.getSetting('language_code');
    _languageCode = (languageCode == null || languageCode.isEmpty)
        ? 'system'
        : languageCode;

    _profile = await _db.getProfile();
    _purchases = await _db.getPurchases();

    final avatar = await _db.getSetting('equipped_avatar');
    _equippedAvatar = (avatar == null || avatar.isEmpty)
        ? ShopItem.defaultAvatar.id
        : avatar;

    _backgrounds.clear();
    final globalBg = await _db.getSetting('equipped_background_global');
    final legacyBg = await _db.getSetting('equipped_background');
    _backgrounds[globalBackgroundSlot] =
        (globalBg != null && globalBg.isNotEmpty)
        ? globalBg
        : ((legacyBg != null && legacyBg.isNotEmpty)
              ? legacyBg
              : AppBackground.defaultBackground.id);
    for (final game in GameInfo.allGames) {
      final value = await _db.getSetting('equipped_background_${game.id}');
      if (value != null && value.isNotEmpty) {
        _backgrounds[game.id] = value;
      }
    }

    _records = await _db.getGameRecords();
    _dailyCompleted = await _db.getCompletedChallengesCount();
    await _loadLevelStars();
    await _loadEconomy();

    if (_sync.isReady && _sync.isSignedIn) {
      final syncing = _sync.syncIfSignedIn();
      try {
        await syncing.timeout(const Duration(seconds: 12));
      } on TimeoutException {
        unawaited(
          syncing.whenComplete(() async {
            try {
              await _reloadProgress();
              notifyListeners();
            } catch (_) {}
          }),
        );
      } catch (_) {}
      try {
        await _reloadProgress();
      } catch (_) {}
    }

    _isLoaded = true;
    notifyListeners();
  }

  Future<void> _reloadProgress() async {
    _profile = await _db.getProfile();
    _purchases = await _db.getPurchases();
    _records = await _db.getGameRecords();
    _dailyCompleted = await _db.getCompletedChallengesCount();
    final avatar = await _db.getSetting('equipped_avatar');
    _equippedAvatar = (avatar == null || avatar.isEmpty)
        ? ShopItem.defaultAvatar.id
        : avatar;
  }

  void beginDailyChallenge({required String gameId, required String date}) {
    _dailyGameId = gameId;
    _dailyDate = date;
  }

  void endDailyChallenge() {
    _dailyGameId = null;
    _dailyDate = null;
  }

  Future<AuthOutcome> signUp({
    required String email,
    required String password,
    required String username,
  }) async {
    final outcome = await _sync.signUp(
      email: email,
      password: password,
      username: username,
    );
    if (outcome == AuthOutcome.signedIn) await _reloadProgress();
    notifyListeners();
    return outcome;
  }

  Future<void> signIn({required String email, required String password}) async {
    await _sync.signIn(email: email, password: password);
    await _reloadProgress();
    notifyListeners();
  }

  Future<void> signOut() async {
    await _sync.signOut();
    notifyListeners();
  }

  Future<void> refreshCloud() async {
    if (!_sync.isSignedIn) return;
    try {
      await _sync.flush();
    } catch (_) {}
    await _reloadProgress();
    notifyListeners();
  }

  Future<List<LeaderboardEntry>> loadLeaderboard() => _sync.leaderboard();

  Future<void> toggleDarkMode() async {
    _isDarkMode = !_isDarkMode;
    await _db.setSetting('dark_mode', _isDarkMode.toString());
    notifyListeners();
  }

  Future<void> toggleSound() async {
    _soundEnabled = !_soundEnabled;
    _sound.setSoundEnabled(_soundEnabled);
    await _db.setSetting('sound_enabled', _soundEnabled.toString());
    notifyListeners();
  }

  Future<void> toggleMusic() async {
    _musicEnabled = !_musicEnabled;
    _sound.setMusicEnabled(_musicEnabled);
    if (_musicEnabled) _sound.playMenuMusic();
    await _db.setSetting('music_enabled', _musicEnabled.toString());
    notifyListeners();
  }

  Future<void> toggleHaptic() async {
    _hapticEnabled = !_hapticEnabled;
    _sound.setHapticEnabled(_hapticEnabled);
    await _db.setSetting('haptic_enabled', _hapticEnabled.toString());
    notifyListeners();
  }

  Future<void> setLanguage(String code) async {
    _languageCode = code;
    await _db.setSetting('language_code', code);
    notifyListeners();
  }

  Future<void> recordGame({
    required String gameType,
    required String difficulty,
    required int score,
    int? timeSeconds,
    required bool won,
  }) async {
    _applyLevelResult(gameType, difficulty, score, won);
    if (_lastLevelOutcome != null) notifyListeners();
    final previousLevel = level;
    final dailyDate = (won && gameType == _dailyGameId) ? _dailyDate : null;
    if (dailyDate != null) {
      final existing = await _db.getDailyChallenge(dailyDate);
      final already = existing != null && existing['completed'] == 1;
      if (!already) {
        await _db.saveDailyChallenge(
          date: dailyDate,
          gameType: gameType,
          difficulty: difficulty,
        );
        await _db.completeDailyChallenge(dailyDate, score);
      }
    }
    await _db.recordGame(
      gameType: gameType,
      difficulty: difficulty,
      score: score,
      timeSeconds: timeSeconds,
      won: won,
    );
    if (await _shouldQueue()) {
      await _db.enqueueSync(
        'game',
        jsonEncode({
          'client_id': _newClientId(),
          'game_type': gameType,
          'difficulty': difficulty,
          'score': score,
          'time_seconds': timeSeconds,
          'won': won,
          'played_at': DateTime.now().toIso8601String(),
          'daily_date': dailyDate,
        }),
      );
    }
    await _reloadProgress();
    if (level > previousLevel) _showLevelUpBanner(level, previousLevel);
    notifyListeners();
    _scheduleFlush();
  }

  void _showLevelUpBanner(int newLevel, int previousLevel) {
    final locale = _languageCode == 'system'
        ? WidgetsBinding.instance.platformDispatcher.locale
        : Locale(_languageCode);
    final isSpanish = locale.languageCode != 'en';
    final bonus = (newLevel - previousLevel) * 5;
    final message = isSpanish
        ? '¡Subiste al nivel $newLevel! +$bonus monedas'
        : 'Level up! You reached level $newLevel. +$bonus coins';
    messengerKey.currentState?.showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> refreshProfile() async {
    _profile = await _db.getProfile();
    notifyListeners();
  }

  Future<void> updateUsername(String name) async {
    await _db.updateProfile({'username': name});
    if (await _shouldQueue()) {
      await _db.enqueueSync('username', jsonEncode({'username': name}));
    }
    _profile = await _db.getProfile();
    notifyListeners();
    _scheduleFlush();
  }

  Future<bool> purchase(String itemId, int price) async {
    if (isPurchased(itemId)) return true;
    final success = await _db.spendCoins(price);
    if (!success) return false;
    await _db.recordPurchase(itemId);
    if (await _shouldQueue()) {
      await _db.enqueueSync('purchase', jsonEncode({'item_id': itemId}));
    }
    await _reloadProgress();
    notifyListeners();
    _scheduleFlush();
    return true;
  }

  Future<bool> purchaseItem(ShopItem item) => purchase(item.id, item.price);

  Future<bool> purchaseBackground(AppBackground item) =>
      purchase(item.id, item.price);

  Future<void> equipAvatar(String itemId) async {
    if (!isPurchased(itemId)) return;
    _equippedAvatar = itemId;
    await _db.setSetting('equipped_avatar', itemId);
    if (await _shouldQueue()) {
      await _db.enqueueSync('avatar', jsonEncode({'item_id': itemId}));
    }
    notifyListeners();
    _scheduleFlush();
  }

  /// Equips [itemId] to [slot]. Pass null to clear the override on a game
  /// slot so it falls back to the global background.
  Future<void> equipBackground(String slot, String? itemId) async {
    if (itemId == null) {
      _backgrounds.remove(slot);
      await _db.setSetting('equipped_background_$slot', '');
      notifyListeners();
      return;
    }
    if (!isPurchased(itemId)) return;
    _backgrounds[slot] = itemId;
    await _db.setSetting('equipped_background_$slot', itemId);
    notifyListeners();
  }

  Future<bool> _shouldQueue() async {
    if (!_sync.isReady) return false;
    if (_sync.isSignedIn) return true;
    final linked = await _db.getSetting('cloud_user_id');
    return linked != null && linked.isNotEmpty;
  }

  void _scheduleFlush() {
    if (!_sync.isSignedIn) return;
    unawaited(() async {
      try {
        await _sync.flush();
        await _reloadProgress();
        notifyListeners();
      } catch (_) {}
    }());
  }

  String _newClientId() {
    final rand = _ids.nextInt(0x7fffffff).toRadixString(16);
    final time = DateTime.now().microsecondsSinceEpoch.toRadixString(16);
    return '$time-$rand';
  }
}
