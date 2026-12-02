import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/constants/app_colors.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../main.dart';
import '../../diagnostic/presentation/quick_reference_sheet.dart';
import '../../gameplay/domain/game_state.dart';
import '../../gameplay/presentation/game_screen.dart';
import '../../gameplay/presentation/widgets/tutorial_dialog.dart';
import '../../gameplay/providers/game_provider.dart';
import '../../leaderboard/presentation/leaderboard_screen.dart';
import '../../pvp_battle/presentation/pvp_screen.dart';
import '../../shop/presentation/shop_screen.dart';

class LobbyScreen extends ConsumerStatefulWidget {
  const LobbyScreen({super.key});

  @override
  ConsumerState<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends ConsumerState<LobbyScreen> {
  bool _isMuted = AudioService.isMuted;
  bool _checkedUsernamePrompt = false;
  bool _isUsernameDialogOpen = false;

  @override
  void initState() {
    super.initState();
    AudioService.playBGM();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _promptUsernameIfNeeded();
    });
  }

  Future<void> _promptUsernameIfNeeded() async {
    if (_checkedUsernamePrompt || !mounted) return;
    _checkedUsernamePrompt = true;

    // Tunggu sampai data lokal & Firestore selesai dimuat penuh (maksimal 6 detik)
    for (int i = 0; i < 60; i++) {
      if (ref.read(gameProvider.notifier).isProfileLoaded) break;
      await Future.delayed(const Duration(milliseconds: 100));
    }
    if (!mounted) return;

    // Hanya tampilkan popup username jika akun benar-benar baru / belum punya username
    final gameState = ref.read(gameProvider);
    if (gameState.username.trim().isEmpty) {
      final user =
          isFirebaseInitialized ? FirebaseAuth.instance.currentUser : null;
      final suggestion = (user?.displayName != null &&
              user!.displayName!.trim().isNotEmpty)
          ? user.displayName!.trim()
          : (user?.email != null && user!.email!.contains('@')
              ? user.email!.split('@').first
              : '');
      _showUsernameDialog(initialValue: suggestion);
    }
  }

  Future<void> _showUsernameDialog({String initialValue = ''}) async {
    if (_isUsernameDialogOpen) return;
    _isUsernameDialogOpen = true;

    final controller = TextEditingController(text: initialValue);
    final accentColor = ref.read(gameProvider).themeAccentColor;

    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: accentColor, width: 1.5),
          ),
          title: Text(
            'ATUR USERNAME PEMAIN',
            style: TextStyle(
              color: accentColor,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Username ini akan ditampilkan pada Global Leaderboard saat kamu mencetak skor.',
                style: TextStyle(color: Colors.white70, fontSize: 12.5),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: controller,
                maxLength: 18,
                autofocus: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Contoh: DeniBlitz',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: AppColors.background,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text(
                'BATAL',
                style: TextStyle(color: Colors.white54),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accentColor,
                foregroundColor: Colors.black,
              ),
              onPressed: () {
                final text = controller.text.trim();
                if (text.isEmpty) return;

                Navigator.of(dialogContext).pop();
                ref.read(gameProvider.notifier).setUsername(text);

                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Username "$text" berhasil disimpan!'),
                      backgroundColor: Colors.green.shade700,
                      duration: const Duration(seconds: 2),
                    ),
                  );
                }
              },
              child: const Text(
                'SIMPAN USERNAME',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        );
      },
    );

    _isUsernameDialogOpen = false;
  }

  Future<void> _showSettingsDialog() async {
    final accentColor = ref.read(gameProvider).themeAccentColor;
    final currentUsername = ref.read(gameProvider).username;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: accentColor, width: 1.5),
              ),
              title: Row(
                children: [
                  Icon(Icons.settings, color: accentColor, size: 22),
                  const SizedBox(width: 8),
                  Text(
                    'PENGATURAN',
                    style: TextStyle(
                      color: accentColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SwitchListTile(
                      activeThumbColor: accentColor,
                      secondary: Icon(
                        _isMuted ? Icons.volume_off : Icons.volume_up,
                        color: accentColor,
                      ),
                      title: const Text(
                        'Musik & Efek Suara',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                      subtitle: Text(
                        _isMuted ? 'Suara nonaktif' : 'Suara aktif',
                        style: const TextStyle(
                          color: Colors.white54,
                          fontSize: 12,
                        ),
                      ),
                      value: !_isMuted,
                      onChanged: (_) async {
                        await AudioService.toggleMute();
                        setDialogState(() {
                          _isMuted = AudioService.isMuted;
                        });
                        if (mounted) {
                          setState(() {
                            _isMuted = AudioService.isMuted;
                          });
                        }
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    tileColor: AppColors.background,
                    leading: Icon(Icons.person_outline, color: accentColor),
                    title: const Text(
                      'Ubah Username Leaderboard',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                    subtitle: Text(
                      currentUsername.isNotEmpty
                          ? currentUsername
                          : 'Belum diatur',
                      style: const TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                      ),
                    ),
                    trailing: const Icon(Icons.chevron_right,
                        color: Colors.white54),
                    onTap: () {
                      Navigator.of(dialogContext).pop();
                      _showUsernameDialog(initialValue: currentUsername);
                    },
                  ),
                ],
              ),
              actions: [
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentColor,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text(
                    'TUTUP',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _showPvpSetupDialog() async {
    NumberSystem selectedSystem = NumberSystem.decimal;
    DifficultyLevel selectedDiff = DifficultyLevel.normal;
    final accentColor = ref.read(gameProvider).themeAccentColor;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: AppColors.accentYellow, width: 1.5),
              ),
              title: const Text(
                'PENGATURAN MODE PvP',
                style: TextStyle(
                  color: AppColors.accentYellow,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '1. Sistem Bilangan:',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _DifficultyChip(
                          title: 'DESIMAL',
                          subtitle: 'Angka 0–9',
                          isSelected: selectedSystem == NumberSystem.decimal,
                          activeColor: accentColor,
                          onTap: () => setDialogState(
                              () => selectedSystem = NumberSystem.decimal),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DifficultyChip(
                          title: 'HEXADESIMAL',
                          subtitle: 'Angka & A–F',
                          isSelected:
                              selectedSystem == NumberSystem.hexadecimal,
                          activeColor: AppColors.accentYellow,
                          onTap: () => setDialogState(
                              () => selectedSystem = NumberSystem.hexadecimal),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '2. Tingkat Kesulitan:',
                    style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: _DifficultyChip(
                          title: 'NORMAL',
                          subtitle: 'Tanpa Power-Up',
                          isSelected: selectedDiff == DifficultyLevel.normal,
                          activeColor: accentColor,
                          onTap: () => setDialogState(
                              () => selectedDiff = DifficultyLevel.normal),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _DifficultyChip(
                          title: 'HARD',
                          subtitle: 'Dengan Power-Up',
                          isSelected: selectedDiff == DifficultyLevel.hard,
                          activeColor: Colors.redAccent,
                          onTap: () => setDialogState(
                              () => selectedDiff = DifficultyLevel.hard),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      selectedDiff == DifficultyLevel.hard
                          ? '• Mode HARD: Muncul Power-Up spesial di pintu (⚡+10s, ❄️Freeze Lawan, 2X Skor, 🛡️Shield 3x, 👑Ulti)!'
                          : '• Mode NORMAL: Adu cepat konversi biner murni tanpa bantuan bobot angka.',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text(
                    'BATAL',
                    style: TextStyle(color: Colors.white54),
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentYellow,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: () {
                    Navigator.of(dialogContext).pop();
                    AudioService.ensureBGMStarted();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PvpScreen(
                          numberSystem: selectedSystem,
                          difficulty: selectedDiff,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.sports_esports, size: 18),
                  label: const Text(
                    'MULAI PvP',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  String _getRuleDescription(NumberSystem system, DifficultyLevel diff) {
    final isHex = system == NumberSystem.hexadecimal;
    if (diff == DifficultyLevel.tutorial) {
      return isHex
          ? '• Konversi 1 digit Hexadesimal (0x1–0xF) dengan 4 pintu biner.\n'
              '• Angka bobot pintu (8-4-2-1) dan petunjuk huruf A–F ditampilkan.\n'
              '• Tanpa batas waktu (∞) untuk latihan santai.'
          : '• Konversi angka Desimal (1–31) dengan 5 pintu biner.\n'
              '• Angka bobot pintu (16-8-4-2-1) ditampilkan untuk pemula.\n'
              '• Tanpa batas waktu (∞) untuk latihan santai.';
    } else if (diff == DifficultyLevel.normal) {
      return isHex
          ? '• Tantangan Hexadesimal (0x1–0xF) dengan 4 pintu biner.\n'
              '• Angka bobot pintu disembunyikan (uji hafalan bit!).\n'
              '• Waktu 60 detik (+5d jika benar, -5d jika salah).'
          : '• Target angka Desimal (1–31) dengan 5 pintu biner.\n'
              '• Angka bobot pintu disembunyikan (uji hafalan posisi bit!).\n'
              '• Waktu 60 detik (+5d jika benar, -5d jika salah).';
    } else {
      return isHex
          ? '• Tantangan 2 digit Hexadesimal (0x10–0xFF) dengan 8 pintu (2 baris × 4 bit).\n'
              '• Tanpa angka bantuan + muncul Power-Up spesial di pintu!\n'
              '• Waktu 60 detik (+5d jika benar, -10d jika salah).'
          : '• Tantangan Desimal cepat (1–63) dengan 6 pintu biner.\n'
              '• Tanpa angka bantuan + muncul Power-Up spesial di pintu (Bonus Waktu, Freeze, 2x Skor, Shield 3x)!\n'
              '• Waktu 60 detik (+5d jika benar, -10d jika salah).';
    }
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameProvider);
    final gameNotifier = ref.read(gameProvider.notifier);
    final accentColor = gameState.themeAccentColor;
    final user =
        isFirebaseInitialized ? FirebaseAuth.instance.currentUser : null;

    final accountLabel = (user != null && !user.isAnonymous)
        ? (user.email ?? 'Akun Google')
        : 'Mode Tamu (Guest)';
    final displayUsername = gameState.username.isNotEmpty
        ? gameState.username
        : 'Pemain Baru';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        title: Text(
          'BINARY BLITZ',
          style: TextStyle(
            color: accentColor,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.5,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.shopping_cart, color: AppColors.accentYellow),
            tooltip: 'Toko Tema',
            onPressed: () {
              AudioService.ensureBGMStarted();
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const ShopScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white70),
            tooltip: 'Ganti Akun / Keluar',
            onPressed: () async {
              AudioService.stopBGM();
              gameNotifier.resetForLogout();
              await AuthService().signOut();
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Kartu Profil Ringkas
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: accentColor.withValues(alpha: 0.2),
                      child: Icon(Icons.person, color: accentColor, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            displayUsername,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            accountLabel,
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // Kartu Statistik Pemain
              Container(
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accentColor.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _StatColumn(
                      icon: Icons.emoji_events,
                      iconColor: accentColor,
                      value: '${gameState.highScore}',
                      label: 'REKOR SKOR',
                    ),
                    Container(width: 1, height: 34, color: Colors.white12),
                    _StatColumn(
                      icon: Icons.monetization_on,
                      iconColor: AppColors.accentYellow,
                      value: '${gameState.coins}',
                      label: 'TOTAL KOIN',
                    ),
                    Container(width: 1, height: 34, color: Colors.white12),
                    _StatColumn(
                      icon: Icons.check_circle,
                      iconColor: Colors.greenAccent,
                      value: '${gameState.totalSolved}',
                      label: 'TERSELESAIKAN',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // 1. Pilih Sistem Bilangan
              const Text(
                '1. PILIH SISTEM BILANGAN',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _SystemCard(
                      title: 'DESIMAL',
                      subtitle: 'Angka Biasa (0–9)',
                      icon: Icons.onetwothree,
                      isSelected:
                          gameState.numberSystem == NumberSystem.decimal,
                      color: accentColor,
                      onTap: () {
                        AudioService.ensureBGMStarted();
                        gameNotifier.setNumberSystem(NumberSystem.decimal);
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _SystemCard(
                      title: 'HEXADESIMAL',
                      subtitle: 'Angka & Huruf (0–F)',
                      icon: Icons.hexagon_outlined,
                      isSelected:
                          gameState.numberSystem == NumberSystem.hexadecimal,
                      color: AppColors.accentYellow,
                      onTap: () {
                        AudioService.ensureBGMStarted();
                        gameNotifier.setNumberSystem(NumberSystem.hexadecimal);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // 2. Pilih Tingkat Kesulitan
              const Text(
                '2. PILIH TINGKAT KESULITAN',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _DifficultyChip(
                      title: 'TUTORIAL',
                      subtitle: 'Pemula',
                      isSelected:
                          gameState.difficulty == DifficultyLevel.tutorial,
                      activeColor: Colors.greenAccent,
                      onTap: () {
                        AudioService.ensureBGMStarted();
                        gameNotifier.setDifficulty(DifficultyLevel.tutorial);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DifficultyChip(
                      title: 'NORMAL',
                      subtitle: '60 Detik',
                      isSelected:
                          gameState.difficulty == DifficultyLevel.normal,
                      activeColor: accentColor,
                      onTap: () {
                        AudioService.ensureBGMStarted();
                        gameNotifier.setDifficulty(DifficultyLevel.normal);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DifficultyChip(
                      title: 'HARD',
                      subtitle: 'Power-Up',
                      isSelected: gameState.difficulty == DifficultyLevel.hard,
                      activeColor: Colors.redAccent,
                      onTap: () {
                        AudioService.ensureBGMStarted();
                        gameNotifier.setDifficulty(DifficultyLevel.hard);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Kotak Penjelasan Aturan
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline, color: accentColor, size: 16),
                        const SizedBox(width: 6),
                        Text(
                          'Aturan ${gameState.numberSystem == NumberSystem.hexadecimal ? "Hexadesimal" : "Desimal"} (${gameState.difficulty.name.toUpperCase()}):',
                          style: TextStyle(
                            color: accentColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _getRuleDescription(
                        gameState.numberSystem,
                        gameState.difficulty,
                      ),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Tombol Mulai Bermain
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: accentColor,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () {
                  AudioService.ensureBGMStarted();
                  gameNotifier.startNewGame();
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const GameScreen()),
                  );
                },
                icon: const Icon(Icons.play_arrow, size: 28),
                label: const Text(
                  'MULAI BERMAIN',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Fitur & Panduan Belajar (Simetris: 2 Kartu Utama + 3 Kartu Panduan & Pengaturan)
              const Text(
                'FITUR & PANDUAN BELAJAR',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _LobbyMenuCard(
                      icon: Icons.sports_esports,
                      color: AppColors.accentYellow,
                      label: 'Mode PvP',
                      subtitle: 'Duel 2 Pemain',
                      onTap: () {
                        AudioService.ensureBGMStarted();
                        _showPvpSetupDialog();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _LobbyMenuCard(
                      icon: Icons.leaderboard,
                      color: accentColor,
                      label: 'Leaderboard',
                      subtitle: 'Peringkat Global',
                      onTap: () {
                        AudioService.ensureBGMStarted();
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const LeaderboardScreen()),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _LobbyMenuTile(
                      icon: Icons.school,
                      color: Colors.greenAccent,
                      label: 'Cara Main',
                      onTap: () {
                        AudioService.ensureBGMStarted();
                        showDialog(
                          context: context,
                          builder: (_) => const TutorialDialog(),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _LobbyMenuTile(
                      icon: Icons.menu_book,
                      color: AppColors.secondaryNeon,
                      label: 'Kamus Konversi',
                      onTap: () {
                        AudioService.ensureBGMStarted();
                        showModalBottomSheet(
                          context: context,
                          isScrollControlled: true,
                          backgroundColor: Colors.transparent,
                          builder: (_) => const QuickReferenceSheet(),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _LobbyMenuTile(
                      icon: Icons.settings,
                      color: Colors.orangeAccent,
                      label: 'Pengaturan',
                      onTap: () {
                        AudioService.ensureBGMStarted();
                        _showSettingsDialog();
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  const _StatColumn({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: iconColor, size: 22),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            color: iconColor,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: const TextStyle(color: Colors.white54, fontSize: 10),
        ),
      ],
    );
  }
}

class _SystemCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;

  const _SystemCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isSelected
              ? color.withValues(alpha: 0.15)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? color : Colors.white12,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: isSelected ? color : Colors.white54, size: 28),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? color : Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

class _DifficultyChip extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _DifficultyChip({
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? activeColor : Colors.white12,
          ),
        ),
        child: Column(
          children: [
            Text(
              title,
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: TextStyle(
                color: isSelected ? Colors.black87 : Colors.white54,
                fontSize: 10.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LobbyMenuCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String subtitle;
  final VoidCallback onTap;

  const _LobbyMenuCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 10.5,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LobbyMenuTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  const _LobbyMenuTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}