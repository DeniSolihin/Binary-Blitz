import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class AudioService {
  static final AudioPlayer _bgmPlayer = AudioPlayer();
  static final AudioPlayer _sfxPlayer = AudioPlayer();
  static bool _isMuted = false;
  static bool _isBgmPlaying = false;

  static bool get isMuted => _isMuted;

  static Future<void> playBGM() async {
    if (_isMuted) return;
    try {
      if (_bgmPlayer.state == PlayerState.playing) {
        _isBgmPlaying = true;
        return;
      }
      await _bgmPlayer.setReleaseMode(ReleaseMode.loop);
      await _bgmPlayer.setVolume(0.5);
      await _bgmPlayer.play(AssetSource('audio/bgm.mp3'));
      _isBgmPlaying = true;
    } catch (e) {
      _isBgmPlaying = false;
      debugPrint('BGM error: $e');
    }
  }

  static Future<void> ensureBGMStarted() async {
    if (!_isMuted && !_isBgmPlaying) {
      await playBGM();
    }
  }

  static Future<void> pauseBGM() async {
    try {
      await _bgmPlayer.pause();
      _isBgmPlaying = false;
    } catch (_) {}
  }

  static Future<void> resumeBGM() async {
    if (_isMuted) return;
    try {
      if (_bgmPlayer.state == PlayerState.paused) {
        await _bgmPlayer.resume();
        _isBgmPlaying = true;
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
      _isBgmPlaying = false;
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

  static Future<void> _playSfx(String fileName) async {
    if (_isMuted) return;
    await ensureBGMStarted();
    try {
      await _sfxPlayer.stop();
      await _sfxPlayer.play(AssetSource('audio/$fileName'));
    } catch (e) {
      debugPrint('SFX ($fileName) error: $e');
    }
  }

  static Future<void> playTapSFX() => _playSfx('tap.mp3');
  static Future<void> playCorrectSFX() => _playSfx('correct.mp3');
  static Future<void> playWrongSFX() => _playSfx('wrong.mp3');
  static Future<void> playGameOverSFX() => _playSfx('gameover.mp3');
  static Future<void> playNewRecordSFX() => _playSfx('record.mp3');
  static Future<void> playWarningSFX() => _playSfx('warning.mp3');
}