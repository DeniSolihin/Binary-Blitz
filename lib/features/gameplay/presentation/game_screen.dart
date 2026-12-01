import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/constants/app_colors.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/haptic_service.dart';
import '../../diagnostic/presentation/post_match_dialog.dart';
import '../../diagnostic/presentation/quick_reference_sheet.dart';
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
    AudioService.ensureBGMStarted();
  }

  void _triggerFlash() {
    setState(() => _isFlashing = true);
    Future.delayed(const Duration(milliseconds: 280), () {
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
    final diff = state.targetValue - currentSum;
    final statusText = diff > 0
        ? 'Kurang $diff lagi'
        : (diff == 0 ? 'Pas!' : 'Kelebihan ${-diff}');

    if (state.numberSystem == NumberSystem.hexadecimal) {
      final hexStr = state.targetValue.toRadixString(16).toUpperCase();
      return 'Arti 0x$hexStr = ${state.targetValue}  |  Pilihanmu: $currentSum ($statusText)\n'
          'Kunci Huruf Hex: A=10, B=11, C=12, D=13, E=14, F=15';
    }
    return 'Target: ${state.targetValue}  |  Jumlah Pilihanmu: $currentSum ($statusText)\n'
        'Nyalakan pintu (1) yang angkanya jika dijumlahkan = ${state.targetValue}';
  }

  IconData? _getPowerIcon(PowerType power) {
    switch (power) {
      case PowerType.superTime:
        return Icons.bolt;
      case PowerType.freezeTime:
        return Icons.ac_unit;
      case PowerType.doubleScore:
        return Icons.looks_two;
      case PowerType.shield:
        return Icons.shield;
      case PowerType.ultimate:
        return Icons.workspace_premium;
      case PowerType.none:
        return null;
    }
  }

  Color _getPowerColor(PowerType power) {
    switch (power) {
      case PowerType.superTime:
        return AppColors.accentYellow;
      case PowerType.freezeTime:
        return Colors.cyanAccent;
      case PowerType.doubleScore:
        return Colors.purpleAccent;
      case PowerType.shield:
        return Colors.blueAccent;
      case PowerType.ultimate:
        return Colors.orangeAccent;
      case PowerType.none:
        return Colors.transparent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameProvider);
    final gameNotifier = ref.read(gameProvider.notifier);
    final accentColor = gameState.themeAccentColor;
    final currentSum = gameNotifier.getCurrentBitSum();
    final isHex = gameState.numberSystem == NumberSystem.hexadecimal;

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

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          gameNotifier.stopGame();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.surface,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            tooltip: 'Kembali ke Lobby',
            onPressed: () {
              gameNotifier.stopGame();
              Navigator.pop(context);
            },
          ),
          title: Text(
            '${isHex ? "HEXADESIMAL" : "DESIMAL"} • ${gameState.difficulty.name.toUpperCase()}',
            style: TextStyle(
              color: isHex ? AppColors.accentYellow : accentColor,
              fontWeight: FontWeight.bold,
              fontSize: 15,
            ),
          ),
          actions: [
            IconButton(
              icon: Icon(
                _isMuted ? Icons.volume_off : Icons.volume_up,
                color: accentColor,
              ),
              onPressed: () async {
                await AudioService.toggleMute();
                setState(() => _isMuted = AudioService.isMuted);
              },
            ),
            IconButton(
              icon: Icon(Icons.help_outline, color: accentColor),
              tooltip: 'Cara Bermain',
              onPressed: () async {
                gameNotifier.pauseTimer();
                await showDialog(
                  context: context,
                  builder: (context) => const TutorialDialog(),
                );
                gameNotifier.resumeTimer();
              },
            ),
            IconButton(
              icon: const Icon(Icons.menu_book_outlined,
                  color: AppColors.secondaryNeon),
              tooltip: 'Kamus Konversi',
              onPressed: () async {
                gameNotifier.pauseTimer();
                await showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  backgroundColor: Colors.transparent,
                  builder: (context) => const QuickReferenceSheet(),
                );
                gameNotifier.resumeTimer();
              },
            ),
          ],
        ),
        body: SafeArea(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            color: _isFlashing
                ? accentColor.withValues(alpha: 0.18)
                : Colors.transparent,
            child: Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14.0, vertical: 12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // 1. Kartu Skor, Total Koin, Waktu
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

                  // 2. Indikator Status (Tutorial Helper / Power-Up / Shield / Freeze)
                  Column(
                    children: [
                      if (gameState.isTutorial)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: Colors.greenAccent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color:
                                    Colors.greenAccent.withValues(alpha: 0.5)),
                          ),
                          child: Text(
                            _getTutorialHint(gameState, currentSum),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.greenAccent,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              height: 1.35,
                            ),
                          ),
                        ),
                      if (gameState.isHard)
                        Container(
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: const Text(
                            '⚡+10s   ❄️Freeze   2X Skor   🛡️Shield 3x   👑Ulti',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (gameState.activePowerMessage != null)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: const EdgeInsets.only(bottom: 6),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 7),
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
                              fontSize: 12.5,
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
                                    'WAKTU BEKU',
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

                  // 3. Kotak Soal Target
                  Column(
                    children: [
                      Text(
                        isHex
                            ? 'UBAH KE BINER (HEXADESIMAL):'
                            : 'UBAH KE BINER (DESIMAL):',
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 36,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _isFlashing
                                ? Colors.white
                                : isHex
                                    ? AppColors.accentYellow
                                    : accentColor,
                            width: _isFlashing ? 3 : 2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: _isFlashing
                                  ? accentColor
                                  : (isHex
                                          ? AppColors.accentYellow
                                          : accentColor)
                                      .withValues(alpha: 0.28),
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
                                : isHex
                                    ? AppColors.accentYellow
                                    : Colors.white,
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // 4. Deretan Tombol Input Biner (Pas 100% di Lebar Layar HP)
                  Column(
                    children: [
                      if (isHex && gameState.doorBits.length == 8)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'DIGIT KIRI (${_getFormattedTarget(gameState)[2]})',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.accentYellow,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'DIGIT KANAN (${_getFormattedTarget(gameState)[3]})',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.accentYellow,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      Row(
                        children: List.generate(
                          gameState.doorBits.length,
                          (index) {
                            final bitVal = gameState.doorBits[index];
                            final power = gameState.doorBits.length - 1 - index;
                            final decimalVal = 1 << power;
                            final powerType = gameState.doorPowers[index];
                            final powerIcon = _getPowerIcon(powerType);
                            final powerColor = _getPowerColor(powerType);
                            final isMiddleGap =
                                isHex && gameState.doorBits.length == 8 && index == 3;

                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  left: 2.5,
                                  right: isMiddleGap ? 8.0 : 2.5,
                                ),
                                child: Column(
                                  children: [
                                    // Angka bobot HANYA ditampilkan saat mode TUTORIAL
                                    if (gameState.isTutorial) ...[
                                      Text(
                                        '$decimalVal',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                    ],
                                    InkWell(
                                      onTap: () => gameNotifier.toggleBit(index),
                                      borderRadius: BorderRadius.circular(10),
                                      child: AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 140),
                                        height: gameState.doorBits.length == 8
                                            ? 68
                                            : 78,
                                        decoration: BoxDecoration(
                                          color: bitVal == 1
                                              ? accentColor
                                              : AppColors.surface,
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          border: Border.all(
                                            color: bitVal == 1
                                                ? accentColor
                                                : (powerIcon != null
                                                    ? powerColor
                                                    : Colors.white24),
                                            width: powerIcon != null ? 2.2 : 1.5,
                                          ),
                                        ),
                                        child: Stack(
                                          alignment: Alignment.center,
                                          children: [
                                            Text(
                                              '$bitVal',
                                              style: TextStyle(
                                                color: bitVal == 1
                                                    ? Colors.black
                                                    : Colors.white,
                                                fontSize:
                                                    gameState.doorBits.length ==
                                                            8
                                                        ? 20
                                                        : 26,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            if (powerIcon != null)
                                              Positioned(
                                                top: 4,
                                                right: 4,
                                                child: Icon(
                                                  powerIcon,
                                                  size: 13,
                                                  color: bitVal == 1
                                                      ? Colors.black87
                                                      : powerColor,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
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