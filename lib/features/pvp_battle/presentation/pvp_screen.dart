import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/constants/app_colors.dart';
import '../../../core/services/audio_service.dart';
import '../../gameplay/providers/game_provider.dart';

class PvpScreen extends ConsumerStatefulWidget {
  const PvpScreen({super.key});

  @override
  ConsumerState<PvpScreen> createState() => _PvpScreenState();
}

class _PvpScreenState extends ConsumerState<PvpScreen> {
  int p1Score = 0;
  int p2Score = 0;
  int targetValue = 0;
  bool isHexMode = false;
  List<int> p1Bits = List.filled(5, 0);
  List<int> p2Bits = List.filled(5, 0);
  int timerSeconds = 60;
  Timer? _timer;
  bool isGameOver = false;
  final Random _random = Random();

  int get _bitCount => isHexMode ? 4 : 5;

  @override
  void initState() {
    super.initState();
    _startNewPvPMatch();
  }

  void _startNewPvPMatch() {
    _timer?.cancel();
    setState(() {
      p1Score = 0;
      p2Score = 0;
      p1Bits = List.filled(_bitCount, 0);
      p2Bits = List.filled(_bitCount, 0);
      timerSeconds = 60;
      isGameOver = false;
      _generateNewTarget();
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (timerSeconds > 1) {
        setState(() => timerSeconds--);
      } else {
        _timer?.cancel();
        AudioService.playGameOverSFX();
        if (p1Score > 0 || p2Score > 0) {
          ref.read(gameProvider.notifier).addCoins(15);
        }
        setState(() {
          timerSeconds = 0;
          isGameOver = true;
        });
      }
    });
  }

  void _generateNewTarget() {
    final maxVal = (1 << _bitCount) - 1;
    targetValue = _random.nextInt(maxVal) + 1;
  }

  String get _formattedTarget {
    if (isHexMode) {
      return '0x${targetValue.toRadixString(16).toUpperCase()}';
    }
    return '$targetValue';
  }

  void _toggleBitP1(int index) {
    if (isGameOver) return;
    AudioService.playTapSFX();
    setState(() {
      p1Bits[index] = p1Bits[index] == 0 ? 1 : 0;
    });
    _checkP1();
  }

  void _toggleBitP2(int index) {
    if (isGameOver) return;
    AudioService.playTapSFX();
    setState(() {
      p2Bits[index] = p2Bits[index] == 0 ? 1 : 0;
    });
    _checkP2();
  }

  void _checkP1() {
    int sum = 0;
    for (int i = 0; i < _bitCount; i++) {
      if (p1Bits[i] == 1) sum += (1 << (_bitCount - 1 - i));
    }
    if (sum == targetValue) {
      AudioService.playCorrectSFX();
      setState(() {
        p1Score += 10;
        p1Bits = List.filled(_bitCount, 0);
        p2Bits = List.filled(_bitCount, 0);
        _generateNewTarget();
      });
    }
  }

  void _checkP2() {
    int sum = 0;
    for (int i = 0; i < _bitCount; i++) {
      if (p2Bits[i] == 1) sum += (1 << (_bitCount - 1 - i));
    }
    if (sum == targetValue) {
      AudioService.playCorrectSFX();
      setState(() {
        p2Score += 10;
        p1Bits = List.filled(_bitCount, 0);
        p2Bits = List.filled(_bitCount, 0);
        _generateNewTarget();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: isGameOver
            ? _buildWinnerOverlay()
            : Column(
                children: [
                  Expanded(
                    child: RotatedBox(
                      quarterTurns: 2,
                      child: _buildPlayerArea(
                        playerLabel: 'PLAYER 2',
                        score: p2Score,
                        bits: p2Bits,
                        onToggle: _toggleBitP2,
                        color: AppColors.secondaryNeon,
                      ),
                    ),
                  ),
                  Container(
                    color: AppColors.surface,
                    padding: const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: 10,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.white70),
                          tooltip: 'Keluar PvP',
                          onPressed: () => Navigator.pop(context),
                        ),
                        Text(
                          'P2: $p2Score',
                          style: const TextStyle(
                            color: AppColors.secondaryNeon,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        InkWell(
                          onTap: () {
                            AudioService.playTapSFX();
                            setState(() => isHexMode = !isHexMode);
                            _startNewPvPMatch();
                          },
                          borderRadius: BorderRadius.circular(20),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isHexMode
                                  ? AppColors.accentYellow
                                  : AppColors.primaryNeon,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              '${isHexMode ? "HEX" : "DEC"}: $_formattedTarget | ${timerSeconds}s',
                              style: const TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                        Text(
                          'P1: $p1Score',
                          style: const TextStyle(
                            color: AppColors.primaryNeon,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ),
                  ),
                  Expanded(
                    child: _buildPlayerArea(
                      playerLabel: 'PLAYER 1',
                      score: p1Score,
                      bits: p1Bits,
                      onToggle: _toggleBitP1,
                      color: AppColors.primaryNeon,
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildPlayerArea({
    required String playerLabel,
    required int score,
    required List<int> bits,
    required Function(int) onToggle,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            playerLabel,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(bits.length, (index) {
              final bitVal = bits[index];
              final bitWeight = 1 << (bits.length - 1 - index);
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: Column(
                  children: [
                    Text(
                      '$bitWeight',
                      style:
                          const TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                    const SizedBox(height: 4),
                    InkWell(
                      onTap: () => onToggle(index),
                      child: Container(
                        width: 50,
                        height: 62,
                        decoration: BoxDecoration(
                          color: bitVal == 1 ? color : AppColors.surface,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: bitVal == 1 ? color : Colors.white24,
                          ),
                        ),
                        child: Center(
                          child: Text(
                            '$bitVal',
                            style: TextStyle(
                              color: bitVal == 1 ? Colors.black : Colors.white,
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildWinnerOverlay() {
    final String winnerText = p1Score > p2Score
        ? 'PLAYER 1 MENANG!'
        : (p2Score > p1Score ? 'PLAYER 2 MENANG!' : 'SERI!');
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            winnerText,
            style: const TextStyle(
              color: AppColors.primaryNeon,
              fontSize: 28,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'P1: $p1Score PTS  vs  P2: $p2Score PTS',
            style: const TextStyle(color: Colors.white70, fontSize: 18),
          ),
          if (p1Score > 0 || p2Score > 0) ...[
            const SizedBox(height: 8),
            const Text(
              '+15 Koin Bonus PvP!',
              style: TextStyle(
                color: AppColors.accentYellow,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
          const SizedBox(height: 24),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primaryNeon,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            ),
            onPressed: _startNewPvPMatch,
            child: const Text(
              'MAIN LAGI',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.white,
              side: const BorderSide(color: Colors.white38),
            ),
            onPressed: () => Navigator.pop(context),
            child: const Text('KELUAR'),
          ),
        ],
      ),
    );
  }
}