import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../app/constants/app_colors.dart';
import '../../../core/services/audio_service.dart';
import '../../gameplay/domain/game_state.dart';

class PvpScreen extends StatefulWidget {
  final NumberSystem numberSystem;
  final DifficultyLevel difficulty;

  const PvpScreen({
    super.key,
    this.numberSystem = NumberSystem.decimal,
    this.difficulty = DifficultyLevel.normal,
  });

  @override
  State<PvpScreen> createState() => _PvpScreenState();
}

class _PvpScreenState extends State<PvpScreen> {
  final Random _random = Random();
  Timer? _timer;
  Timer? _p1FreezeTimer;
  Timer? _p2FreezeTimer;

  int _targetValue = 12;
  List<int> _p1Bits = [0, 0, 0, 0, 0];
  List<int> _p2Bits = [0, 0, 0, 0, 0];
  List<PowerType> _p1Powers = [];
  List<PowerType> _p2Powers = [];

  int _p1Score = 0;
  int _p2Score = 0;
  int _p1Shield = 0;
  int _p2Shield = 0;
  bool _p1Frozen = false;
  bool _p2Frozen = false;
  String? _p1Banner;
  String? _p2Banner;

  int _remainingSeconds = 60;
  bool _isGameOver = false;
  bool _isMuted = AudioService.isMuted;

  bool get _isHex => widget.numberSystem == NumberSystem.hexadecimal;
  bool get _isHard => widget.difficulty == DifficultyLevel.hard;

  int get _bitLength {
    if (_isHex) {
      return _isHard ? 8 : 4;
    }
    return _isHard ? 6 : 5;
  }

  @override
  void initState() {
    super.initState();
    AudioService.playBGM();
    _startMatch();
  }

  void _startMatch() {
    _timer?.cancel();
    _p1FreezeTimer?.cancel();
    _p2FreezeTimer?.cancel();
    AudioService.stopWarning();
    AudioService.ensureBGMStarted();

    setState(() {
      _p1Score = 0;
      _p2Score = 0;
      _p1Shield = 0;
      _p2Shield = 0;
      _p1Frozen = false;
      _p2Frozen = false;
      _p1Banner = null;
      _p2Banner = null;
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

  List<PowerType> _generatePowers(int bitLen, int target) {
    if (!_isHard) return List<PowerType>.filled(bitLen, PowerType.none);
    final List<PowerType> powers = List.filled(bitLen, PowerType.none);
    const List<PowerType> available = [
      PowerType.superTime,
      PowerType.freezeTime,
      PowerType.doubleScore,
      PowerType.shield,
      PowerType.ultimate,
    ];

    final List<int> activeIndices = [];
    for (int i = 0; i < bitLen; i++) {
      final mask = 1 << (bitLen - 1 - i);
      if ((target & mask) != 0) activeIndices.add(i);
    }

    if (activeIndices.isNotEmpty) {
      activeIndices.shuffle(_random);
      powers[activeIndices.first] = available[_random.nextInt(available.length)];
    }

    final List<int> others = List.generate(bitLen, (i) => i)
      ..removeWhere((i) => powers[i] != PowerType.none)
      ..shuffle(_random);
    if (others.isNotEmpty) {
      powers[others.first] = available[_random.nextInt(available.length)];
    }
    return powers;
  }

  void _nextQuestion() {
    final len = _bitLength;
    if (_isHex && len == 8) {
      _targetValue = _random.nextInt(240) + 16;
    } else {
      _targetValue = _random.nextInt((1 << len) - 1) + 1;
    }
    _p1Bits = List<int>.filled(len, 0);
    _p2Bits = List<int>.filled(len, 0);
    _p1Powers = _generatePowers(len, _targetValue);
    _p2Powers = _generatePowers(len, _targetValue);
  }

  String _formatTarget() {
    if (_isHex) {
      final pad = _bitLength == 8 ? 2 : 1;
      return '0x${_targetValue.toRadixString(16).toUpperCase().padLeft(pad, '0')}';
    }
    return '$_targetValue';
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

  void _freezeOpponent({required bool freezeP2}) {
    if (freezeP2) {
      _p2FreezeTimer?.cancel();
      _p2Frozen = true;
      _p2Banner = '❄️ DIBEKUKAN LAWAN (5d)!';
      _p2FreezeTimer = Timer(const Duration(seconds: 5), () {
        if (mounted) {
          setState(() {
            _p2Frozen = false;
            _p2Banner = null;
          });
        }
      });
    } else {
      _p1FreezeTimer?.cancel();
      _p1Frozen = true;
      _p1Banner = '❄️ DIBEKUKAN LAWAN (5d)!';
      _p1FreezeTimer = Timer(const Duration(seconds: 5), () {
        if (mounted) {
          setState(() {
            _p1Frozen = false;
            _p1Banner = null;
          });
        }
      });
    }
  }

  void _handlePlayerTap({required bool isP1, required int index}) {
    if (_isGameOver) return;
    if (isP1 && _p1Frozen) return;
    if (!isP1 && _p2Frozen) return;

    AudioService.playTapSFX();
    setState(() {
      final bits = isP1 ? _p1Bits : _p2Bits;
      final powers = isP1 ? _p1Powers : _p2Powers;
      bits[index] = bits[index] == 0 ? 1 : 0;

      final sum = _calculateSum(bits);
      if (sum == _targetValue) {
        int earned = _isHard ? 20 : 10;
        String? banner;
        bool triggeredPower = false;

        if (_isHard) {
          for (int i = 0; i < bits.length; i++) {
            if (bits[i] == 1) {
              switch (powers[i]) {
                case PowerType.superTime:
                  _remainingSeconds += 10;
                  banner = '⚡ SUPER TIME! (+10 Detik)';
                  triggeredPower = true;
                  break;
                case PowerType.freezeTime:
                  _freezeOpponent(freezeP2: isP1);
                  banner = '❄️ BEKUKAN LAWAN 5 DETIK!';
                  triggeredPower = true;
                  break;
                case PowerType.doubleScore:
                  earned *= 2;
                  banner = '✨ 2X SKOR! (+$earned Poin)';
                  triggeredPower = true;
                  break;
                case PowerType.shield:
                  if (isP1) {
                    _p1Shield = 3;
                  } else {
                    _p2Shield = 3;
                  }
                  banner = '🛡️ SHIELD AKTIF (3x)!';
                  triggeredPower = true;
                  break;
                case PowerType.ultimate:
                  earned *= 2;
                  _freezeOpponent(freezeP2: isP1);
                  banner = '👑 ULTIMATE! (2x Skor & Bekukan Lawan)';
                  triggeredPower = true;
                  break;
                case PowerType.none:
                  break;
              }
            }
          }
        }

        if (isP1) {
          _p1Score += earned;
          _p1Banner = banner;
        } else {
          _p2Score += earned;
          _p2Banner = banner;
        }

        if (triggeredPower) {
          AudioService.playCorrectWithBonusSFX();
        } else {
          AudioService.playCorrectSFX();
        }
        HapticFeedback.lightImpact();
        _nextQuestion();
      } else if (sum > _targetValue) {
        AudioService.playWrongSFX();
        final currentShield = isP1 ? _p1Shield : _p2Shield;
        if (currentShield > 0) {
          if (isP1) {
            _p1Shield--;
            _p1Bits = List<int>.filled(_bitLength, 0);
            _p1Banner = '🛡️ SHIELD MELINDUNGI (Sisa $_p1Shield)';
          } else {
            _p2Shield--;
            _p2Bits = List<int>.filled(_bitLength, 0);
            _p2Banner = '🛡️ SHIELD MELINDUNGI (Sisa $_p2Shield)';
          }
        } else {
          final penalty = _isHard ? 10 : 5;
          if (isP1) {
            _p1Score = max(0, _p1Score - penalty);
            _p1Bits = List<int>.filled(_bitLength, 0);
            _p1Banner = 'Salah! -$penalty Skor';
          } else {
            _p2Score = max(0, _p2Score - penalty);
            _p2Bits = List<int>.filled(_bitLength, 0);
            _p2Banner = 'Salah! -$penalty Skor';
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _p1FreezeTimer?.cancel();
    _p2FreezeTimer?.cancel();
    AudioService.stopWarning();
    super.dispose();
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

  Widget _buildTargetBadge({required Color color}) {
    final targetStr = _formatTarget();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color, width: 2),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            targetStr,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.bold,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 3),
          Container(
            width: 28,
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

  Widget _buildDoorButton({
    required int index,
    required List<int> bits,
    required List<PowerType> powers,
    required Color accentColor,
    required bool isFrozen,
    required VoidCallback onTap,
    required double height,
  }) {
    final val = bits[index];
    final pType = index < powers.length ? powers[index] : PowerType.none;
    final pIcon = _getPowerIcon(pType);
    final pColor = _getPowerColor(pType);

    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 3.0),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: isFrozen ? null : onTap,
            borderRadius: BorderRadius.circular(11),
            child: Container(
              width: double.infinity,
              height: height,
              decoration: BoxDecoration(
                color: isFrozen
                    ? Colors.cyan.withValues(alpha: 0.25)
                    : (val == 1 ? accentColor : AppColors.background),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: isFrozen
                      ? Colors.cyanAccent
                      : (val == 1
                          ? accentColor
                          : (pIcon != null ? pColor : Colors.white24)),
                  width: pIcon != null ? 2.2 : 1.6,
                ),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    '$val',
                    style: TextStyle(
                      color: val == 1 ? Colors.black : Colors.white,
                      fontSize: height < 50 ? 20 : 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (pIcon != null)
                    Positioned(
                      top: 3,
                      right: 4,
                      child: Icon(
                        pIcon,
                        size: 13,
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

  Widget _buildPlayerZone({
    required bool isP1,
    required String playerName,
    required int score,
    required int shield,
    required bool isFrozen,
    required String? banner,
    required List<int> bits,
    required List<PowerType> powers,
    required Color accentColor,
    bool isRotated = false,
  }) {
    final targetStr = _formatTarget();
    final isEightBit = _isHex && bits.length == 8;

    final zoneBox = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: accentColor.withValues(alpha: 0.45)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Text(
                    playerName,
                    style: TextStyle(
                      color: accentColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  if (shield > 0) ...[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.blueAccent.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.blueAccent),
                      ),
                      child: Text(
                        '🛡️$shield',
                        style: const TextStyle(
                          color: Colors.blueAccent,
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              Text(
                'SKOR: $score',
                style: TextStyle(
                  color: accentColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
            ],
          ),

          if (banner != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: isFrozen
                    ? Colors.cyanAccent.withValues(alpha: 0.2)
                    : accentColor.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isFrozen ? Colors.cyanAccent : accentColor,
                ),
              ),
              child: Text(
                banner,
                style: TextStyle(
                  color: isFrozen ? Colors.cyanAccent : accentColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 11,
                ),
              ),
            ),

          _buildTargetBadge(color: accentColor),

          if (isEightBit)
            Column(
              children: [
                Text(
                  'KIRI (${targetStr[2]}) • KANAN (${targetStr[3]})',
                  style: const TextStyle(
                    color: AppColors.accentYellow,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: List.generate(
                    4,
                    (idx) => _buildDoorButton(
                      index: idx,
                      bits: bits,
                      powers: powers,
                      accentColor: accentColor,
                      isFrozen: isFrozen,
                      onTap: () => _handlePlayerTap(isP1: isP1, index: idx),
                      height: 44,
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                Row(
                  children: List.generate(
                    4,
                    (i) => _buildDoorButton(
                      index: i + 4,
                      bits: bits,
                      powers: powers,
                      accentColor: accentColor,
                      isFrozen: isFrozen,
                      onTap: () => _handlePlayerTap(isP1: isP1, index: i + 4),
                      height: 44,
                    ),
                  ),
                ),
              ],
            )
          else
            Row(
              children: List.generate(
                bits.length,
                (idx) => _buildDoorButton(
                  index: idx,
                  bits: bits,
                  powers: powers,
                  accentColor: accentColor,
                  isFrozen: isFrozen,
                  onTap: () => _handlePlayerTap(isP1: isP1, index: idx),
                  height: 62,
                ),
              ),
            ),
        ],
      ),
    );

    return Expanded(
      child: isRotated ? RotatedBox(quarterTurns: 2, child: zoneBox) : zoneBox,
    );
  }

  Widget _buildTimerPill({bool rotated = false}) {
    final pill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: _remainingSeconds <= 10
            ? Colors.redAccent.withValues(alpha: 0.25)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(18),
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
          fontSize: 14,
        ),
      ),
    );
    return rotated ? RotatedBox(quarterTurns: 2, child: pill) : pill;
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
                // Area Player 2 (Atas)
                _buildPlayerZone(
                  isP1: false,
                  playerName: 'PLAYER 2',
                  score: _p2Score,
                  shield: _p2Shield,
                  isFrozen: _p2Frozen,
                  banner: _p2Banner,
                  bits: _p2Bits,
                  powers: _p2Powers,
                  accentColor: AppColors.secondaryNeon,
                  isRotated: true,
                ),

                // Bar Tengah dengan Timer Menghadap Player 1 DAN Player 2
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                      _buildTimerPill(rotated: false),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${_isHex ? "HEX" : "DEC"}•${_isHard ? "HARD" : "NORM"}',
                          style: const TextStyle(
                            color: Colors.white60,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      _buildTimerPill(rotated: true),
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

                // Area Player 1 (Bawah)
                _buildPlayerZone(
                  isP1: true,
                  playerName: 'PLAYER 1',
                  score: _p1Score,
                  shield: _p1Shield,
                  isFrozen: _p1Frozen,
                  banner: _p1Banner,
                  bits: _p1Bits,
                  powers: _p1Powers,
                  accentColor: AppColors.primaryNeon,
                ),
              ],
            ),

            // Overlay Pemenang saat waktu habis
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
                              child: const Text('KE LOBBY'),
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