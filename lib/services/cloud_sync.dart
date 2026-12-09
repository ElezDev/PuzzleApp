import 'dart:async';
import 'dart:convert';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/database_helper.dart';
import '../core/supabase_config.dart';
import '../models/leaderboard_entry.dart';

enum AuthOutcome { signedIn, confirmEmail }

class CloudSnapshot {
  final bool historyImported;
  final bool applied;
  final Map<String, dynamic> profile;
  final List<String> purchases;
  final List<Map<String, dynamic>> records;
  final List<Map<String, dynamic>> dailies;

  const CloudSnapshot({
    required this.historyImported,
    required this.applied,
    required this.profile,
    required this.purchases,
    required this.records,
    required this.dailies,
  });

  int get gamesPlayed => _asInt(profile['games_played']);

  factory CloudSnapshot.parse(dynamic raw) {
    final map = Map<String, dynamic>.from(raw as Map);
    final profile = Map<String, dynamic>.from(map['profile'] as Map);
    return CloudSnapshot(
      historyImported: map['history_imported'] == true,
      applied: map['applied'] == true,
      profile: profile,
      purchases: _stringList(map['purchases']),
      records: _mapList(map['records']),
      dailies: _mapList(map['dailies']),
    );
  }
}

class CloudSync {
  CloudSync(this._db);

  final DatabaseHelper _db;
  Future<void> _lock = Future<void>.value();

  bool get isReady => SupabaseConfig.isReady;

  bool get isSignedIn => isReady && _client.auth.currentUser != null;

  String? get userId => isReady ? _client.auth.currentUser?.id : null;

  String? get email => isReady ? _client.auth.currentUser?.email : null;

  SupabaseClient get _client => Supabase.instance.client;

  Future<T> _serialized<T>(Future<T> Function() action) {
    final previous = _lock;
    final gate = Completer<void>();
    _lock = gate.future;
    return previous.then((_) => action()).whenComplete(() => gate.complete());
  }

  Future<AuthOutcome> signUp({
    required String email,
    required String password,
    required String username,
  }) async {
    final response = await _client.auth.signUp(
      email: email,
      password: password,
      data: {'username': username},
    );
    if (response.session == null) return AuthOutcome.confirmEmail;
    await syncAfterAuth();
    return AuthOutcome.signedIn;
  }

  Future<void> signIn({required String email, required String password}) async {
    await _client.auth.signInWithPassword(email: email, password: password);
    await syncAfterAuth();
  }

  Future<void> signOut() => _client.auth.signOut();

  Future<void> syncIfSignedIn() async {
    if (!isSignedIn) return;
    await syncAfterAuth();
  }

  Future<void> syncAfterAuth() => _serialized(_syncAfterAuthBody);

  Future<void> flush() => _serialized(_flushBody);

  Future<List<LeaderboardEntry>> leaderboard() async {
    if (!isSignedIn) return const [];
    final raw = await _client.rpc('get_leaderboard', params: {'p_limit': 50});
    final rows = raw as List<dynamic>;
    return rows.map((row) {
      final map = Map<String, dynamic>.from(row as Map);
      return LeaderboardEntry(
        id: map['id'].toString(),
        username: (map['username'] as String?) ?? 'Jugador',
        level: _asInt(map['level']),
        totalXp: _asInt(map['total_xp']),
        avatarId: (map['equipped_avatar'] as String?) ?? 'avatar_default',
        gold: _asInt(map['gold']),
        silver: _asInt(map['silver']),
        bronze: _asInt(map['bronze']),
      );
    }).toList();
  }

  Future<void> _syncAfterAuthBody() async {
    if (!isSignedIn) return;
    final uid = userId!;
    final remote = await _fetchState();
    final linked = await _db.getSetting('cloud_user_id');

    if (linked != null && linked.isNotEmpty && linked != uid) {
      await _db.clearPending();
      await _apply(remote, replaceHistory: true);
      await _db.setSetting('cloud_user_id', uid);
      return;
    }

    if (linked == uid) {
      await _flushBody();
      return;
    }

    final localProgress = await _db.hasLocalProgress();
    if (remote.gamesPlayed == 0 && !remote.historyImported && localProgress) {
      final imported = await _importLocal();
      await _apply(imported, replaceHistory: !imported.applied);
      await _db.setSetting('cloud_user_id', uid);
      return;
    }

    await _apply(remote, replaceHistory: true);
    await _db.setSetting('cloud_user_id', uid);
  }

  Future<void> _flushBody() async {
    if (!isSignedIn) return;
    final pending = await _db.pendingSync();
    for (final row in pending) {
      final id = row['id'] as int;
      try {
        final payload = jsonDecode(row['payload'] as String);
        if (payload is! Map) {
          await _db.deletePending(id);
          continue;
        }
        await _send(row['kind'] as String, Map<String, dynamic>.from(payload));
        await _db.deletePending(id);
      } on PostgrestException catch (error) {
        if (_isDroppable(error)) {
          await _db.deletePending(id);
          continue;
        }
        rethrow;
      } on FormatException {
        await _db.deletePending(id);
      }
    }

    if (await _db.pendingCount() == 0 && userId != null) {
      final linked = await _db.getSetting('cloud_user_id');
      if (linked == userId) {
        final state = await _fetchState();
        await _apply(state, replaceHistory: false);
      }
    }
  }

  Future<void> _send(String kind, Map<String, dynamic> payload) async {
    switch (kind) {
      case 'game':
        await _client.rpc(
          'submit_game_result',
          params: {
            'p_client_id': payload['client_id'],
            'p_game_type': payload['game_type'],
            'p_difficulty': payload['difficulty'],
            'p_score': payload['score'],
            'p_time_seconds': payload['time_seconds'],
            'p_won': payload['won'] == true,
            'p_played_at': payload['played_at'],
            'p_daily_date': payload['daily_date'],
          },
        );
      case 'purchase':
        await _client.rpc(
          'purchase_item',
          params: {'p_item_id': payload['item_id']},
        );
      case 'chest':
        await _client.rpc(
          'claim_chest',
          params: {'p_chest_id': payload['chest_id']},
        );
      case 'spend':
        await _client.rpc(
          'spend_coins',
          params: {
            'p_client_id': payload['client_id'],
            'p_amount': payload['amount'],
            'p_reason': payload['reason'],
          },
        );
      case 'username':
        await _client.rpc(
          'update_username',
          params: {'p_username': payload['username']},
        );
      case 'avatar':
        await _client.rpc(
          'equip_avatar',
          params: {'p_item_id': payload['item_id']},
        );
    }
  }

  Future<CloudSnapshot> _importLocal() async {
    final profile = await _db.getProfile();
    final stats = await _db.getAllGameStats();
    final dailies = await _db.getCompletedDailies();
    final purchases = await _db.getPurchases();
    final avatar = await _db.getSetting('equipped_avatar');

    final results = [
      for (final row in stats)
        {
          'client_id': 'local-${row['id']}',
          'game_type': row['game_type'],
          'difficulty': row['difficulty'],
          'score': row['score'],
          'time_seconds': row['time_seconds'],
          'won': row['won'] == 1,
          'played_at': row['played_at'],
        },
    ];
    final dailyPayload = [
      for (final row in dailies)
        {
          'challenge_date': row['date'],
          'game_type': row['game_type'],
          'score': row['score'],
        },
    ];

    final raw = await _client.rpc(
      'import_local_history',
      params: {
        'p_username': profile['username'],
        'p_avatar': (avatar == null || avatar.isEmpty)
            ? 'avatar_default'
            : avatar,
        'p_results': results,
        'p_dailies': dailyPayload,
        'p_purchases': purchases,
      },
    );
    return CloudSnapshot.parse(raw);
  }

  Future<CloudSnapshot> _fetchState() async {
    final raw = await _client.rpc('get_my_state');
    return CloudSnapshot.parse(raw);
  }

  Future<void> _apply(CloudSnapshot snapshot, {required bool replaceHistory}) {
    return _db.applyCloudSnapshot(
      profile: snapshot.profile,
      purchases: snapshot.purchases,
      records: snapshot.records,
      dailies: snapshot.dailies,
      replaceHistory: replaceHistory,
    );
  }
}

bool _isDroppable(PostgrestException error) {
  final message = error.message.toLowerCase();
  return message.contains('not_enough_coins') ||
      message.contains('unknown_item') ||
      message.contains('invalid_') ||
      message.contains('not_owned') ||
      message.contains('history_too_large');
}

String authErrorCode(Object error) {
  final message = error is AuthException ? error.message : error.toString();
  final lower = message.toLowerCase();
  if (lower.contains('invalid login') ||
      lower.contains('invalid credentials')) {
    return 'invalid_credentials';
  }
  if (lower.contains('already registered') ||
      lower.contains('already been registered')) {
    return 'email_in_use';
  }
  if (lower.contains('password')) {
    return 'weak_password';
  }
  if (lower.contains('email not confirmed') ||
      lower.contains('not confirmed')) {
    return 'confirm_email';
  }
  return 'generic';
}

int _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

List<String> _stringList(Object? value) {
  if (value is! List) return const [];
  return value.map((item) => item.toString()).toList();
}

List<Map<String, dynamic>> _mapList(Object? value) {
  if (value is! List) return const [];
  return [
    for (final item in value)
      if (item is Map) Map<String, dynamic>.from(item),
  ];
}
