import 'package:flutter/material.dart';
import '../../../app/constants/app_colors.dart';

enum NumberSystem { decimal, hexadecimal }

enum DifficultyLevel { tutorial, normal, hard }

enum PowerType { none, superTime, freezeTime, doubleScore, shield, ultimate }

class GameState {
  final int targetValue;
  final List<int> doorBits;
  final List<PowerType> doorPowers;
  final int bitLength;
  final int score;
  final int highScore;
  final int totalSolved;
  final int remainingSeconds;
  final bool isGameOver;
  final bool isFrozen;
  final int shieldCount;
  final NumberSystem numberSystem;
  final DifficultyLevel difficulty;
  final int coins;
  final int streakDays;
  final String activeTheme;
  final List<String> unlockedThemes;
  final String? activePowerMessage;

  GameState({
    required this.targetValue,
    required this.doorBits,
    required this.doorPowers,
    required this.bitLength,
    required this.score,
    this.highScore = 0,
    this.totalSolved = 0,
    required this.remainingSeconds,
    required this.isGameOver,
    this.isFrozen = false,
    this.shieldCount = 0,
    required this.numberSystem,
    required this.difficulty,
    required this.coins,
    required this.streakDays,
    required this.activeTheme,
    required this.unlockedThemes,
    this.activePowerMessage,
  });

  bool get isTutorial => difficulty == DifficultyLevel.tutorial;
  bool get isHard => difficulty == DifficultyLevel.hard;

  Color get themeAccentColor {
    switch (activeTheme) {
      case 'cyberpunk':
        return Colors.pinkAccent;
      case 'retro_gold':
        return AppColors.accentYellow;
      case 'ice_frost':
        return Colors.cyanAccent;
      case 'default':
      default:
        return AppColors.primaryNeon;
    }
  }

  GameState copyWith({
    int? targetValue,
    List<int>? doorBits,
    List<PowerType>? doorPowers,
    int? bitLength,
    int? score,
    int? highScore,
    int? totalSolved,
    int? remainingSeconds,
    bool? isGameOver,
    bool? isFrozen,
    int? shieldCount,
    NumberSystem? numberSystem,
    DifficultyLevel? difficulty,
    int? coins,
    int? streakDays,
    String? activeTheme,
    List<String>? unlockedThemes,
    String? activePowerMessage,
    bool clearPowerMessage = false,
  }) {
    return GameState(
      targetValue: targetValue ?? this.targetValue,
      doorBits: doorBits ?? this.doorBits,
      doorPowers: doorPowers ?? this.doorPowers,
      bitLength: bitLength ?? this.bitLength,
      score: score ?? this.score,
      highScore: highScore ?? this.highScore,
      totalSolved: totalSolved ?? this.totalSolved,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      isGameOver: isGameOver ?? this.isGameOver,
      isFrozen: isFrozen ?? this.isFrozen,
      shieldCount: shieldCount ?? this.shieldCount,
      numberSystem: numberSystem ?? this.numberSystem,
      difficulty: difficulty ?? this.difficulty,
      coins: coins ?? this.coins,
      streakDays: streakDays ?? this.streakDays,
      activeTheme: activeTheme ?? this.activeTheme,
      unlockedThemes: unlockedThemes ?? this.unlockedThemes,
      activePowerMessage: clearPowerMessage
          ? null
          : (activePowerMessage ?? this.activePowerMessage),
    );
  }
}