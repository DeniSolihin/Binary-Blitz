import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/constants/app_colors.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../main.dart';
import '../../auth/presentation/login_screen.dart';
import '../../daily_blitz/presentation/daily_blitz_dialog.dart';
import '../../diagnostic/presentation/quick_reference_sheet.dart';
import '../../gameplay/domain/game_state.dart';
import '../../gameplay/presentation/game_screen.dart';
import '../../gameplay/presentation/widgets/tutorial_dialog.dart';
import '../../gameplay/providers/game_provider.dart';
import '../../leaderboard/presentation/leaderboard_screen.dart';
import '../../pvp_battle/presentation/pvp_screen.dart';
import '../../shop/presentation/achievements_screen.dart';
import '../../shop/presentation/shop_screen.dart';

class LobbyScreen extends ConsumerStatefulWidget {
  const LobbyScreen({super.key});

  @override
  ConsumerState<LobbyScreen> createState() => _LobbyScreenState();
}

class _LobbyScreenState extends ConsumerState<LobbyScreen> {
  bool _isMuted = AudioService.isMuted;

  @override
  void initState() {
    super.initState();
    AudioService.playBGM();
  }

  String _getModeExplanation(NumberSystem system, DifficultyLevel difficulty) {
    if (system == NumberSystem.decimal) {
      switch (difficulty) {
        case DifficultyLevel.tutorial:
          return '• Cocok untuk pemula! Target angka biasa (1–31).\n'
              '• Angka bobot pintu (16, 8, 4, 2, 1) ditampilkan agar mudah dijumlahkan.\n'
              '• Tanpa batas waktu & tanpa pengurangan waktu saat salah.';
        case DifficultyLevel.normal:
          return '• Target angka Desimal (1–31) dengan 5 pintu biner.\n'
              '• Angka bobot pintu disembunyikan (uji hafalan posisi bit!).\n'
              '• Waktu 60 detik (+5d jika benar, -5d jika salah).';
        case DifficultyLevel.hard:
          return '• Tantangan Desimal cepat (1–63) dengan 6 pintu biner.\n'
              '• Tanpa angka bantuan + muncul Power-Up spesial di pintu (Bonus Waktu, Freeze, 2x Skor, Shield 3x)!';
      }
    } else {
      switch (difficulty) {
        case DifficultyLevel.tutorial:
          return '• Belajar Hexadesimal dasar (0x1 – 0xF) dengan 4 pintu biner.\n'
              '• Angka bobot (8, 4, 2, 1) dan arti huruf A=10 s/d F=15 ditampilkan.\n'
              '• Tanpa batas waktu.';
        case DifficultyLevel.normal:
          return '• Konversi 1 digit Hexadesimal (0x1 – 0xF) ke 4 pintu biner.\n'
              '• Angka bobot disembunyikan. Waktu 60 detik (-5d jika salah).';
        case DifficultyLevel.hard:
          return '• Konversi 2 digit Hexadesimal (0x01 – 0xFF) ke 8 pintu biner (4 pintu kiri = digit 1, 4 pintu kanan = digit 2).\n'
              '• Tanpa angka bantuan + dilengkapi Power-Up spesial di pintu!';
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameProvider);
    final gameNotifier = ref.read(gameProvider.notifier);
    final accentColor = gameState.themeAccentColor;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: Text(
          'BINARY BLITZ',
          style: TextStyle(
            color: accentColor,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _isMuted ? Icons.volume_off : Icons.volume_up,
              color: accentColor,
            ),
            tooltip: 'Suara',
            onPressed: () async {
              await AudioService.toggleMute();
              setState(() => _isMuted = AudioService.isMuted);
            },
          ),
          IconButton(
            icon: const Icon(Icons.shopping_cart_outlined,
                color: AppColors.accentYellow),
            tooltip: 'Toko Tema',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ShopScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white60),
            tooltip: 'Keluar Akun',
            onPressed: () async {
              gameNotifier.stopGame();
              if (!isFirebaseInitialized) {
                Navigator.pushReplacement(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                );
                return;
              }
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
              // 1. Kartu Statistik Pemain (Koin & Rekor)
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accentColor.withValues(alpha: 0.4)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _StatColumn(
                      icon: Icons.emoji_events,
                      label: 'REKOR SKOR',
                      value: '${gameState.highScore}',
                      color: accentColor,
                    ),
                    Container(width: 1, height: 36, color: Colors.white12),
                    _StatColumn(
                      icon: Icons.monetization_on,
                      label: 'TOTAL KOIN',
                      value: '${gameState.coins}',
                      color: AppColors.accentYellow,
                    ),
                    Container(width: 1, height: 36, color: Colors.white12),
                    _StatColumn(
                      icon: Icons.check_circle_outline,
                      label: 'TERSELESAIKAN',
                      value: '${gameState.totalSolved}',
                      color: Colors.greenAccent,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // 2. Langkah 1: Pilih Kategori Bilangan
              const Text(
                '1. PILIH SISTEM BILANGAN',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _SystemCard(
                      title: 'DESIMAL',
                      subtitle: 'Angka Biasa (0–9)',
                      icon: Icons.pin,
                      isSelected:
                          gameState.numberSystem == NumberSystem.decimal,
                      activeColor: accentColor,
                      onTap: () =>
                          gameNotifier.setNumberSystem(NumberSystem.decimal),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _SystemCard(
                      title: 'HEXADESIMAL',
                      subtitle: 'Angka & Huruf (0–F)',
                      icon: Icons.hexagon_outlined,
                      isSelected:
                          gameState.numberSystem == NumberSystem.hexadecimal,
                      activeColor: AppColors.accentYellow,
                      onTap: () => gameNotifier
                          .setNumberSystem(NumberSystem.hexadecimal),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // 3. Langkah 2: Pilih Tingkat Kesulitan
              const Text(
                '2. PILIH TINGKAT KESULITAN',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _DifficultyButton(
                      label: 'TUTORIAL',
                      badge: 'Pemula',
                      isSelected:
                          gameState.difficulty == DifficultyLevel.tutorial,
                      color: Colors.greenAccent,
                      onTap: () =>
                          gameNotifier.setDifficulty(DifficultyLevel.tutorial),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DifficultyButton(
                      label: 'NORMAL',
                      badge: '60 Detik',
                      isSelected:
                          gameState.difficulty == DifficultyLevel.normal,
                      color: accentColor,
                      onTap: () =>
                          gameNotifier.setDifficulty(DifficultyLevel.normal),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _DifficultyButton(
                      label: 'HARD',
                      badge: 'Power-Up',
                      isSelected: gameState.difficulty == DifficultyLevel.hard,
                      color: Colors.redAccent,
                      onTap: () =>
                          gameNotifier.setDifficulty(DifficultyLevel.hard),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Kotak Penjelasan Mode yang Dipilih
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info_outline, color: accentColor, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          'Aturan ${gameState.numberSystem == NumberSystem.decimal ? "Desimal" : "Hexadesimal"} (${gameState.difficulty.name.toUpperCase()}):',
                          style: TextStyle(
                            color: accentColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _getModeExplanation(
                          gameState.numberSystem, gameState.difficulty),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // 4. Tombol Utama MULAI BERMAIN
              SizedBox(
                height: 56,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentColor,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 4,
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 30),
                  label: const Text(
                    'MULAI BERMAIN',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                  onPressed: () {
                    AudioService.playTapSFX();
                    gameNotifier.startNewGame();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const GameScreen(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),

              // 5. Menu Fitur Tambahan & Panduan Belajar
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
              GridView.count(
                crossAxisCount: 3,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisSpacing: 10,
                mainAxisSpacing: 10,
                childAspectRatio: 1.15,
                children: [
                  _LobbyMenuTile(
                    icon: Icons.school,
                    label: 'Cara Main',
                    color: Colors.greenAccent,
                    onTap: () => TutorialDialog.show(context),
                  ),
                  _LobbyMenuTile(
                    icon: Icons.menu_book_outlined,
                    label: 'Kamus Konversi',
                    color: AppColors.secondaryNeon,
                    onTap: () {
                      showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        backgroundColor: Colors.transparent,
                        builder: (context) => const QuickReferenceSheet(),
                      );
                    },
                  ),
                  _LobbyMenuTile(
                    icon: Icons.sports_esports,
                    label: 'Mode PvP',
                    color: Colors.orangeAccent,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => const PvpScreen()),
                      );
                    },
                  ),
                  _LobbyMenuTile(
                    icon: Icons.leaderboard,
                    label: 'Leaderboard',
                    color: accentColor,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => const LeaderboardScreen()),
                      );
                    },
                  ),
                  _LobbyMenuTile(
                    icon: Icons.emoji_events,
                    label: 'Badges',
                    color: AppColors.accentYellow,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (context) => const AchievementsScreen()),
                      );
                    },
                  ),
                  _LobbyMenuTile(
                    icon: Icons.calendar_today,
                    label: 'Daily Bonus',
                    color: Colors.pinkAccent,
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (context) => DailyBlitzDialog(
                          streakDays: gameState.streakDays,
                        ),
                      );
                    },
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
  final String label;
  final String value;
  final Color color;

  const _StatColumn({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            color: color,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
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
  final Color activeColor;
  final VoidCallback onTap;

  const _SystemCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.isSelected,
    required this.activeColor,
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
              ? activeColor.withValues(alpha: 0.16)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? activeColor : Colors.white12,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon,
                color: isSelected ? activeColor : Colors.white54, size: 26),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                color: isSelected ? activeColor : Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 2),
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

class _DifficultyButton extends StatelessWidget {
  final String label;
  final String badge;
  final bool isSelected;
  final Color color;
  final VoidCallback onTap;

  const _DifficultyButton({
    required this.label,
    required this.badge,
    required this.isSelected,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: isSelected ? color : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? color : Colors.white24),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.black : Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 12.5,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              badge,
              style: TextStyle(
                color: isSelected ? Colors.black87 : Colors.white54,
                fontSize: 10,
                fontWeight: FontWeight.w600,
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
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _LobbyMenuTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 26),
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