import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/services/audio_service.dart';
import '../../../../main.dart';
import '../../leaderboard/data/leaderboard_service.dart';
import '../domain/game_state.dart';

class GameNotifier extends StateNotifier<GameState> {
  Timer? _timer;
  Timer? _freezeTimer;
  StreamSubscription<User?>? _authSub;
  final Random _random = Random();
  final LeaderboardService _leaderboardService = LeaderboardService();
  bool _isPaused = false;
  bool _hasPlayedRecordThisMatch = false;

  String? _activeUid;
  String? loadedUid;
  bool hasExistingProfile = false;
  bool _isLoadingNow = false;

  GameNotifier()
      : super(
          GameState(
            targetValue: 5,
            doorBits: List.filled(5, 0),
            doorPowers: List.filled(5, PowerType.none),
            bitLength: 5,
            score: 0,
            highScore: 0,
            totalSolved: 0,
            remainingSeconds: 60,
            isGameOver: false,
            numberSystem: NumberSystem.decimal,
            difficulty: DifficultyLevel.tutorial,
            coins: 0,
            streakDays: 1,
            activeTheme: 'default',
            unlockedThemes: const ['default'],
            username: '',
          ),
        ) {
    _bootstrap();
  }

  int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  Future<void> _bootstrap() async {
    await _loadLastKnownLocal();

    if (isFirebaseInitialized) {
      final current = FirebaseAuth.instance.currentUser;
      if (current != null) {
        await ensureProfileSynced(force: true);
      }
      _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user != null) {
          ensureProfileSynced(force: false);
        }
      });
    } else {
      await _loadProgressForUid('guest_local', null);
    }
  }

  /// Dipanggil setiap kali LobbyScreen terbuka atau user login
  Future<void> ensureProfileSynced({bool force = false}) async {
    if (!isFirebaseInitialized) {
      await _loadProgressForUid('guest_local', null);
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final uidKey = _resolveUid(user);
    if (_isLoadingNow) return;
    if (!force && _activeUid == uidKey && loadedUid == uidKey) return;

    if (_activeUid != null && _activeUid != uidKey) {
      state = state.copyWith(
        score: 0,
        coins: 0,
        highScore: 0,
        totalSolved: 0,
        activeTheme: 'default',
        unlockedThemes: const ['default'],
        username: '',
        isGameOver: false,
        clearPowerMessage: true,
      );
    }

    _activeUid = uidKey;
    _isLoadingNow = true;
    try {
      await _loadProgressForUid(uidKey, user);
    } finally {
      _isLoadingNow = false;
    }
  }

  Future<void> _loadLastKnownLocal() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastUid = prefs.getString('bb_last_uid');
      if (lastUid == null || lastUid.isEmpty) return;

      final coins = _toInt(prefs.get('bb_${lastUid}_coins'));
      final high = _toInt(prefs.get('bb_${lastUid}_high_score'));
      final solved = _toInt(prefs.get('bb_${lastUid}_total_solved'));
      final theme = prefs.getString('bb_${lastUid}_active_theme') ?? 'default';
      final unlocked =
          prefs.getStringList('bb_${lastUid}_unlocked_themes') ?? ['default'];
      final uname = prefs.getString('bb_${lastUid}_username') ?? '';

      if (!mounted) return;
      if (coins > 0 || high > 0 || solved > 0 || uname.isNotEmpty) {
        hasExistingProfile = true;
        state = state.copyWith(
          coins: max(state.coins, coins),
          highScore: max(state.highScore, high),
          totalSolved: max(state.totalSolved, solved),
          activeTheme: theme,
          unlockedThemes: unlocked.isEmpty ? ['default'] : unlocked,
          username: uname.isNotEmpty ? uname : state.username,
        );
      }
    } catch (e) {
      debugPrint('Bootstrap local load error: $e');
    }
  }

  String _resolveUid(User? user) {
    if (user != null && user.uid.isNotEmpty) return user.uid;
    return 'guest_local';
  }

  String _defaultUsernameFor(User? user, String uidKey) {
    if (user?.displayName != null && user!.displayName!.trim().isNotEmpty) {
      return user.displayName!.trim();
    }
    if (user?.email != null && user!.email!.contains('@')) {
      return user.email!.split('@').first;
    }
    return 'Player_${uidKey.substring(0, min(5, uidKey.length))}';
  }

  void resetForLogout() {
    _timer?.cancel();
    _freezeTimer?.cancel();
    _activeUid = null;
    loadedUid = null;
    hasExistingProfile = false;
    state = state.copyWith(
      score: 0,
      coins: 0,
      highScore: 0,
      totalSolved: 0,
      activeTheme: 'default',
      unlockedThemes: const ['default'],
      username: '',
      isGameOver: false,
      clearPowerMessage: true,
    );
  }

  Future<void> _loadProgressForUid(String uidKey, User? user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('bb_last_uid', uidKey);

      int savedCoins = _toInt(prefs.get('bb_${uidKey}_coins'));
      int savedHighScore = _toInt(prefs.get('bb_${uidKey}_high_score'));
      int savedTotalSolved = _toInt(prefs.get('bb_${uidKey}_total_solved'));
      String savedTheme =
          prefs.getString('bb_${uidKey}_active_theme') ?? 'default';
      List<String> savedUnlocked =
          prefs.getStringList('bb_${uidKey}_unlocked_themes') ?? ['default'];
      String savedUsername = prefs.getString('bb_${uidKey}_username') ?? '';
      bool savedHasProfile = prefs.getBool('bb_${uidKey}_has_profile') ?? false;

      final emailKey = user?.email?.toLowerCase().trim();
      if (emailKey != null && emailKey.isNotEmpty) {
        savedCoins = max(
          savedCoins,
          _toInt(prefs.get('bb_email_${emailKey}_coins')),
        );
        savedHighScore = max(
          savedHighScore,
          _toInt(prefs.get('bb_email_${emailKey}_high_score')),
        );
        savedTotalSolved = max(
          savedTotalSolved,
          _toInt(prefs.get('bb_email_${emailKey}_total_solved')),
        );
        if (savedUsername.isEmpty) {
          savedUsername =
              prefs.getString('bb_email_${emailKey}_username') ?? '';
        }
        if (!savedHasProfile) {
          savedHasProfile =
              prefs.getBool('bb_email_${emailKey}_has_profile') ?? false;
        }
      }

      if (savedUsername.isNotEmpty || savedHighScore > 0 || savedCoins > 0) {
        savedHasProfile = true;
      }

      if (!mounted) return;

      hasExistingProfile = hasExistingProfile || savedHasProfile;
      state = state.copyWith(
        coins: max(state.coins, savedCoins),
        highScore: max(state.highScore, savedHighScore),
        totalSolved: max(state.totalSolved, savedTotalSolved),
        activeTheme: savedTheme,
        unlockedThemes: savedUnlocked.isEmpty ? ['default'] : savedUnlocked,
        username: savedUsername.isNotEmpty ? savedUsername : state.username,
      );

      if (isFirebaseInitialized && user != null && !user.isAnonymous) {
        int remoteCoins = 0;
        int remoteHigh = 0;
        int remoteSolved = 0;
        String remoteUsername = '';
        String remoteTheme = 'default';
        List<String> remoteThemes = const ['default'];
        bool userDocExists = false;

        int lbScore = 0;
        String lbUsername = '';
        bool lbDocExists = false;

        try {
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(uidKey)
              .get()
              .timeout(const Duration(seconds: 12));
          if (userDoc.exists && userDoc.data() != null) {
            userDocExists = true;
            final data = userDoc.data()!;
            remoteCoins = _toInt(data['coins']);
            remoteHigh = _toInt(data['highScore']);
            remoteSolved = _toInt(data['totalSolved']);
            remoteUsername = (data['username'] ?? '').toString().trim();
            remoteTheme = (data['activeTheme'] ?? 'default').toString();
            remoteThemes = List<String>.from(
                data['unlockedThemes'] ?? const ['default']);
          }
        } catch (e) {
          debugPrint('Firestore users fetch error: $e');
        }

        try {
          final lbDoc = await FirebaseFirestore.instance
              .collection('leaderboard')
              .doc(uidKey)
              .get()
              .timeout(const Duration(seconds: 12));
          if (lbDoc.exists && lbDoc.data() != null) {
            lbDocExists = true;
            final lbData = lbDoc.data()!;
            lbUsername = (lbData['username'] ?? '').toString().trim();
            lbScore = _toInt(lbData['score']);
          }
        } catch (e) {
          debugPrint('Firestore leaderboard fetch error: $e');
        }

        if (!mounted) return;

        final mergedUnlocked = <String>{
          ...state.unlockedThemes,
          ...savedUnlocked,
          ...remoteThemes,
          'default',
        }.toList();

        String finalUsername = state.username.isNotEmpty
            ? state.username
            : (savedUsername.isNotEmpty
                ? savedUsername
                : (remoteUsername.isNotEmpty ? remoteUsername : lbUsername));

        final finalHighScore = max(
          state.highScore,
          max(savedHighScore, max(remoteHigh, lbScore)),
        );

        int finalCoins = max(state.coins, max(savedCoins, remoteCoins));
        if (finalCoins == 0 && finalHighScore > 0) {
          finalCoins = finalHighScore ~/ 5;
        }

        int finalTotalSolved =
            max(state.totalSolved, max(savedTotalSolved, remoteSolved));
        if (finalTotalSolved == 0 && finalHighScore > 0) {
          finalTotalSolved = max(1, finalHighScore ~/ 10);
        }

        final finalTheme = state.activeTheme != 'default'
            ? state.activeTheme
            : (savedTheme != 'default' ? savedTheme : remoteTheme);

        final bool accountExists = hasExistingProfile ||
            savedHasProfile ||
            userDocExists ||
            lbDocExists ||
            finalUsername.isNotEmpty ||
            finalHighScore > 0 ||
            finalCoins > 0;

        if (accountExists && finalUsername.isEmpty) {
          finalUsername = _defaultUsernameFor(user, uidKey);
        }

        hasExistingProfile = accountExists;
        state = state.copyWith(
          coins: finalCoins,
          highScore: finalHighScore,
          totalSolved: finalTotalSolved,
          activeTheme: finalTheme,
          unlockedThemes: mergedUnlocked,
          username: finalUsername,
        );

        await _saveLocalOnly(uidKey, user, markHasProfile: accountExists);

        if (accountExists) {
          try {
            await FirebaseFirestore.instance
                .collection('users')
                .doc(uidKey)
                .set({
              'username': finalUsername,
              'coins': finalCoins,
              'highScore': finalHighScore,
              'totalSolved': finalTotalSolved,
              'activeTheme': finalTheme,
              'unlockedThemes': mergedUnlocked,
              'updatedAt': FieldValue.serverTimestamp(),
            }, SetOptions(merge: true)).timeout(const Duration(seconds: 10));
          } catch (e) {
            debugPrint('Firestore user sync error: $e');
          }
        }
      }
    } finally {
      loadedUid = uidKey;
    }

    if (state.highScore > 0 || state.username.isNotEmpty) {
      syncHighScoreToLeaderboard();
    }
  }

  Future<void> setUsername(String newName) async {
    final cleaned = newName.trim();
    if (cleaned.isEmpty) return;

    final user =
        isFirebaseInitialized ? FirebaseAuth.instance.currentUser : null;
    final uidKey = _resolveUid(user);

    hasExistingProfile = true;
    state = state.copyWith(username: cleaned);
    await _saveLocalOnly(uidKey, user, markHasProfile: true);

    if (isFirebaseInitialized && user != null && !user.isAnonymous) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(uidKey).set({
          'username': cleaned,
          'coins': state.coins,
          'highScore': state.highScore,
          'totalSolved': state.totalSolved,
          'activeTheme': state.activeTheme,
          'unlockedThemes': state.unlockedThemes,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)).timeout(const Duration(seconds: 8));
      } catch (e) {
        debugPrint('Firestore username save error: $e');
      }
    }

    await _leaderboardService.submitScore(
      userId: uidKey,
      username: cleaned,
      score: max(state.score, state.highScore),
    );
  }

  Future<void> _saveLocalOnly(
    String uidKey,
    User? user, {
    bool markHasProfile = false,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('bb_last_uid', uidKey);
    await prefs.setInt('bb_${uidKey}_coins', state.coins);
    await prefs.setInt('bb_${uidKey}_high_score', state.highScore);
    await prefs.setInt('bb_${uidKey}_total_solved', state.totalSolved);
    await prefs.setString('bb_${uidKey}_active_theme', state.activeTheme);
    await prefs.setStringList(
        'bb_${uidKey}_unlocked_themes', state.unlockedThemes);
    await prefs.setString('bb_${uidKey}_username', state.username);

    final hasProfile = markHasProfile ||
        hasExistingProfile ||
        state.username.isNotEmpty ||
        state.highScore > 0 ||
        state.coins > 0;
    if (hasProfile) {
      await prefs.setBool('bb_${uidKey}_has_profile', true);
    }

    final emailKey = user?.email?.toLowerCase().trim();
    if (emailKey != null && emailKey.isNotEmpty) {
      await prefs.setInt('bb_email_${emailKey}_coins', state.coins);
      await prefs.setInt('bb_email_${emailKey}_high_score', state.highScore);
      await prefs.setInt('bb_email_${emailKey}_total_solved', state.totalSolved);
      await prefs.setString('bb_email_${emailKey}_username', state.username);
      if (hasProfile) {
        await prefs.setBool('bb_email_${emailKey}_has_profile', true);
      }
    }
  }

  Future<void> _saveProgress() async {
    final user =
        isFirebaseInitialized ? FirebaseAuth.instance.currentUser : null;
    final uidKey = _resolveUid(user);

    hasExistingProfile = true;
    await _saveLocalOnly(uidKey, user, markHasProfile: true);

    if (isFirebaseInitialized && user != null && !user.isAnonymous) {
      try {
        await FirebaseFirestore.instance.collection('users').doc(uidKey).set({
          if (state.username.isNotEmpty) 'username': state.username,
          'coins': state.coins,
          'highScore': state.highScore,
          'totalSolved': state.totalSolved,
          'activeTheme': state.activeTheme,
          'unlockedThemes': state.unlockedThemes,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true)).timeout(const Duration(seconds: 8));
      } catch (e) {
        debugPrint('Firestore user save error: $e');
      }
    }
  }

  void setNumberSystem(NumberSystem system) {
    if (state.numberSystem == system) return;
    AudioService.playTapSFX();
    state = state.copyWith(numberSystem: system);
  }

  void setDifficulty(DifficultyLevel difficulty) {
    if (state.difficulty == difficulty) return;
    AudioService.playTapSFX();
    state = state.copyWith(difficulty: difficulty);
  }

  void pauseTimer() {
    _isPaused = true;
    AudioService.stopWarning();
  }

  void resumeTimer() {
    _isPaused = false;
    AudioService.updateCountdownWarning(
      state.remainingSeconds,
      isActive: !state.isTutorial && !state.isFrozen && !state.isGameOver,
    );
  }

  void stopGame() {
    _timer?.cancel();
    _freezeTimer?.cancel();
    _isPaused = false;
    AudioService.stopWarning();
  }

  void startNewGame() {
    _timer?.cancel();
    _freezeTimer?.cancel();
    _isPaused = false;
    _hasPlayedRecordThisMatch = false;
    AudioService.stopWarning();
    AudioService.ensureBGMStarted();

    final bitLen = _getBitLength(state.numberSystem, state.difficulty);
    final initialBits = List<int>.filled(bitLen, 0);
    final target = _generateTarget(state.numberSystem, bitLen);
    final powers = state.difficulty == DifficultyLevel.hard
        ? _generateDoorPowers(bitLen, target)
        : List<PowerType>.filled(bitLen, PowerType.none);

    state = state.copyWith(
      targetValue: target,
      doorBits: initialBits,
      doorPowers: powers,
      bitLength: bitLen,
      score: 0,
      remainingSeconds: state.isTutorial ? 0 : 60,
      isGameOver: false,
      isFrozen: false,
      shieldCount: 0,
      clearPowerMessage: true,
    );

    if (!state.isTutorial) {
      _startTimer();
    }
  }

  List<PowerType> _generateDoorPowers(int bitLen, int target) {
    final List<PowerType> powers = List.filled(bitLen, PowerType.none);
    const List<PowerType> availablePowers = [
      PowerType.superTime,
      PowerType.freezeTime,
      PowerType.doubleScore,
      PowerType.shield,
      PowerType.ultimate,
    ];

    final List<int> activeTargetIndices = [];
    for (int i = 0; i < bitLen; i++) {
      final bitMask = 1 << (bitLen - 1 - i);
      if ((target & bitMask) != 0) {
        activeTargetIndices.add(i);
      }
    }

    if (activeTargetIndices.isNotEmpty) {
      activeTargetIndices.shuffle(_random);
      powers[activeTargetIndices.first] =
          availablePowers[_random.nextInt(availablePowers.length)];
    }

    final List<int> remainingIndices = List.generate(bitLen, (i) => i)
      ..removeWhere((i) => powers[i] != PowerType.none)
      ..shuffle(_random);
    if (remainingIndices.isNotEmpty) {
      powers[remainingIndices.first] =
          availablePowers[_random.nextInt(availablePowers.length)];
    }

    return powers;
  }

  void toggleBit(int index) {
    if (state.isGameOver) return;

    AudioService.playTapSFX();

    final newBits = List<int>.from(state.doorBits);
    newBits[index] = newBits[index] == 0 ? 1 : 0;

    state = state.copyWith(
      doorBits: newBits,
      clearPowerMessage: true,
    );
    _checkAnswer();
  }

  int getCurrentBitSum() {
    int sum = 0;
    for (int i = 0; i < state.doorBits.length; i++) {
      if (state.doorBits[i] == 1) {
        final power = state.doorBits.length - 1 - i;
        sum += (1 << power);
      }
    }
    return sum;
  }

  void _checkAnswer() {
    final currentSum = getCurrentBitSum();

    if (currentSum == state.targetValue) {
      _onCorrectAnswer();
    } else if (currentSum > state.targetValue) {
      _onWrongAnswer(currentSum);
    }
  }

  void _onCorrectAnswer() {
    int bonusTime = state.isTutorial ? 0 : 5;
    int earnedScore = state.isTutorial
        ? 5
        : (state.difficulty == DifficultyLevel.hard ? 20 : 10);
    int earnedCoins = state.isTutorial
        ? 1
        : (state.difficulty == DifficultyLevel.hard ? 4 : 2);
    String? powerMessage;
    int currentShields = state.shieldCount;
    bool triggeredPower = false;

    if (state.difficulty == DifficultyLevel.hard) {
      for (int i = 0; i < state.doorBits.length; i++) {
        if (state.doorBits[i] == 1) {
          final power = state.doorPowers[i];
          switch (power) {
            case PowerType.superTime:
              bonusTime += 10;
              powerMessage = '⚡ SUPER TIME! (+10 Detik)';
              triggeredPower = true;
              break;
            case PowerType.freezeTime:
              _activateFreezeTime();
              powerMessage = '❄️ FREEZE TIME! (Waktu Berhenti 10 Detik)';
              triggeredPower = true;
              break;
            case PowerType.doubleScore:
              earnedScore *= 2;
              powerMessage = '✨ DOUBLE SCORE! (+$earnedScore Poin)';
              triggeredPower = true;
              break;
            case PowerType.shield:
              currentShields = 3;
              powerMessage = '🛡️ SHIELD AKTIF! (Kebal 3x Kesalahan)';
              triggeredPower = true;
              break;
            case PowerType.ultimate:
              bonusTime += 10;
              earnedScore *= 2;
              powerMessage = '👑 ULTIMATE! (+10 Detik & 2x Skor)';
              triggeredPower = true;
              break;
            case PowerType.none:
              break;
          }
        }
      }
    } else if (state.isTutorial) {
      powerMessage = 'TEPAT SEKALI! +1 Koin Latihan';
    }

    final newScore = state.score + earnedScore;
    final bool isBeatHighScore = newScore > state.highScore;
    final bool isNewRecord =
        isBeatHighScore && state.highScore > 0 && !_hasPlayedRecordThisMatch;
    final newHighScore = max(state.highScore, newScore);
    final newTotalSolved = state.totalSolved + 1;
    final newCoins = state.coins + earnedCoins;
    final bitLen = state.bitLength;
    final newTarget = _generateTarget(state.numberSystem, bitLen);
    final newPowers = state.difficulty == DifficultyLevel.hard
        ? _generateDoorPowers(bitLen, newTarget)
        : List<PowerType>.filled(bitLen, PowerType.none);
    final updatedTime =
        state.isTutorial ? 0 : state.remainingSeconds + bonusTime;

    if (isNewRecord) {
      _hasPlayedRecordThisMatch = true;
      powerMessage = '🏆 REKOR BARU! $newScore Poin';
      AudioService.playCorrectWithBonusSFX();
    } else if (triggeredPower) {
      AudioService.playCorrectWithBonusSFX();
    } else {
      AudioService.playCorrectSFX();
    }

    state = state.copyWith(
      score: newScore,
      highScore: newHighScore,
      totalSolved: newTotalSolved,
      coins: newCoins,
      targetValue: newTarget,
      doorBits: List.filled(bitLen, 0),
      doorPowers: newPowers,
      remainingSeconds: updatedTime,
      shieldCount: currentShields,
      activePowerMessage: powerMessage,
    );

    AudioService.updateCountdownWarning(
      updatedTime,
      isActive: !state.isTutorial && !state.isFrozen && !_isPaused,
    );

    _saveProgress();
    syncHighScoreToLeaderboard();
  }

  void _activateFreezeTime() {
    _freezeTimer?.cancel();
    AudioService.stopWarning();
    state = state.copyWith(isFrozen: true);
    _freezeTimer = Timer(const Duration(seconds: 10), () {
      if (mounted) {
        state = state.copyWith(isFrozen: false);
        AudioService.updateCountdownWarning(
          state.remainingSeconds,
          isActive: !state.isTutorial && !_isPaused && !state.isGameOver,
        );
      }
    });
  }

  void _onWrongAnswer(int currentSum) {
    AudioService.playWrongSFX();

    if (state.isTutorial) {
      state = state.copyWith(
        doorBits: List.filled(state.bitLength, 0),
        activePowerMessage:
            'Kelebihan ($currentSum > ${state.targetValue})! Pintu di-reset, coba lagi.',
      );
      return;
    }

    if (state.shieldCount > 0) {
      final updatedShield = state.shieldCount - 1;
      state = state.copyWith(
        shieldCount: updatedShield,
        doorBits: List.filled(state.bitLength, 0),
        activePowerMessage: updatedShield > 0
            ? '🛡️ SHIELD MELINDUNGI! (Sisa $updatedShield x)'
            : '🛡️ SHIELD HABIS!',
      );
      return;
    }

    final int penaltyTime =
        state.difficulty == DifficultyLevel.hard ? 10 : 5;
    final updatedTime = max(0, state.remainingSeconds - penaltyTime);
    final bool gameOver = updatedTime <= 0;

    state = state.copyWith(
      remainingSeconds: updatedTime,
      doorBits: List.filled(state.bitLength, 0),
      isGameOver: gameOver,
      activePowerMessage: 'Salah! -$penaltyTime Detik',
    );

    if (gameOver) {
      _timer?.cancel();
      AudioService.playGameOverSFX();
      syncHighScoreToLeaderboard();
    } else {
      AudioService.updateCountdownWarning(
        updatedTime,
        isActive: !state.isTutorial && !state.isFrozen && !_isPaused,
      );
    }
  }

  Future<void> syncHighScoreToLeaderboard() async {
    final user =
        isFirebaseInitialized ? FirebaseAuth.instance.currentUser : null;
    final uidKey = _resolveUid(user);

    final bestScore = max(state.score, state.highScore);
    final name = state.username.isNotEmpty
        ? state.username
        : _defaultUsernameFor(user, uidKey);

    if (bestScore <= 0 && state.username.isEmpty) return;

    await _leaderboardService.submitScore(
      userId: uidKey,
      username: name,
      score: bestScore,
    );
  }

  void addCoins(int amount) {
    state = state.copyWith(coins: state.coins + amount);
    _saveProgress();
  }

  bool buyTheme(String themeId, int price) {
    if (state.coins >= price && !state.unlockedThemes.contains(themeId)) {
      final updatedUnlocked = List<String>.from(state.unlockedThemes)
        ..add(themeId);
      state = state.copyWith(
        coins: state.coins - price,
        unlockedThemes: updatedUnlocked,
        activeTheme: themeId,
      );
      _saveProgress();
      return true;
    }
    return false;
  }

  void selectTheme(String themeId) {
    if (state.unlockedThemes.contains(themeId)) {
      state = state.copyWith(activeTheme: themeId);
      _saveProgress();
    }
  }

  int _getBitLength(NumberSystem system, DifficultyLevel difficulty) {
    if (system == NumberSystem.decimal) {
      return difficulty == DifficultyLevel.hard ? 6 : 5;
    } else {
      return difficulty == DifficultyLevel.hard ? 8 : 4;
    }
  }

  int _generateTarget(NumberSystem system, int bitLen) {
    if (system == NumberSystem.hexadecimal && bitLen == 8) {
      return _random.nextInt(240) + 16;
    }
    final int maxVal = (1 << bitLen) - 1;
    return _random.nextInt(maxVal) + 1;
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state.isFrozen || state.isTutorial || _isPaused) return;

      if (state.remainingSeconds > 1) {
        final nextSec = state.remainingSeconds - 1;
        state = state.copyWith(remainingSeconds: nextSec);
        AudioService.updateCountdownWarning(nextSec, isActive: true);
      } else {
        _timer?.cancel();
        AudioService.playGameOverSFX();
        state = state.copyWith(remainingSeconds: 0, isGameOver: true);
        syncHighScoreToLeaderboard();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _freezeTimer?.cancel();
    _authSub?.cancel();
    AudioService.stopWarning();
    super.dispose();
  }
}

final gameProvider = StateNotifierProvider<GameNotifier, GameState>((ref) {
  return GameNotifier();
});