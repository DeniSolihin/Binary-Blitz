import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/constants/app_colors.dart';
import '../../../core/services/audio_service.dart';
import '../../diagnostic/presentation/quick_reference_sheet.dart';
import '../domain/game_state.dart';
import '../providers/game_provider.dart';
import 'widgets/tutorial_dialog.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen>
    with WidgetsBindingObserver {
  bool _isPauseMenuOpen = false;
  bool _isMuted = AudioService.isMuted;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AudioService.ensureBGMStarted();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final gameState = ref.read(gameProvider);
    if ((state == AppLifecycleState.paused ||
            state == AppLifecycleState.inactive) &&
        !gameState.isGameOver &&
        !_isPauseMenuOpen) {
      _openPauseMenu();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _openPauseMenu() async {
    if (_isPauseMenuOpen) return;
    final gameState = ref.read(gameProvider);
    if (gameState.isGameOver) return;

    _isPauseMenuOpen = true;
    final notifier = ref.read(gameProvider.notifier);
    notifier.pauseTimer();

    final accentColor = gameState.themeAccentColor;
    final modeTitle =
        '${gameState.numberSystem == NumberSystem.hexadecimal ? "HEXADESIMAL" : "DESIMAL"} • ${gameState.difficulty.name.toUpperCase()}';

    await showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: accentColor, width: 2),
              ),
              title: Column(
                children: [
                  Icon(Icons.pause_circle_filled, color: accentColor, size: 42),
                  const SizedBox(height: 8),
                  Text(
                    'PERMAINAN DIJEDA',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: accentColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 18,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    modeTitle,
                    style: const TextStyle(
                      color: Colors.white54,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            const Text(
                              'SKOR SAAT INI',
                              style: TextStyle(
                                  color: Colors.white54, fontSize: 10),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${ref.read(gameProvider).score}',
                              style: TextStyle(
                                color: accentColor,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                        Container(width: 1, height: 28, color: Colors.white12),
                        Column(
                          children: [
                            const Text(
                              'SISA WAKTU',
                              style: TextStyle(
                                  color: Colors.white54, fontSize: 10),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              gameState.isTutorial
                                  ? '∞'
                                  : '${ref.read(gameProvider).remainingSeconds}s',
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accentColor,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      notifier.resumeTimer();
                    },
                    icon: const Icon(Icons.play_arrow),
                    label: const Text(
                      'LANJUTKAN',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white24),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      notifier.startNewGame();
                    },
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text(
                      'ULANGI PERMAINAN',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.accentYellow,
                      side: BorderSide(
                          color: AppColors.accentYellow.withValues(alpha: 0.5)),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      await AudioService.toggleMute();
                      setDialogState(() => _isMuted = AudioService.isMuted);
                      if (mounted) {
                        setState(() => _isMuted = AudioService.isMuted);
                      }
                    },
                    icon: Icon(
                      _isMuted ? Icons.volume_off : Icons.volume_up,
                      size: 18,
                    ),
                    label: Text(
                      _isMuted ? 'SUARA: NONAKTIF' : 'SUARA: AKTIF',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.redAccent,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                    onPressed: () {
                      notifier.stopGame();
                      Navigator.of(dialogContext).pop();
                      if (mounted) {
                        Navigator.of(context).pop();
                      }
                    },
                    icon: const Icon(Icons.home, size: 18),
                    label: const Text(
                      'KE LOBBY',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    _isPauseMenuOpen = false;
  }

  String _formatTarget(GameState gameState) {
    if (gameState.numberSystem == NumberSystem.hexadecimal) {
      final pad = gameState.bitLength == 8 ? 2 : 1;
      return '0x${gameState.targetValue.toRadixString(16).toUpperCase().padLeft(pad, '0')}';
    }
    return '${gameState.targetValue}';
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

  Widget _buildDoorTile({
    required int index,
    required GameState gameState,
    required Color accentColor,
    required VoidCallback onTap,
    double height = 74,
  }) {
    final val = gameState.doorBits[index];
    final pType = index < gameState.doorPowers.length
        ? gameState.doorPowers[index]
        : PowerType.none;
    final pIcon = _getPowerIcon(pType);
    final pColor = _getPowerColor(pType);
    final bitWeight = 1 << (gameState.bitLength - 1 - index);

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4.0),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              height: height,
              decoration: BoxDecoration(
                color: val == 1 ? accentColor : AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: val == 1
                      ? accentColor
                      : (pIcon != null ? pColor : Colors.white24),
                  width: pIcon != null ? 2.2 : 1.5,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '$val',
                        style: TextStyle(
                          color: val == 1 ? Colors.black : Colors.white,
                          fontSize: 26,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (gameState.isTutorial)
                        Text(
                          '$bitWeight',
                          style: TextStyle(
                            color: val == 1 ? Colors.black87 : Colors.white54,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                  if (pIcon != null)
                    Positioned(
                      top: 5,
                      right: 5,
                      child: Icon(
                        pIcon,
                        size: 15,
                        color: val == 1 ? Colors.black87 : pColor,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gameState = ref.watch(gameProvider);
    final gameNotifier = ref.read(gameProvider.notifier);
    final accentColor = gameState.themeAccentColor;
    final isHex = gameState.numberSystem == NumberSystem.hexadecimal;
    final targetStr = _formatTarget(gameState);
    final isEightBitHex = isHex && gameState.bitLength == 8;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () {
            if (!gameState.isGameOver) {
              _openPauseMenu();
            } else {
              gameNotifier.stopGame();
              Navigator.pop(context);
            }
          },
        ),
        title: Text(
          '${isHex ? "HEX" : "DEC"} • ${gameState.difficulty.name.toUpperCase()}',
          style: TextStyle(
            color: isHex ? AppColors.accentYellow : accentColor,
            fontWeight: FontWeight.bold,
            fontSize: 16,
            letterSpacing: 1,
          ),
        ),
        actions: [
          IconButton(
            icon: Icon(Icons.help_outline, color: accentColor),
            tooltip: 'Cara Main',
            onPressed: () async {
              gameNotifier.pauseTimer();
              await showDialog(
                context: context,
                builder: (_) => const TutorialDialog(),
              );
              if (mounted && !ref.read(gameProvider).isGameOver) {
                gameNotifier.resumeTimer();
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.menu_book, color: AppColors.secondaryNeon),
            tooltip: 'Kamus Konversi',
            onPressed: () async {
              gameNotifier.pauseTimer();
              await showModalBottomSheet(
                context: context,
                isScrollControlled: true,
                backgroundColor: Colors.transparent,
                builder: (_) => const QuickReferenceSheet(),
              );
              if (mounted && !ref.read(gameProvider).isGameOver) {
                gameNotifier.resumeTimer();
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.pause_circle_filled,
                color: AppColors.accentYellow, size: 28),
            tooltip: 'Pause Game',
            onPressed: _openPauseMenu,
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Kartu Skor, Koin, Waktu
                  Row(
                    children: [
                      Expanded(
                        child: _GameStatCard(
                          label: 'SKOR',
                          value: '${gameState.score}',
                          valueColor: accentColor,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _GameStatCard(
                          label: 'TOTAL KOIN',
                          value: '${gameState.coins}',
                          valueColor: AppColors.accentYellow,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _GameStatCard(
                          label: 'WAKTU',
                          value: gameState.isTutorial
                              ? '∞'
                              : '${gameState.remainingSeconds}s',
                          valueColor: gameState.isFrozen
                              ? Colors.cyanAccent
                              : Colors.redAccent,
                        ),
                      ),
                    ],
                  ),

                  // Legenda Power-Up (Hard Mode) + Pesan Status
                  Column(
                    children: [
                      if (gameState.isHard)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.white12),
                          ),
                          child: const Wrap(
                            alignment: WrapAlignment.spaceEvenly,
                            spacing: 8,
                            children: [
                              Text('⚡+10s',
                                  style: TextStyle(
                                      color: AppColors.accentYellow,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold)),
                              Text('❄️Freeze',
                                  style: TextStyle(
                                      color: Colors.cyanAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold)),
                              Text('2X Skor',
                                  style: TextStyle(
                                      color: Colors.purpleAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold)),
                              Text('🛡️Shield 3x',
                                  style: TextStyle(
                                      color: Colors.blueAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold)),
                              Text('👑Ulti',
                                  style: TextStyle(
                                      color: Colors.orangeAccent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      if (gameState.shieldCount > 0) ...[
                        const SizedBox(height: 6),
                        Text(
                          '🛡️ Shield Aktif: Sisa ${gameState.shieldCount}x',
                          style: const TextStyle(
                            color: Colors.blueAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ],
                      if (gameState.activePowerMessage != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            color: accentColor.withValues(alpha: 0.15),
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
                      ],
                    ],
                  ),

                  // Target Soal
                  Column(
                    children: [
                      Text(
                        isHex
                            ? 'UBAH KE BINER (${isEightBitHex ? "2 DIGIT HEX" : "1 DIGIT HEX"}):'
                            : 'UBAH KE BINER (${gameState.bitLength} BIT):',
                        style: const TextStyle(
                          color: Colors.white60,
                          fontSize: 12,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 36, vertical: 18),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isHex ? AppColors.accentYellow : accentColor,
                            width: 2.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: (isHex
                                      ? AppColors.accentYellow
                                      : accentColor)
                                  .withValues(alpha: 0.2),
                              blurRadius: 16,
                            ),
                          ],
                        ),
                        child: Text(
                          targetStr,
                          style: TextStyle(
                            color: isHex ? AppColors.accentYellow : accentColor,
                            fontSize: 44,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),

                  // Tombol Pintu Biner
                  if (isEightBitHex)
                    Column(
                      children: [
                        Text(
                          'DIGIT KIRI (${targetStr[2]}) — 4 BIT ATAS',
                          style: const TextStyle(
                            color: AppColors.accentYellow,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: List.generate(
                            4,
                            (idx) => _buildDoorTile(
                              index: idx,
                              gameState: gameState,
                              accentColor: accentColor,
                              onTap: () => gameNotifier.toggleBit(idx),
                              height: 70,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'DIGIT KANAN (${targetStr[3]}) — 4 BIT BAWAH',
                          style: const TextStyle(
                            color: AppColors.accentYellow,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: List.generate(
                            4,
                            (i) => _buildDoorTile(
                              index: i + 4,
                              gameState: gameState,
                              accentColor: accentColor,
                              onTap: () => gameNotifier.toggleBit(i + 4),
                              height: 70,
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Column(
                      children: [
                        Text(
                          gameState.isTutorial
                              ? 'KETUK PINTU SESUAI BOBOT ANGKA DI BAWAHNYA'
                              : 'KETUK PINTU BINER UNTUK MENCAPAI TARGET',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 11,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: List.generate(
                            gameState.bitLength,
                            (idx) => _buildDoorTile(
                              index: idx,
                              gameState: gameState,
                              accentColor: accentColor,
                              onTap: () => gameNotifier.toggleBit(idx),
                              height: 84,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),

            // Overlay Game Over
            if (gameState.isGameOver)
              Container(
                color: Colors.black87,
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.all(24),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: accentColor, width: 2),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'WAKTU HABIS!',
                          style: TextStyle(
                            color: Colors.redAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 22,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'Skor Akhir: ${gameState.score}',
                          style: TextStyle(
                            color: accentColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 24,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Rekor Tertinggi: ${gameState.highScore}',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            OutlinedButton(
                              onPressed: () {
                                gameNotifier.stopGame();
                                Navigator.pop(context);
                              },
                              child: const Text('KE LOBBY'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: accentColor,
                                foregroundColor: Colors.black,
                              ),
                              onPressed: () => gameNotifier.startNewGame(),
                              child: const Text(
                                'MAIN LAGI',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _GameStatCard extends StatelessWidget {
  final String label;
  final String value;
  final Color valueColor;

  const _GameStatCard({
    required this.label,
    required this.value,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        children: [
          Text(
            label,
            style: const TextStyle(color: Colors.white54, fontSize: 10),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: valueColor,
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
        ],
      ),
    );
  }
}