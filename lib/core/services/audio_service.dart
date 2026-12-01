import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class AudioService {
  static final AudioPlayer _bgmPlayer = AudioPlayer();
  static final AudioPlayer _sfxPlayer = AudioPlayer();
  static bool _isMuted = false;
  static bool _isConfigured = false;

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
      await _sfxPlayer.setAudioContext(
        AudioContext(
          android: const AudioContextAndroid(
            isSpeakerphoneOn: false,
            stayAwake: false,
            contentType: AndroidContentType.sonification,
            usageType: AndroidUsageType.game,
            audioFocus: AndroidAudioFocus.none,
          ),
        ),
      );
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

  static Future<void> playTapSFX() => _playSfx('tap.mp3', volume: 0.8);
  static Future<void> playCorrectSFX() => _playSfx('correct.mp3', volume: 0.9);
  static Future<void> playWrongSFX() => _playSfx('wrong.mp3', volume: 0.9);
  static Future<void> playGameOverSFX() => _playSfx('gameover.mp3', volume: 0.9);
  static Future<void> playNewRecordSFX() => _playSfx('record.mp3', volume: 0.9);
  static Future<void> playWarningSFX() => _playSfx('warning.mp3', volume: 0.8);
}