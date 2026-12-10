import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart';

enum SfxHaptic { none, light, medium, heavy }

/// Synthesized effects from tool/gen_sfx.py (assets/sounds/sfx_*.wav).
enum Sfx {
  laser('laser', volume: 0.35, minGapMs: 90),
  explosion('explosion', volume: 0.8, minGapMs: 60, haptic: SfxHaptic.light),
  bigExplosion('big_explosion', haptic: SfxHaptic.heavy),
  hurt('hurt', haptic: SfxHaptic.heavy),
  powerUp('powerup', haptic: SfxHaptic.medium),
  shield('shield', haptic: SfxHaptic.medium),
  pop('pop', volume: 0.7, minGapMs: 40),
  swap('swap', volume: 0.6),
  special('special', haptic: SfxHaptic.medium),
  nova('nova', haptic: SfxHaptic.heavy),
  eat('eat', volume: 0.8, haptic: SfxHaptic.light),
  golden('golden', haptic: SfxHaptic.medium),
  crash('crash', haptic: SfxHaptic.heavy),
  place('place', volume: 0.9, haptic: SfxHaptic.light),
  slice('slice', volume: 0.8),
  fanfare('fanfare', haptic: SfxHaptic.heavy),
  gameOver('game_over', haptic: SfxHaptic.medium),
  chestOpen('chest_open', haptic: SfxHaptic.heavy),
  bossAlarm('boss_alarm', haptic: SfxHaptic.heavy),
  unlock('unlock', haptic: SfxHaptic.medium),
  whoosh('whoosh', volume: 0.6),
  tick('tick', volume: 0.6),
  hop('hop', volume: 0.6, minGapMs: 50),
  splash('splash', haptic: SfxHaptic.heavy),
  train('train', haptic: SfxHaptic.medium);

  const Sfx(
    this.file, {
    this.volume = 1.0,
    this.minGapMs = 0,
    this.haptic = SfxHaptic.none,
  });

  final String file;
  final double volume;

  /// Rapid repeats closer than this are dropped so bursts don't saturate.
  final int minGapMs;
  final SfxHaptic haptic;
}

class SoundManager {
  static final SoundManager _instance = SoundManager._internal();
  factory SoundManager() => _instance;
  SoundManager._internal() {
    _initPlayers();
  }

  static const int _poolSize = 8;
  final List<AudioPlayer> _pool = [];
  int _poolIndex = 0;
  final AudioPlayer _musicPlayer = AudioPlayer();

  bool _soundEnabled = true;
  bool _hapticEnabled = true;
  bool _musicEnabled = false;
  String? _desiredMusic;
  String? _currentMusic;
  Future<void>? _musicTask;

  bool get soundEnabled => _soundEnabled;
  bool get hapticEnabled => _hapticEnabled;
  bool get musicEnabled => _musicEnabled;

  void setSoundEnabled(bool enabled) => _soundEnabled = enabled;
  void setHapticEnabled(bool enabled) => _hapticEnabled = enabled;

  void _initPlayers() {
    for (var i = 0; i < _poolSize; i++) {
      final player = AudioPlayer();
      player.setReleaseMode(ReleaseMode.stop);
      player.setPlayerMode(PlayerMode.lowLatency);
      _pool.add(player);
    }
    _musicPlayer.setPlayerMode(PlayerMode.mediaPlayer);
  }

  Future<void> _play(String asset, {double volume = 1.0}) async {
    if (!_soundEnabled) return;
    try {
      final player = _pool[_poolIndex];
      _poolIndex = (_poolIndex + 1) % _pool.length;
      await player.stop();
      await player.play(AssetSource('sounds/$asset'), volume: volume);
    } catch (_) {
      // Ignore playback errors (e.g. unsupported platform).
    }
  }

  final Map<Sfx, int> _lastPlayed = {};

  void _haptic(SfxHaptic h) {
    if (!_hapticEnabled) return;
    switch (h) {
      case SfxHaptic.light:
        HapticFeedback.lightImpact();
      case SfxHaptic.medium:
        HapticFeedback.mediumImpact();
      case SfxHaptic.heavy:
        HapticFeedback.heavyImpact();
      case SfxHaptic.none:
        break;
    }
  }

  /// Plays a synthesized effect (with its own volume, throttle and haptic).
  Future<void> play(Sfx sfx) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (sfx.minGapMs > 0) {
      final last = _lastPlayed[sfx] ?? 0;
      if (now - last < sfx.minGapMs) return;
    }
    _lastPlayed[sfx] = now;
    _haptic(sfx.haptic);
    await _play('sfx_${sfx.file}.wav', volume: sfx.volume);
  }

  /// Rising chime for chains: level 1 is the lowest, 6+ the highest.
  Future<void> playCombo(int level) async {
    _haptic(level >= 4 ? SfxHaptic.medium : SfxHaptic.light);
    await _play('sfx_combo_${level.clamp(1, 6)}.wav', volume: 0.85);
  }

  /// One of three ascending dings for the result-screen stars.
  Future<void> playStar(int index) async {
    _haptic(SfxHaptic.medium);
    await _play('sfx_star_${index.clamp(1, 3)}.wav');
  }

  void setMusicEnabled(bool enabled) {
    _musicEnabled = enabled;
    if (!enabled) {
      _currentMusic = null;
      _musicPlayer.stop();
    } else if (_desiredMusic != null) {
      _playMusic(_desiredMusic!);
    }
  }

  Future<void> _playMusic(String asset) {
    _desiredMusic = asset;
    _musicTask =
        _musicTask?.then((_) => _playMusicNow(asset)) ?? _playMusicNow(asset);
    return _musicTask!;
  }

  Future<void> _playMusicNow(String asset) async {
    if (!_musicEnabled) return;
    try {
      if (_currentMusic == asset && _musicPlayer.state == PlayerState.playing) {
        return;
      }
      await _musicPlayer.stop();
      await _musicPlayer.setReleaseMode(ReleaseMode.loop);
      await _musicPlayer.play(AssetSource('sounds/$asset'));
      _currentMusic = asset;
    } catch (_) {
      // Ignore playback errors.
    }
  }

  Future<void> pauseMusic() async {
    try {
      await _musicPlayer.pause();
    } catch (_) {}
  }

  Future<void> resumeMusic() async {
    if (!_musicEnabled || _currentMusic == null) return;
    try {
      await _musicPlayer.resume();
    } catch (_) {}
  }

  Future<void> playMenuMusic() => _playMusic('music_menu.wav');

  Future<void> playGameMusic(String gameId) {
    final arcade = {
      'tetris',
      '2048',
      'breakout',
      'gems',
      'space',
      'snake',
      'stack',
      'hop',
    };
    return _playMusic(
      arcade.contains(gameId) ? 'music_arcade.wav' : 'music_game.wav',
    );
  }

  Future<void> stopMusic() async {
    _currentMusic = null;
    try {
      await _musicPlayer.stop();
    } catch (_) {}
  }

  Future<void> playTap() async {
    if (_hapticEnabled) HapticFeedback.lightImpact();
    await _play('tap.wav');
  }

  Future<void> playSuccess() async {
    if (_hapticEnabled) HapticFeedback.mediumImpact();
    await _play('success.wav');
  }

  Future<void> playWin() async {
    if (_hapticEnabled) HapticFeedback.heavyImpact();
    await _play('win.wav');
  }

  Future<void> playError() async {
    if (_hapticEnabled) HapticFeedback.heavyImpact();
    await _play('error.wav');
  }

  Future<void> playCoin() async {
    if (_hapticEnabled) HapticFeedback.lightImpact();
    await _play('coin.wav');
  }

  void dispose() {
    for (final player in _pool) {
      player.dispose();
    }
    _pool.clear();
    _musicPlayer.dispose();
  }
}
