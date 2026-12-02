import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../app/constants/app_colors.dart';
import '../../../core/services/audio_service.dart';

class PvpScreen extends StatefulWidget {
  const PvpScreen({super.key});

  @override
  State<PvpScreen> createState() => _PvpScreenState();
}

class _PvpScreenState extends State<PvpScreen> {
  final Random _random = Random();
  Timer? _timer;

  int _targetValue = 12;
  List<int> _p1Bits = [0, 0, 0, 0, 0];
  List<int> _p2Bits = [0, 0, 0, 0, 0];
  int _p1Score = 0;
  int _p2Score = 0;
  int _remainingSeconds = 60;
  bool _isGameOver = false;
  bool _isMuted = AudioService.isMuted;

  @override
  void initState() {
    super.initState();
    AudioService.ensureBGMStarted();
    _startMatch();
  }

  void _startMatch() {
    _timer?.cancel();
    AudioService.stopWarning();
    AudioService.ensureBGMStarted();
    setState(() {
      _p1Score = 0;
      _p2Score = 0;
      _remainingSeconds = 60;
      _isGameOver = false;
      _nextQuestion();
    });

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_remainingSeconds > 1) {
        final nextSec = _remainingSeconds - 1;
        setState(() => _remainingSeconds = nextSec);
        AudioService.updateCountdownWarning(nextSec, isActive: !_isGameOver);
      } else {
        _timer?.cancel();
        AudioService.playGameOverSFX();
        setState(() {
          _remainingSeconds = 0;
          _isGameOver = true;
        });
      }
    });
  }

  void _nextQuestion() {
    _targetValue = _random.nextInt(31) + 1;
    _p1Bits = [0, 0, 0, 0, 0];
    _p2Bits = [0, 0, 0, 0, 0];
  }

  int _calculateSum(List<int> bits) {
    int sum = 0;
    for (int i = 0; i < bits.length; i++) {
      if (bits[i] == 1) {
        sum += (1 << (bits.length - 1 - i));
      }
    }
    return sum;
  }

  void _toggleP1(int index) {
    if (_isGameOver) return;
    AudioService.playTapSFX();
    setState(() {
      _p1Bits[index] = _p1Bits[index] == 0 ? 1 : 0;
      final sum = _calculateSum(_p1Bits);
      if (sum == _targetValue) {
        _p1Score += 10;
        AudioService.playCorrectSFX();
        HapticFeedback.lightImpact();
        _nextQuestion();
      } else if (sum > _targetValue) {
        AudioService.playWrongSFX();
        _p1Bits = [0, 0, 0, 0, 0];
      }
    });
  }

  void _toggleP2(int index) {
    if (_isGameOver) return;
    AudioService.playTapSFX();
    setState(() {
      _p2Bits[index] = _p2Bits[index] == 0 ? 1 : 0;
      final sum = _calculateSum(_p2Bits);
      if (sum == _targetValue) {
        _p2Score += 10;
        AudioService.playCorrectSFX();
        HapticFeedback.lightImpact();
        _nextQuestion();
      } else if (sum > _targetValue) {
        AudioService.playWrongSFX();
        _p2Bits = [0, 0, 0, 0, 0];
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    AudioService.stopWarning();
    super.dispose();
  }

  Widget _buildTargetBadge({required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$_targetValue',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 34,
              fontWeight: FontWeight.bold,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 30,
            height: 3.5,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlayerZone({
    required String playerName,
    required int score,
    required List<int> bits,
    required Color accentColor,
    required Function(int) onTap,
    bool isRotated = false,
  }) {
    final content = Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          border: Border.all(color: accentColor.withValues(alpha: 0.4)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  playerName,
                  style: TextStyle(
                    color: accentColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
                Text(
                  'SKOR: $score',
                  style: TextStyle(
                    color: accentColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
              ],
            ),
            _buildTargetBadge(color: accentColor),
            Row(
              children: List.generate(5, (index) {
                final val = bits[index];
                return Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3.5),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () => onTap(index),
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          width: double.infinity,
                          height: 68,
                          decoration: BoxDecoration(
                            color: val == 1 ? accentColor : AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: val == 1 ? accentColor : Colors.white24,
                              width: 1.8,
                            ),
                          ),
                          child: Center(
                            child: Text(
                              '$val',
                              style: TextStyle(
                                color: val == 1 ? Colors.black : Colors.white,
                                fontSize: 25,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );

    return isRotated ? RotatedBox(quarterTurns: 2, child: content) : content;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                _buildPlayerZone(
                  playerName: 'PLAYER 2',
                  score: _p2Score,
                  bits: _p2Bits,
                  accentColor: AppColors.secondaryNeon,
                  onTap: _toggleP2,
                  isRotated: true,
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  color: AppColors.background,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: () {
                          AudioService.stopWarning();
                          Navigator.pop(context);
                        },
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 18, vertical: 6),
                        decoration: BoxDecoration(
                          color: _remainingSeconds <= 10
                              ? Colors.redAccent.withValues(alpha: 0.25)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: _remainingSeconds <= 10
                                ? Colors.redAccent
                                : AppColors.accentYellow,
                          ),
                        ),
                        child: Text(
                          '⏱️ ${_remainingSeconds}s',
                          style: TextStyle(
                            color: _remainingSeconds <= 10
                                ? Colors.redAccent
                                : AppColors.accentYellow,
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          _isMuted ? Icons.volume_off : Icons.volume_up,
                          color: AppColors.primaryNeon,
                        ),
                        onPressed: () async {
                          await AudioService.toggleMute();
                          setState(() => _isMuted = AudioService.isMuted);
                        },
                      ),
                    ],
                  ),
                ),
                _buildPlayerZone(
                  playerName: 'PLAYER 1',
                  score: _p1Score,
                  bits: _p1Bits,
                  accentColor: AppColors.primaryNeon,
                  onTap: _toggleP1,
                ),
              ],
            ),
            if (_isGameOver)
              Container(
                color: Colors.black87,
                child: Center(
                  child: Container(
                    margin: const EdgeInsets.all(24),
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.primaryNeon, width: 2),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'HASIL PERTANDINGAN',
                          style: TextStyle(
                            color: AppColors.accentYellow,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _p1Score > _p2Score
                              ? '🏆 PLAYER 1 MENANG!'
                              : (_p2Score > _p1Score
                                  ? '🏆 PLAYER 2 MENANG!'
                                  : '🤝 SERI (DRAW)!'),
                          style: const TextStyle(
                            color: AppColors.primaryNeon,
                            fontWeight: FontWeight.bold,
                            fontSize: 22,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Player 1: $_p1Score  |  Player 2: $_p2Score',
                          style: const TextStyle(
                              color: Colors.white70, fontSize: 15),
                        ),
                        const SizedBox(height: 24),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            OutlinedButton(
                              onPressed: () {
                                AudioService.stopWarning();
                                Navigator.pop(context);
                              },
                              child: const Text('KEMBALI'),
                            ),
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.primaryNeon,
                                foregroundColor: Colors.black,
                              ),
                              onPressed: _startMatch,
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