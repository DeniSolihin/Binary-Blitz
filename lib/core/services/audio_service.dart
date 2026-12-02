import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class AudioService {
  static final AudioPlayer _bgmPlayer = AudioPlayer();
  static final AudioPlayer _sfxPlayer = AudioPlayer();
  static final AudioPlayer _victoryPlayer = AudioPlayer();
  static final AudioPlayer _warningPlayer = AudioPlayer();

  static const double _normalBgmVolume = 0.55;
  static const double _duckedBgmVolume = 0.10;

  static bool _isMuted = false;
  static bool _isConfigured = false;
  static bool _isStartingBgm = false;
  static bool _isWarningActive = false;
  static Timer? _duckTimer;

  static bool get isMuted => _isMuted;

  static AudioContext _noFocusContext() {
    return AudioContext(
      android: const AudioContextAndroid(
        isSpeakerphoneOn: false,
        stayAwake: false,
        contentType: AndroidContentType.music,
        usageType: AndroidUsageType.game,
        audioFocus: AndroidAudioFocus.none,
      ),
    );
  }

  static Future<void> _configurePlayers() async {
    if (_isConfigured) return;
    _isConfigured = true;
    try {
      final ctx = _noFocusContext();
      await AudioPlayer.global.setAudioContext(ctx);
      await _bgmPlayer.setAudioContext(ctx);
      await _sfxPlayer.setAudioContext(ctx);
      await _victoryPlayer.setAudioContext(ctx);
      await _warningPlayer.setAudioContext(ctx);

      await _bgmPlayer.setPlayerMode(PlayerMode.mediaPlayer);
      await _bgmPlayer.setReleaseMode(ReleaseMode.loop);

      await _sfxPlayer.setPlayerMode(PlayerMode.lowLatency);
      await _victoryPlayer.setPlayerMode(PlayerMode.lowLatency);

      _bgmPlayer.onPlayerComplete.listen((_) {
        if (!_isMuted) {
          _startBgmInternal();
        }
      });
    } catch (e) {
      debugPrint('Audio config error: $e');
    }
  }

  static Future<void> _syncBgmVolume() async {
    if (_isMuted) return;
    final bool isSfxDucking = _duckTimer != null && _duckTimer!.isActive;
    final double targetVolume =
        (_isWarningActive || isSfxDucking) ? _duckedBgmVolume : _normalBgmVolume;
    try {
      await _bgmPlayer.setVolume(targetVolume);
    } catch (_) {}
  }

  static Future<void> _duckBgm({
    Duration duration = const Duration(milliseconds: 900),
    double duckVolume = _duckedBgmVolume,
  }) async {
    if (_isMuted) return;
    _duckTimer?.cancel();
    final double effectiveVolume =
        _isWarningActive ? _duckedBgmVolume : duckVolume;
    try {
      await _bgmPlayer.setVolume(effectiveVolume);
    } catch (_) {}

    _duckTimer = Timer(duration, () async {
      _duckTimer = null;
      await _syncBgmVolume();
    });
  }

  static Future<void> _startBgmInternal() async {
    if (_isMuted || _isStartingBgm) return;
    if (_bgmPlayer.state == PlayerState.playing) return;

    _isStartingBgm = true;
    try {
      await _bgmPlayer.setReleaseMode(ReleaseMode.loop);
      await _bgmPlayer.setVolume(
        _isWarningActive ? _duckedBgmVolume : _normalBgmVolume,
      );
      await _bgmPlayer.play(AssetSource('audio/bgm.mp3'));
    } catch (e) {
      debugPrint('BGM play error: $e');
    } finally {
      _isStartingBgm = false;
    }
  }

  static Future<void> playBGM() async {
    if (_isMuted) return;
    await _configurePlayers();
    await _startBgmInternal();
  }

  static Future<void> ensureBGMStarted() async {
    if (_isMuted) return;
    await _configurePlayers();
    if (_bgmPlayer.state != PlayerState.playing) {
      await _startBgmInternal();
    }
  }

  static Future<void> pauseBGM() async {
    _duckTimer?.cancel();
    _duckTimer = null;
    try {
      await _bgmPlayer.pause();
      await stopWarning();
    } catch (_) {}
  }

  static Future<void> resumeBGM() async {
    if (_isMuted) return;
    await _configurePlayers();
    try {
      if (_bgmPlayer.state == PlayerState.paused) {
        await _syncBgmVolume();
        await _bgmPlayer.resume();
      } else if (_bgmPlayer.state != PlayerState.playing) {
        await _startBgmInternal();
      }
    } catch (_) {
      await _startBgmInternal();
    }
  }

  static Future<void> stopBGM() async {
    _duckTimer?.cancel();
    _duckTimer = null;
    try {
      await _bgmPlayer.stop();
      await stopWarning();
    } catch (_) {}
  }

  static Future<void> toggleMute() async {
    _isMuted = !_isMuted;
    if (_isMuted) {
      await pauseBGM();
    } else {
      await resumeBGM();
    }
  }

  static Future<void> _playSfx(
    String fileName, {
    double volume = 1.0,
    Duration duckDuration = const Duration(milliseconds: 900),
    double duckVolume = _duckedBgmVolume,
  }) async {
    if (_isMuted) return;
    await _configurePlayers();
    ensureBGMStarted();
    await _duckBgm(duration: duckDuration, duckVolume: duckVolume);
    try {
      await _sfxPlayer.stop();
      await _sfxPlayer.setVolume(volume);
      await _sfxPlayer.play(AssetSource('audio/$fileName'));
    } catch (e) {
      debugPrint('SFX ($fileName) error: $e');
    }
  }

  static Future<void> playTapSFX() => _playSfx(
        'tap.mp3',
        volume: 0.9,
        duckDuration: const Duration(milliseconds: 250),
        duckVolume: 0.25,
      );

  static Future<void> playCorrectSFX() => _playSfx(
        'correct.mp3',
        volume: 1.0,
        duckDuration: const Duration(milliseconds: 950),
        duckVolume: _duckedBgmVolume,
      );

  static Future<void> playWrongSFX() => _playSfx(
        'wrong.mp3',
        volume: 1.0,
        duckDuration: const Duration(milliseconds: 950),
        duckVolume: _duckedBgmVolume,
      );

  static Future<void> playGameOverSFX() async {
    await stopWarning();
    await _playSfx(
      'gameover.mp3',
      volume: 1.0,
      duckDuration: const Duration(milliseconds: 1600),
      duckVolume: _duckedBgmVolume,
    );
  }

  static Future<void> playCorrectWithBonusSFX() async {
    if (_isMuted) return;
    await _playSfx(
      'correct.mp3',
      volume: 1.0,
      duckDuration: const Duration(milliseconds: 1500),
      duckVolume: _duckedBgmVolume,
    );
    await Future.delayed(const Duration(milliseconds: 380));
    if (_isMuted) return;
    try {
      await _victoryPlayer.stop();
      await _victoryPlayer.setVolume(1.0);
      await _victoryPlayer.play(AssetSource('audio/record.mp3'));
    } catch (e) {
      debugPrint('Victory SFX error: $e');
    }
  }

  static Future<void> playNewRecordSFX() => playCorrectWithBonusSFX();

  static Future<void> updateCountdownWarning(
    int remainingSeconds, {
    required bool isActive,
  }) async {
    if (_isMuted || !isActive || remainingSeconds > 10 || remainingSeconds <= 0) {
      await stopWarning();
      return;
    }

    await _configurePlayers();
    ensureBGMStarted();

    if (!_isWarningActive) {
      _isWarningActive = true;
      await _syncBgmVolume();
      try {
        await _warningPlayer.setReleaseMode(ReleaseMode.loop);
        await _warningPlayer.setVolume(0.95);
        await _warningPlayer.play(AssetSource('audio/warning.mp3'));
      } catch (e) {
        _isWarningActive = false;
        await _syncBgmVolume();
        debugPrint('Warning loop error: $e');
      }
    }
  }

  static Future<void> stopWarning() async {
    if (!_isWarningActive) return;
    _isWarningActive = false;
    try {
      await _warningPlayer.stop();
    } catch (_) {}
    await _syncBgmVolume();
  }
}