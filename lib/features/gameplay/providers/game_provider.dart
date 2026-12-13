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

/// Snapshot profil pemain (dipakai untuk data lokal maupun remote).
class _Profile {
  int coins = 0;
  int highScore = 0;
  int totalSolved = 0;
  String theme = 'default';
  List<String> unlocked = ['default'];
  String username = '';
  bool hasProfile = false;

  /// Waktu (ms epoch) terakhir data ini diubah di sisi klien.
  /// Dipakai untuk memilih sumber yang lebih baru (koin/tema/username).
  int updatedAt = 0;

  bool get hasData =>
      coins > 0 ||
      highScore > 0 ||
      totalSolved > 0 ||
      username.isNotEmpty ||
      hasProfile;
}

/// Hasil pembacaan Firestore.
class _Remote {
  bool readOk = false; // true = get users/{uid} berhasil (dokumen ada/tidak)
  bool userDocExists = false;
  bool hasStats = false; // dokumen users punya field statistik
  final _Profile profile = _Profile();
  bool lbExists = false;
  int lbScore = 0;
  String lbUsername = '';
}

class GameNotifier extends StateNotifier<GameState> {
  static const String _tag = '[BB]';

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

  /// true hanya jika users/{uid} sudah PERNAH terbaca sukses untuk akun aktif.
  /// Selama false, kita tidak menulis statistik ke Firestore supaya data asli
  /// tidak tertimpa nilai kecil dari state yang belum ter-load.
  bool _remoteReadOk = false;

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
    unawaited(_bootstrap());
  }

  // ---------------------------------------------------------------------------
  // Util
  // ---------------------------------------------------------------------------

  int _toInt(dynamic value) {
    if (value == null) return 0;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString()) ?? 0;
  }

  int _now() => DateTime.now().millisecondsSinceEpoch;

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

  bool _canUseRemote(User? user) =>
      isFirebaseInitialized && user != null && !user.isAnonymous;

  // ---------------------------------------------------------------------------
  // Bootstrap & sinkronisasi akun
  // ---------------------------------------------------------------------------

  Future<void> _bootstrap() async {
    if (isFirebaseInitialized) {
      final current = FirebaseAuth.instance.currentUser;
      if (current != null) {
        await ensureProfileSynced(force: true);
      }
      _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (user != null) {
          unawaited(ensureProfileSynced(force: false));
        }
      });
    } else {
      await _loadProgressForUid('guest_local', null);
    }
  }

  /// Dipanggil setiap kali LobbyScreen terbuka atau user login.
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
    } catch (e, st) {
      debugPrint('$_tag LOAD FATAL uid=$uidKey: $e\n$st');
    } finally {
      _isLoadingNow = false;
    }
  }

  void resetForLogout() {
    _timer?.cancel();
    _freezeTimer?.cancel();
    _activeUid = null;
    loadedUid = null;
    hasExistingProfile = false;
    _remoteReadOk = false;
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

  // ---------------------------------------------------------------------------
  // Baca data lokal / remote
  // ---------------------------------------------------------------------------

  Future<_Profile> _readLocal(String uidKey) async {
    final p = _Profile();
    try {
      final prefs = await SharedPreferences.getInstance();
      p.coins = _toInt(prefs.get('bb_${uidKey}_coins'));
      p.highScore = _toInt(prefs.get('bb_${uidKey}_high_score'));
      p.totalSolved = _toInt(prefs.get('bb_${uidKey}_total_solved'));
      p.theme = prefs.getString('bb_${uidKey}_active_theme') ?? 'default';
      p.unlocked =
          prefs.getStringList('bb_${uidKey}_unlocked_themes') ?? ['default'];
      if (p.unlocked.isEmpty) p.unlocked = ['default'];
      p.username = prefs.getString('bb_${uidKey}_username') ?? '';
      p.hasProfile = prefs.getBool('bb_${uidKey}_has_profile') ?? false;
      p.updatedAt = _toInt(prefs.get('bb_${uidKey}_updated_at'));
    } catch (e) {
      debugPrint('$_tag ERROR baca lokal uid=$uidKey: $e');
    }
    return p;
  }

  Future<_Remote> _readRemote(String uidKey) async {
    final r = _Remote();
    final sw = Stopwatch()..start();

    try {
      final snap = await FirebaseFirestore.instance
          .collection('users')
          .doc(uidKey)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 12));
      r.readOk = true;
      final data = snap.data();
      if (snap.exists && data != null) {
        r.userDocExists = true;
        r.hasStats = data.containsKey('highScore') ||
            data.containsKey('coins') ||
            data.containsKey('totalSolved');
        r.profile.coins = _toInt(data['coins']);
        r.profile.highScore = _toInt(data['highScore']);
        r.profile.totalSolved = _toInt(data['totalSolved']);
        r.profile.username = (data['username'] ?? '').toString().trim();
        r.profile.theme = (data['activeTheme'] ?? 'default').toString();
        final themes = data['unlockedThemes'];
        if (themes is List && themes.isNotEmpty) {
          r.profile.unlocked = themes.map((e) => e.toString()).toList();
        }
        r.profile.updatedAt = _toInt(data['clientUpdatedAt']);
      }
    } catch (e) {
      debugPrint('$_tag ERROR baca users/$uidKey: $e');
    }

    try {
      final lbDoc = await FirebaseFirestore.instance
          .collection('leaderboard')
          .doc(uidKey)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 12));
      final lbData = lbDoc.data();
      if (lbDoc.exists && lbData != null) {
        r.lbExists = true;
        r.lbUsername = (lbData['username'] ?? '').toString().trim();
        r.lbScore = _toInt(lbData['score']);
      }
    } catch (e) {
      debugPrint('$_tag ERROR baca leaderboard/$uidKey: $e');
    }

    debugPrint(
        '$_tag READ selesai ${sw.elapsedMilliseconds}ms readOk=${r.readOk} hasStats=${r.hasStats} lbExists=${r.lbExists}');
    return r;
  }

  // ---------------------------------------------------------------------------
  // Load + merge
  // ---------------------------------------------------------------------------

  /// Pembacaan pertama tepat setelah login/instal ulang sering gagal sementara
  /// (koneksi Firestore belum siap / token auth belum terpasang). Ulangi
  /// sebentar sebelum menyimpulkan bahwa data pemain memang kosong.
  Future<_Remote> _readRemoteWithRetry(String uidKey) async {
    _Remote r = await _readRemote(uidKey);
    for (int attempt = 1; attempt <= 3; attempt++) {
      // Mencurigakan: gagal baca, atau leaderboard ada tapi statistik tidak ada.
      final bool suspicious = !r.readOk || (!r.hasStats && r.lbExists);
      if (!suspicious || !mounted) break;
      debugPrint(
          '$_tag RETRY baca remote #$attempt (readOk=${r.readOk} hasStats=${r.hasStats} lbExists=${r.lbExists})');
      if (attempt == 1 && mounted && r.lbScore > state.highScore) {
        // Skor dari leaderboard sudah pasti: tampilkan segera tanpa menunggu retry.
        state = state.copyWith(highScore: r.lbScore);
      }
      await Future.delayed(
          Duration(milliseconds: const [0, 400, 1000, 2000][attempt]));
      if (!mounted) break;
      r = await _readRemote(uidKey);
    }
    return r;
  }

  Future<void> _loadProgressForUid(String uidKey, User? user) async {
    _remoteReadOk = false;
    debugPrint(
        '$_tag LOAD start uid=$uidKey anon=${user?.isAnonymous} firebase=$isFirebaseInitialized');

    try {
      final local = await _readLocal(uidKey);
      final bool same = loadedUid == uidKey;

      final bool wantRemote = _canUseRemote(user);
      final _Remote? remote =
          wantRemote ? await _readRemoteWithRetry(uidKey) : null;

      if (!mounted) {
        debugPrint('$_tag LOAD dibatalkan: notifier sudah di-dispose');
        return;
      }

      // "mine" = data milik sisi klien (state saat ini jika akun sama, selain itu lokal).
      final _Profile mine = same
          ? (_Profile()
            ..coins = state.coins
            ..highScore = max(state.highScore, local.highScore)
            ..totalSolved = max(state.totalSolved, local.totalSolved)
            ..theme = state.activeTheme
            ..unlocked = List<String>.from(state.unlockedThemes)
            ..username = state.username
            ..hasProfile = hasExistingProfile || local.hasProfile
            ..updatedAt = local.updatedAt)
          : local;

      final _Profile r = remote?.profile ?? _Profile();
      final bool remoteWins = remote != null &&
          remote.readOk &&
          remote.hasStats &&
          r.updatedAt > local.updatedAt;

      final _Profile winner = remoteWins ? r : mine;
      final _Profile other = remoteWins ? mine : r;

      // highScore & totalSolved: hanya boleh naik.
      final int lbScore = remote?.lbScore ?? 0;
      final int high = max(mine.highScore, max(r.highScore, lbScore));
      final int solved = max(mine.totalSolved, r.totalSolved);

      // coins/tema/username: ikuti sumber yang paling baru.
      final int coins = winner.coins;

      final Set<String> unlockedSet = {
        'default',
        ...mine.unlocked,
        ...r.unlocked,
      };
      final String theme =
          unlockedSet.contains(winner.theme) ? winner.theme : 'default';

      String username = winner.username.trim();
      if (username.isEmpty) username = other.username.trim();
      if (username.isEmpty) username = remote?.lbUsername ?? '';

      final bool accountExists = mine.hasData ||
          (remote?.hasStats ?? false) ||
          (remote?.lbExists ?? false) ||
          username.isNotEmpty ||
          high > 0 ||
          coins > 0;

      if (accountExists && username.isEmpty) {
        username = _defaultUsernameFor(user, uidKey);
      }

      debugPrint('$_tag SYNC uid=$uidKey '
          'remoteOk=${remote?.readOk} userDoc=${remote?.userDocExists} '
          'remoteStats=${remote?.hasStats} remoteWins=$remoteWins '
          'remote(coins=${r.coins} high=${r.highScore} solved=${r.totalSolved} ts=${r.updatedAt}) '
          'lb(exists=${remote?.lbExists} score=$lbScore) '
          'local(coins=${local.coins} high=${local.highScore} solved=${local.totalSolved} ts=${local.updatedAt}) '
          '=> final(coins=$coins high=$high solved=$solved)');

      hasExistingProfile = accountExists;
      state = state.copyWith(
        coins: coins,
        highScore: high,
        totalSolved: solved,
        activeTheme: theme,
        unlockedThemes: unlockedSet.toList(),
        username: username,
      );

      _remoteReadOk = remote?.readOk ?? false;

      if (accountExists) {
        final int useStamp = max(mine.updatedAt, r.updatedAt);
        await _saveLocal(uidKey, useStamp);

        if (remote != null && remote.readOk) {
          final bool needWrite = !remote.hasStats ||
              !remoteWins ||
              high > r.highScore ||
              solved > r.totalSolved;
          if (needWrite) {
            await _writeRemote(uidKey, useStamp);
          }
        }
      }
    } finally {
      loadedUid = uidKey;
    }

    if (state.highScore > 0 || state.username.isNotEmpty) {
      unawaited(syncHighScoreToLeaderboard());
    }
  }

  // ---------------------------------------------------------------------------
  // Simpan
  // ---------------------------------------------------------------------------

  Future<void> _saveLocal(String uidKey, int stamp) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('bb_last_uid', uidKey);
      await prefs.setInt('bb_${uidKey}_coins', state.coins);
      await prefs.setInt('bb_${uidKey}_high_score', state.highScore);
      await prefs.setInt('bb_${uidKey}_total_solved', state.totalSolved);
      await prefs.setString('bb_${uidKey}_active_theme', state.activeTheme);
      await prefs.setStringList(
          'bb_${uidKey}_unlocked_themes', state.unlockedThemes);
      await prefs.setString('bb_${uidKey}_username', state.username);
      await prefs.setInt('bb_${uidKey}_updated_at', stamp);
      if (hasExistingProfile ||
          state.username.isNotEmpty ||
          state.highScore > 0 ||
          state.coins > 0) {
        await prefs.setBool('bb_${uidKey}_has_profile', true);
      }
    } catch (e) {
      debugPrint('$_tag ERROR simpan lokal uid=$uidKey: $e');
    }
  }

  /// Menulis users/{uid} lewat transaksi (selalu membaca dari server):
  /// - highScore & totalSolved tidak pernah diturunkan,
  /// - coins/tema/username hanya menimpa jika stempel klien >= stempel server,
  /// - tema yang sudah dibuka digabung (union).
  Future<void> _writeRemote(String uidKey, int stamp) async {
    final ref = FirebaseFirestore.instance.collection('users').doc(uidKey);
    final myHigh = state.highScore;
    final mySolved = state.totalSolved;
    final myCoins = state.coins;
    final myTheme = state.activeTheme;
    final myUsername = state.username;
    final myUnlocked = List<String>.from(state.unlockedThemes);

    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        final snap = await tx.get(ref);
        final data = snap.data();
        final bool srvHasStats = data != null &&
            (data.containsKey('highScore') ||
                data.containsKey('coins') ||
                data.containsKey('totalSolved'));
        final int srvHigh = _toInt(data?['highScore']);
        final int srvSolved = _toInt(data?['totalSolved']);
        final int srvStamp = _toInt(data?['clientUpdatedAt']);

        final Set<String> themes = {'default', ...myUnlocked};
        final srvThemes = data?['unlockedThemes'];
        if (srvThemes is List) {
          themes.addAll(srvThemes.map((e) => e.toString()));
        }

        final bool oursIsNewer = !srvHasStats || stamp >= srvStamp;
        final out = <String, dynamic>{
          'uid': uidKey,
          'highScore': max(myHigh, srvHigh),
          'totalSolved': max(mySolved, srvSolved),
          'unlockedThemes': themes.toList(),
          'updatedAt': FieldValue.serverTimestamp(),
        };
        if (oursIsNewer) {
          out['coins'] = myCoins;
          out['activeTheme'] = myTheme;
          out['clientUpdatedAt'] = stamp;
          if (myUsername.isNotEmpty) out['username'] = myUsername;
        } else {
          debugPrint(
              '$_tag SAVE: data server lebih baru (ts=$srvStamp > $stamp), coins/tema server dipertahankan');
        }
        tx.set(ref, out, SetOptions(merge: true));
      }).timeout(const Duration(seconds: 15));
      debugPrint(
          '$_tag SAVE ok users/$uidKey high=$myHigh coins=$myCoins solved=$mySolved ts=$stamp');
    } on TimeoutException {
      debugPrint('$_tag SAVE timeout users/$uidKey');
    } catch (e) {
      debugPrint('$_tag ERROR SAVE users/$uidKey: $e');
    }
  }

  Future<void> _saveProgress() async {
    final user =
        isFirebaseInitialized ? FirebaseAuth.instance.currentUser : null;
    final uidKey = _resolveUid(user);

    hasExistingProfile = true;
    final stamp = _now();
    await _saveLocal(uidKey, stamp);

    if (!_canUseRemote(user)) {
      debugPrint(
          '$_tag SAVE lokal saja uid=$uidKey (guest/anonymous atau Firebase nonaktif)');
      return;
    }

    if (!_remoteReadOk) {
      // Jangan menimpa data remote sebelum pernah berhasil membacanya.
      debugPrint(
          '$_tag SAVE ditahan: users/$uidKey belum pernah terbaca, sinkron ulang dulu');
      await ensureProfileSynced(force: true);
      return;
    }

    await _writeRemote(uidKey, stamp);
  }

  Future<void> setUsername(String newName) async {
    final cleaned = newName.trim();
    if (cleaned.isEmpty) return;

    final user =
        isFirebaseInitialized ? FirebaseAuth.instance.currentUser : null;
    final uidKey = _resolveUid(user);

    hasExistingProfile = true;
    state = state.copyWith(username: cleaned);
    await _saveProgress();

    await _leaderboardService.submitScore(
      userId: uidKey,
      username: cleaned,
      score: max(state.score, state.highScore),
    );
  }

  // ---------------------------------------------------------------------------
  // Pengaturan game
  // ---------------------------------------------------------------------------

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

    unawaited(_saveProgress());
    unawaited(syncHighScoreToLeaderboard());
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

    final int penaltyTime = state.difficulty == DifficultyLevel.hard ? 10 : 5;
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
      unawaited(_saveProgress());
      unawaited(syncHighScoreToLeaderboard());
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
    unawaited(_saveProgress());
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
      unawaited(_saveProgress());
      return true;
    }
    return false;
  }

  void selectTheme(String themeId) {
    if (state.unlockedThemes.contains(themeId)) {
      state = state.copyWith(activeTheme: themeId);
      unawaited(_saveProgress());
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
        unawaited(_saveProgress());
        unawaited(syncHighScoreToLeaderboard());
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