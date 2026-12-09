import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';
import '../models/game_record.dart';

class DatabaseHelper {
  static final DatabaseHelper _instance = DatabaseHelper._internal();
  factory DatabaseHelper() => _instance;
  DatabaseHelper._internal();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, 'puzless.db');

    return await openDatabase(
      path,
      version: 3,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute(
        'ALTER TABLE user_profile ADD COLUMN coins INTEGER NOT NULL DEFAULT 0',
      );
      await db.execute('''
        CREATE TABLE purchases (
          item_id TEXT PRIMARY KEY,
          purchased_at TEXT NOT NULL
        )
      ''');
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS pending_sync (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          kind TEXT NOT NULL,
          payload TEXT NOT NULL,
          created_at TEXT NOT NULL
        )
      ''');
    }
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE user_profile (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        username TEXT NOT NULL DEFAULT 'Jugador',
        total_xp INTEGER NOT NULL DEFAULT 0,
        level INTEGER NOT NULL DEFAULT 1,
        coins INTEGER NOT NULL DEFAULT 0,
        games_played INTEGER NOT NULL DEFAULT 0,
        games_won INTEGER NOT NULL DEFAULT 0,
        current_streak INTEGER NOT NULL DEFAULT 0,
        best_streak INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE game_stats (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        game_type TEXT NOT NULL,
        difficulty TEXT NOT NULL,
        score INTEGER NOT NULL DEFAULT 0,
        time_seconds INTEGER,
        won INTEGER NOT NULL DEFAULT 0,
        played_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE daily_challenge (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL UNIQUE,
        game_type TEXT NOT NULL,
        difficulty TEXT NOT NULL,
        completed INTEGER NOT NULL DEFAULT 0,
        score INTEGER NOT NULL DEFAULT 0,
        completed_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE purchases (
        item_id TEXT PRIMARY KEY,
        purchased_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE pending_sync (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        payload TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    // Insert default profile
    await db.insert('user_profile', {
      'username': 'Jugador',
      'total_xp': 0,
      'level': 1,
      'games_played': 0,
      'games_won': 0,
      'current_streak': 0,
      'best_streak': 0,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });

    // Insert default settings
    final defaults = {
      'dark_mode': 'false',
      'sound_enabled': 'true',
      'music_enabled': 'false',
      'haptic_enabled': 'true',
    };
    for (final entry in defaults.entries) {
      await db.insert('settings', {'key': entry.key, 'value': entry.value});
    }
  }

  // ── Profile ──

  Future<Map<String, dynamic>> getProfile() async {
    final db = await database;
    final results = await db.query('user_profile', limit: 1);
    return results.first;
  }

  Future<void> updateProfile(Map<String, dynamic> data) async {
    final db = await database;
    data['updated_at'] = DateTime.now().toIso8601String();
    await db.update('user_profile', data);
  }

  Future<void> addXp(int xp) async {
    final db = await database;
    final profile = await getProfile();
    final totalXp = (profile['total_xp'] as int) + xp;
    final level = _calculateLevel(totalXp);
    await db.update('user_profile', {
      'total_xp': totalXp,
      'level': level,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> addCoins(int coins) async {
    if (coins == 0) return;
    final db = await database;
    final profile = await getProfile();
    final total = ((profile['coins'] as int?) ?? 0) + coins;
    await db.update('user_profile', {
      'coins': total < 0 ? 0 : total,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<bool> spendCoins(int coins) async {
    final profile = await getProfile();
    final total = (profile['coins'] as int?) ?? 0;
    if (total < coins) return false;
    await addCoins(-coins);
    return true;
  }

  Future<void> recordPurchase(String itemId) async {
    final db = await database;
    await db.insert('purchases', {
      'item_id': itemId,
      'purchased_at': DateTime.now().toIso8601String(),
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<List<String>> getPurchases() async {
    final db = await database;
    final results = await db.query('purchases');
    return results.map((row) => row['item_id'] as String).toList();
  }

  int _calculateLevel(int xp) {
    // Each level requires progressively more XP
    int level = 1;
    int required = 100;
    int accumulated = 0;
    while (accumulated + required <= xp) {
      accumulated += required;
      level++;
      required = (required * 1.3).toInt();
    }
    return level;
  }

  int xpForNextLevel(int totalXp) {
    int required = 100;
    int accumulated = 0;
    while (accumulated + required <= totalXp) {
      accumulated += required;
      required = (required * 1.3).toInt();
    }
    return accumulated + required;
  }

  int xpInCurrentLevel(int totalXp) {
    int required = 100;
    int accumulated = 0;
    while (accumulated + required <= totalXp) {
      accumulated += required;
      required = (required * 1.3).toInt();
    }
    return totalXp - accumulated;
  }

  int xpRequiredForCurrentLevel(int totalXp) {
    int required = 100;
    int accumulated = 0;
    while (accumulated + required <= totalXp) {
      accumulated += required;
      required = (required * 1.3).toInt();
    }
    return required;
  }

  // ── Game Stats ──

  Future<void> recordGame({
    required String gameType,
    required String difficulty,
    required int score,
    int? timeSeconds,
    required bool won,
  }) async {
    final db = await database;
    await db.insert('game_stats', {
      'game_type': gameType,
      'difficulty': difficulty,
      'score': score,
      'time_seconds': timeSeconds,
      'won': won ? 1 : 0,
      'played_at': DateTime.now().toIso8601String(),
    });

    final profile = await getProfile();
    final previousLevel = (profile['level'] as int?) ?? 1;
    final gamesPlayed = (profile['games_played'] as int) + 1;
    final gamesWon = (profile['games_won'] as int) + (won ? 1 : 0);
    int currentStreak = profile['current_streak'] as int;
    int bestStreak = profile['best_streak'] as int;

    if (won) {
      currentStreak++;
      if (currentStreak > bestStreak) bestStreak = currentStreak;
    } else {
      currentStreak = 0;
    }

    await updateProfile({
      'games_played': gamesPlayed,
      'games_won': gamesWon,
      'current_streak': currentStreak,
      'best_streak': bestStreak,
    });

    // Award XP
    final xp = won ? (score * 0.5 + 20).toInt() : 5;
    await addXp(xp);

    // Award coins, plus a 5-coin bonus for each level gained.
    final updated = await getProfile();
    final newLevel = (updated['level'] as int?) ?? previousLevel;
    int coins = won ? (8 + score ~/ 25) : 2;
    if (newLevel > previousLevel) {
      coins += (newLevel - previousLevel) * 5;
    }
    await addCoins(coins);
  }

  Future<List<Map<String, dynamic>>> getStatsForGame(String gameType) async {
    final db = await database;
    return await db.query(
      'game_stats',
      where: 'game_type = ?',
      whereArgs: [gameType],
      orderBy: 'played_at DESC',
      limit: 50,
    );
  }

  Future<Map<String, GameRecord>> getGameRecords() async {
    final db = await database;
    final rows = await db.rawQuery('''
      SELECT game_type,
             MAX(score) AS best_score,
             SUM(won) AS wins,
             COUNT(*) AS played
      FROM game_stats
      GROUP BY game_type
    ''');
    return {
      for (final row in rows)
        row['game_type'] as String: GameRecord(
          bestScore: _asInt(row['best_score']),
          wins: _asInt(row['wins']),
          played: _asInt(row['played']),
        ),
    };
  }

  int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return 0;
  }

  Future<Map<String, dynamic>?> getBestScore(String gameType) async {
    final db = await database;
    final results = await db.query(
      'game_stats',
      where: 'game_type = ? AND won = 1',
      whereArgs: [gameType],
      orderBy: 'score DESC',
      limit: 1,
    );
    return results.isEmpty ? null : results.first;
  }

  // ── Daily Challenge ──

  Future<Map<String, dynamic>?> getDailyChallenge(String date) async {
    final db = await database;
    final results = await db.query(
      'daily_challenge',
      where: 'date = ?',
      whereArgs: [date],
    );
    return results.isEmpty ? null : results.first;
  }

  Future<void> saveDailyChallenge({
    required String date,
    required String gameType,
    required String difficulty,
  }) async {
    final db = await database;
    await db.insert('daily_challenge', {
      'date': date,
      'game_type': gameType,
      'difficulty': difficulty,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  Future<void> completeDailyChallenge(String date, int score) async {
    final db = await database;
    await db.update(
      'daily_challenge',
      {
        'completed': 1,
        'score': score,
        'completed_at': DateTime.now().toIso8601String(),
      },
      where: 'date = ?',
      whereArgs: [date],
    );
  }

  Future<int> getCompletedChallengesCount() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM daily_challenge WHERE completed = 1',
    );
    return result.first['count'] as int;
  }

  // ── Settings ──

  Future<String?> getSetting(String key) async {
    final db = await database;
    final results = await db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
    );
    return results.isEmpty ? null : results.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async {
    final db = await database;
    await db.insert('settings', {
      'key': key,
      'value': value,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  // ── Cloud sync ──

  Future<void> enqueueSync(String kind, String payload) async {
    final db = await database;
    await db.insert('pending_sync', {
      'kind': kind,
      'payload': payload,
      'created_at': DateTime.now().toIso8601String(),
    });
  }

  Future<List<Map<String, Object?>>> pendingSync() async {
    final db = await database;
    return db.query('pending_sync', orderBy: 'id ASC');
  }

  Future<int> pendingCount() async {
    final db = await database;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM pending_sync',
    );
    return _asInt(result.first['count']);
  }

  Future<void> deletePending(int id) async {
    final db = await database;
    await db.delete('pending_sync', where: 'id = ?', whereArgs: [id]);
  }

  Future<void> clearPending() async {
    final db = await database;
    await db.delete('pending_sync');
  }

  Future<List<Map<String, Object?>>> getAllGameStats() async {
    final db = await database;
    return db.query('game_stats', orderBy: 'id ASC');
  }

  Future<List<Map<String, Object?>>> getCompletedDailies() async {
    final db = await database;
    return db.query(
      'daily_challenge',
      where: 'completed = 1',
      orderBy: 'date ASC',
    );
  }

  Future<bool> hasLocalProgress() async {
    final profile = await getProfile();
    if (_asInt(profile['games_played']) > 0) return true;
    if (_asInt(profile['coins']) > 0) return true;
    if (_asInt(profile['total_xp']) > 0) return true;
    final name = (profile['username'] as String?) ?? '';
    if (name.isNotEmpty && name != 'Jugador' && name != 'Player') return true;
    if ((await getPurchases()).isNotEmpty) return true;
    if (await getCompletedChallengesCount() > 0) return true;
    return false;
  }

  Future<void> applyCloudSnapshot({
    required Map<String, dynamic> profile,
    required List<String> purchases,
    required List<Map<String, dynamic>> records,
    required List<Map<String, dynamic>> dailies,
    required bool replaceHistory,
  }) async {
    final db = await database;
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      await txn.update('user_profile', {
        'username': (profile['username'] as String?)?.trim().isNotEmpty == true
            ? (profile['username'] as String).trim()
            : 'Jugador',
        'total_xp': _asInt(profile['total_xp']),
        'level': _asInt(profile['level']) == 0 ? 1 : _asInt(profile['level']),
        'coins': _asInt(profile['coins']),
        'games_played': _asInt(profile['games_played']),
        'games_won': _asInt(profile['games_won']),
        'current_streak': _asInt(profile['current_streak']),
        'best_streak': _asInt(profile['best_streak']),
        'updated_at': now,
      });

      await txn.delete('purchases');
      for (final itemId in purchases) {
        await txn.insert('purchases', {
          'item_id': itemId,
          'purchased_at': now,
        }, conflictAlgorithm: ConflictAlgorithm.ignore);
      }

      final avatar =
          (profile['equipped_avatar'] as String?) ?? 'avatar_default';
      await txn.insert('settings', {
        'key': 'equipped_avatar',
        'value': avatar.isEmpty ? 'avatar_default' : avatar,
      }, conflictAlgorithm: ConflictAlgorithm.replace);

      if (replaceHistory) {
        await txn.delete('game_stats');
        for (final record in records) {
          final gameType = record['game_type'] as String? ?? '';
          if (gameType.isEmpty) continue;
          final best = _asInt(record['best_score']);
          final played = _asInt(record['played']);
          final wins = _asInt(record['wins']).clamp(0, played);
          var placedBest = false;
          for (var i = 0; i < wins; i++) {
            await txn.insert('game_stats', {
              'game_type': gameType,
              'difficulty': 'Medio',
              'score': placedBest ? 0 : best,
              'won': 1,
              'played_at': now,
            });
            placedBest = true;
          }
          for (var i = 0; i < played - wins; i++) {
            await txn.insert('game_stats', {
              'game_type': gameType,
              'difficulty': 'Medio',
              'score': placedBest ? 0 : best,
              'won': 0,
              'played_at': now,
            });
            placedBest = true;
          }
        }

        await txn.delete('daily_challenge');
        for (final daily in dailies) {
          final date = daily['date']?.toString();
          if (date == null || date.isEmpty) continue;
          await txn.insert('daily_challenge', {
            'date': date,
            'game_type': daily['game_type'] ?? 'memory',
            'difficulty': 'Medio',
            'completed': 1,
            'score': _asInt(daily['score']),
            'completed_at': now,
          });
        }
      } else {
        for (final daily in dailies) {
          final date = daily['date']?.toString();
          if (date == null || date.isEmpty) continue;
          final existing = await txn.query(
            'daily_challenge',
            where: 'date = ?',
            whereArgs: [date],
          );
          if (existing.isEmpty) {
            await txn.insert('daily_challenge', {
              'date': date,
              'game_type': daily['game_type'] ?? 'memory',
              'difficulty': 'Medio',
              'completed': 1,
              'score': _asInt(daily['score']),
              'completed_at': now,
            });
          } else {
            await txn.update(
              'daily_challenge',
              {
                'completed': 1,
                'score': _asInt(daily['score']),
                'completed_at': now,
              },
              where: 'date = ?',
              whereArgs: [date],
            );
          }
        }
      }
    });
  }
}
