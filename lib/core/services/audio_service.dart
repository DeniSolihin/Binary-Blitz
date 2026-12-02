import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class AudioService {
  static final AudioPlayer _bgmPlayer = AudioPlayer();
  static final AudioPlayer _sfxPlayer = AudioPlayer();
  static final AudioPlayer _victoryPlayer = AudioPlayer();
  static final AudioPlayer _warningPlayer = AudioPlayer();

  static bool _isMuted = false;
  static bool _isConfigured = false;
  static bool _isWarningActive = false;

  static bool get isMuted => _isMuted;

  static Future<void> _configurePlayers() async {
    if (_isConfigured) return;
    try {
      await _bgmPlayer.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: AndroidContentType.music,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.gain,
          ),
        ),
      );

      final sfxContext = AudioContext(
        android: const AudioContextAndroid(
          isSpeakerphoneOn: false,
          stayAwake: false,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.game,
          audioFocus: AndroidAudioFocus.none,
        ),
      );

      await _sfxPlayer.setAudioContext(sfxContext);
      await _victoryPlayer.setAudioContext(sfxContext);
      await _warningPlayer.setAudioContext(sfxContext);
      _isConfigured = true;
    } catch (e) {
      debugPrint('Audio context config error: $e');
    }
  }

  static Future<void> playBGM() async {
    if (_isMuted) return;
    await _configurePlayers();
    try {
      if (_bgmPlayer.state == PlayerState.playing) return;
      await _bgmPlayer.setReleaseMode(ReleaseMode.loop);
      await _bgmPlayer.setVolume(0.45);
      await _bgmPlayer.play(AssetSource('audio/bgm.mp3'));
    } catch (e) {
      debugPrint('BGM error: $e');
    }
  }

  static Future<void> ensureBGMStarted() async {
    if (_isMuted) return;
    if (_bgmPlayer.state != PlayerState.playing) {
      await playBGM();
    }
  }

  static Future<void> pauseBGM() async {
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
        await _bgmPlayer.resume();
      } else {
        await playBGM();
      }
    } catch (_) {
      await playBGM();
    }
  }

  static Future<void> stopBGM() async {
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

  static Future<void> _playSfx(String fileName, {double volume = 1.0}) async {
    if (_isMuted) return;
    await _configurePlayers();
    await ensureBGMStarted();
    try {
      await _sfxPlayer.stop();
      await _sfxPlayer.setVolume(volume);
      await _sfxPlayer.play(AssetSource('audio/$fileName'));
    } catch (e) {
      debugPrint('SFX ($fileName) error: $e');
    }
  }

  static Future<void> playTapSFX() => _playSfx('tap.mp3', volume: 0.75);

  static Future<void> playCorrectSFX() => _playSfx('correct.mp3', volume: 0.9);

  static Future<void> playWrongSFX() => _playSfx('wrong.mp3', volume: 0.9);

  static Future<void> playGameOverSFX() async {
    await stopWarning();
    await _playSfx('gameover.mp3', volume: 0.95);
  }

  static Future<void> playCorrectWithBonusSFX() async {
    if (_isMuted) return;
    await playCorrectSFX();
    await Future.delayed(const Duration(milliseconds: 380));
    if (_isMuted) return;
    try {
      await _victoryPlayer.stop();
      await _victoryPlayer.setVolume(0.85);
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
    await ensureBGMStarted();

    if (!_isWarningActive) {
      _isWarningActive = true;
      try {
        await _warningPlayer.setReleaseMode(ReleaseMode.loop);
        await _warningPlayer.setVolume(0.85);
        await _warningPlayer.play(AssetSource('audio/warning.mp3'));
      } catch (e) {
        _isWarningActive = false;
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
  }
}