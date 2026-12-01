import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/constants/app_colors.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../core/services/haptic_service.dart';
import '../../../main.dart';
import '../../auth/presentation/login_screen.dart';
import '../../daily_blitz/presentation/daily_blitz_dialog.dart';
import '../../diagnostic/presentation/post_match_dialog.dart';
import '../../diagnostic/presentation/quick_reference_sheet.dart';
import '../../leaderboard/presentation/leaderboard_screen.dart';
import '../../pvp_battle/presentation/pvp_screen.dart';
import '../../shop/presentation/achievements_screen.dart';
import '../../shop/presentation/shop_screen.dart';
import '../domain/game_state.dart';
import '../providers/game_provider.dart';
import 'widgets/tutorial_dialog.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  bool _isFlashing = false;
  bool _isMuted = AudioService.isMuted;

  @override
  void initState() {
    super.initState();
    AudioService.playBGM();
  }

  void _triggerFlash() {
    setState(() => _isFlashing = true);
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) {
        setState(() => _isFlashing = false);
      }
    });
  }

  String _getFormattedTarget(GameState state) {
    if (state.numberSystem == NumberSystem.hexadecimal) {
      final padWidth = state.bitLength == 8 ? 2 : 1;
      return '0x${state.targetValue.toRadixString(16).toUpperCase().padLeft(padWidth, '0')}';
    }
    return '${state.targetValue}';
  }

  String _getTutorialHint(GameState state, int currentSum) {
    if (state.numberSystem == NumberSystem.hexadecimal) {
      final hexStr = state.targetValue.toRadixString(16).toUpperCase();
      return 'Petunjuk Hex: 0x$hexStr = ${state.targetValue} Desimal  |  Bit Aktif: $currentSum\n'
          'Ingat: A=10, B=11, C=12, D=13, E=14, F=15';
    }
    return 'Petunjuk Desimal: Jumlahkan bobot pintu bernilai 1 hingga = ${state.targetValue}\n'
        'Total Bit Aktif Saat Ini: $currentSum';
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameProvider);
    final gameNotifier = ref.read(gameProvider.notifier);
    final accentColor = gameState.themeAccentColor;
    final currentSum = gameNotifier.getCurrentBitSum();

    ref.listen(gameProvider, (previous, next) {
      if (previous != null && next.score > previous.score) {
        _triggerFlash();
      }

      if (next.isGameOver && !(previous?.isGameOver ?? false)) {
        HapticService.heavyBoom();
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => PostMatchDialog(
            finalScore: next.score,
            targetValue: next.targetValue,
            onRestart: () => gameNotifier.startNewGame(),
          ),
        );
      }
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: Text(
          'BINARY BLITZ',
          style: TextStyle(
            color: accentColor,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: false,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(
              _isMuted ? Icons.volume_off : Icons.volume_up,
              color: accentColor,
            ),
            tooltip: 'Mute/Unmute',
            onPressed: () async {
              await AudioService.toggleMute();
              setState(() => _isMuted = AudioService.isMuted);
            },
          ),
          IconButton(
            icon: Icon(Icons.help_outline, color: accentColor),
            tooltip: 'Panduan Singkat',
            onPressed: () => TutorialDialog.show(context),
          ),
          IconButton(
            icon: const Icon(Icons.menu_book_outlined,
                color: AppColors.secondaryNeon),
            tooltip: 'Quick Reference',
            onPressed: () {
              showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (context) => const QuickReferenceSheet(),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.shopping_cart_outlined,
                color: AppColors.accentYellow),
            tooltip: 'Shop',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const ShopScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.logout, color: Colors.white60),
            tooltip: 'Ganti Akun',
            onPressed: () async {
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
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          color: _isFlashing
              ? accentColor.withValues(alpha: 0.2)
              : Colors.transparent,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _CategoryTab(
                            label: 'DESIMAL',
                            subtitle: 'Basis 10 → Biner',
                            icon: Icons.pin,
                            isSelected: gameState.numberSystem ==
                                NumberSystem.decimal,
                            activeColor: accentColor,
                            onTap: () => gameNotifier
                                .setNumberSystem(NumberSystem.decimal),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _CategoryTab(
                            label: 'HEXADESIMAL',
                            subtitle: 'Basis 16 → Biner',
                            icon: Icons.hexagon_outlined,
                            isSelected: gameState.numberSystem ==
                                NumberSystem.hexadecimal,
                            activeColor: AppColors.accentYellow,
                            onTap: () => gameNotifier
                                .setNumberSystem(NumberSystem.hexadecimal),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Expanded(
                          child: _ModeChip(
                            label: 'TUTORIAL',
                            isSelected: gameState.difficulty ==
                                DifficultyLevel.tutorial,
                            activeColor: Colors.greenAccent,
                            onTap: () => gameNotifier
                                .setDifficulty(DifficultyLevel.tutorial),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ModeChip(
                            label: 'NORMAL',
                            isSelected: gameState.difficulty ==
                                DifficultyLevel.normal,
                            activeColor: accentColor,
                            onTap: () => gameNotifier
                                .setDifficulty(DifficultyLevel.normal),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _ModeChip(
                            label: 'HARD',
                            isSelected:
                                gameState.difficulty == DifficultyLevel.hard,
                            activeColor: Colors.redAccent,
                            onTap: () => gameNotifier
                                .setDifficulty(DifficultyLevel.hard),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _NavButton(
                      icon: Icons.calendar_today,
                      label: 'Daily',
                      color: accentColor,
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (context) => DailyBlitzDialog(
                            streakDays: gameState.streakDays,
                          ),
                        );
                      },
                    ),
                    _NavButton(
                      icon: Icons.leaderboard,
                      label: 'Rank',
                      color: accentColor,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const LeaderboardScreen(),
                          ),
                        );
                      },
                    ),
                    _NavButton(
                      icon: Icons.sports_esports,
                      label: 'PvP',
                      color: accentColor,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const PvpScreen(),
                          ),
                        );
                      },
                    ),
                    _NavButton(
                      icon: Icons.emoji_events,
                      label: 'Badges',
                      color: accentColor,
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const AchievementsScreen(),
                          ),
                        );
                      },
                    ),
                  ],
                ),
                Column(
                  children: [
                    if (gameState.isTutorial)
                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.greenAccent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                              color: Colors.greenAccent.withValues(alpha: 0.5)),
                        ),
                        child: Text(
                          _getTutorialHint(gameState, currentSum),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Colors.greenAccent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    if (gameState.activePowerMessage != null)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(bottom: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          color: accentColor.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: accentColor),
                        ),
                        child: Text(
                          gameState.activePowerMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: accentColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (gameState.shieldCount > 0)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.blueAccent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.blueAccent),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.shield,
                                    color: Colors.blueAccent, size: 14),
                                const SizedBox(width: 4),
                                Text(
                                  'SHIELD: ${gameState.shieldCount}/3',
                                  style: const TextStyle(
                                    color: Colors.blueAccent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (gameState.isFrozen)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.cyanAccent.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.cyanAccent),
                            ),
                            child: const Row(
                              children: [
                                Icon(Icons.ac_unit,
                                    color: Colors.cyanAccent, size: 14),
                                SizedBox(width: 4),
                                Text(
                                  'TIME FROZEN',
                                  style: TextStyle(
                                    color: Colors.cyanAccent,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _InfoCard(
                      label: 'SKOR',
                      value: '${gameState.score}',
                      color: accentColor,
                    ),
                    _InfoCard(
                      label: 'TOTAL KOIN',
                      value: '${gameState.coins}',
                      color: AppColors.accentYellow,
                    ),
                    _InfoCard(
                      label: 'WAKTU',
                      value: gameState.isTutorial
                          ? '∞'
                          : (gameState.isFrozen
                              ? 'FROZEN'
                              : '${gameState.remainingSeconds}s'),
                      color: gameState.isTutorial
                          ? Colors.greenAccent
                          : (gameState.isFrozen
                              ? Colors.cyanAccent
                              : gameState.remainingSeconds <= 10
                                  ? Colors.redAccent
                                  : AppColors.secondaryNeon),
                    ),
                  ],
                ),
                Column(
                  children: [
                    Text(
                      gameState.numberSystem == NumberSystem.hexadecimal
                          ? 'KONVERSI HEX (${gameState.difficulty.name.toUpperCase()}):'
                          : 'KONVERSI DESIMAL (${gameState.difficulty.name.toUpperCase()}):',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 12,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 6),
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 32,
                        vertical: 14,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: _isFlashing
                              ? Colors.white
                              : gameState.numberSystem ==
                                      NumberSystem.hexadecimal
                                  ? AppColors.accentYellow
                                  : accentColor,
                          width: _isFlashing ? 3 : 2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _isFlashing
                                ? accentColor
                                : (gameState.numberSystem ==
                                            NumberSystem.hexadecimal
                                        ? AppColors.accentYellow
                                        : accentColor)
                                    .withValues(alpha: 0.3),
                            blurRadius: _isFlashing ? 24 : 12,
                            spreadRadius: _isFlashing ? 6 : 2,
                          ),
                        ],
                      ),
                      child: Text(
                        _getFormattedTarget(gameState),
                        style: TextStyle(
                          color: _isFlashing
                              ? accentColor
                              : gameState.numberSystem ==
                                      NumberSystem.hexadecimal
                                  ? AppColors.accentYellow
                                  : Colors.white,
                          fontSize: 46,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(
                      gameState.doorBits.length,
                      (index) {
                        final bitVal = gameState.doorBits[index];
                        final power = gameState.doorBits.length - 1 - index;
                        final decimalVal = 1 << power;
                        final addNibbleGap =
                            gameState.doorBits.length == 8 && index == 3;

                        return Padding(
                          padding: EdgeInsets.only(
                            left: 4,
                            right: addNibbleGap ? 14 : 4,
                          ),
                          child: Column(
                            children: [
                              Text(
                                '$decimalVal',
                                style: const TextStyle(
                                  color: Colors.white54,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 6),
                              InkWell(
                                onTap: () => gameNotifier.toggleBit(index),
                                borderRadius: BorderRadius.circular(10),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  width:
                                      gameState.doorBits.length > 5 ? 38 : 56,
                                  height:
                                      gameState.doorBits.length > 5 ? 58 : 72,
                                  decoration: BoxDecoration(
                                    color: bitVal == 1
                                        ? accentColor
                                        : AppColors.surface,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: bitVal == 1
                                          ? accentColor
                                          : Colors.white24,
                                      width: 2,
                                    ),
                                  ),
                                  child: Center(
                                    child: Text(
                                      '$bitVal',
                                      style: TextStyle(
                                        color: bitVal == 1
                                            ? Colors.black
                                            : Colors.white,
                                        fontSize: gameState.doorBits.length > 5
                                            ? 20
                                            : 28,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryTab extends StatelessWidget {
  final String label;
  final String subtitle;
  final IconData icon;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _CategoryTab({
    required this.label,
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
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.18)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? activeColor : Colors.white12,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon,
                color: isSelected ? activeColor : Colors.white54, size: 20),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: isSelected ? activeColor : Colors.white70,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(color: Colors.white38, fontSize: 10),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  const _ModeChip({
    required this.label,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 7),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? activeColor : Colors.white24,
          ),
        ),
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.black : Colors.white70,
              fontWeight: FontWeight.bold,
              fontSize: 11.5,
            ),
          ),
        ),
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _NavButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Colors.white12),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              style: const TextStyle(color: Colors.white70, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoCard extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _InfoCard({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white38, fontSize: 10),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }
}