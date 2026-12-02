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
  final String? activePowerMessage;
  final NumberSystem numberSystem;
  final DifficultyLevel difficulty;
  final int coins;
  final int streakDays;
  final String activeTheme;
  final List<String> unlockedThemes;
  final String username;

  const GameState({
    required this.targetValue,
    required this.doorBits,
    required this.doorPowers,
    required this.bitLength,
    required this.score,
    required this.highScore,
    required this.totalSolved,
    required this.remainingSeconds,
    required this.isGameOver,
    this.isFrozen = false,
    this.shieldCount = 0,
    this.activePowerMessage,
    required this.numberSystem,
    required this.difficulty,
    required this.coins,
    required this.streakDays,
    required this.activeTheme,
    required this.unlockedThemes,
    this.username = '',
  });

  bool get isTutorial => difficulty == DifficultyLevel.tutorial;
  bool get isHard => difficulty == DifficultyLevel.hard;

  Color get themeAccentColor {
    switch (activeTheme) {
      case 'cyber_pink':
        return AppColors.secondaryNeon;
      case 'gold_matrix':
        return AppColors.accentYellow;
      case 'ice_blue':
        return Colors.cyanAccent;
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
    String? activePowerMessage,
    bool clearPowerMessage = false,
    NumberSystem? numberSystem,
    DifficultyLevel? difficulty,
    int? coins,
    int? streakDays,
    String? activeTheme,
    List<String>? unlockedThemes,
    String? username,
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
      activePowerMessage: clearPowerMessage
          ? null
          : (activePowerMessage ?? this.activePowerMessage),
      numberSystem: numberSystem ?? this.numberSystem,
      difficulty: difficulty ?? this.difficulty,
      coins: coins ?? this.coins,
      streakDays: streakDays ?? this.streakDays,
      activeTheme: activeTheme ?? this.activeTheme,
      unlockedThemes: unlockedThemes ?? this.unlockedThemes,
      username: username ?? this.username,
    );
  }
}