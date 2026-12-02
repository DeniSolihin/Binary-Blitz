import 'package:flutter/material.dart';
import '../../../app/constants/app_colors.dart';

class PostMatchDialog extends StatelessWidget {
  final int finalScore;
  final int targetValue;
  final VoidCallback onRestart;
  final VoidCallback? onBackToLobby;

  const PostMatchDialog({
    super.key,
    required this.finalScore,
    required this.targetValue,
    required this.onRestart,
    this.onBackToLobby,
  });

  @override
  Widget build(BuildContext context) {
    final binaryStr = targetValue.toRadixString(2).padLeft(8, '0');
    final hexStr = '0x${targetValue.toRadixString(16).toUpperCase().padLeft(2, '0')}';

    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: Colors.redAccent, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'EVALUASI PERMAINAN',
              style: TextStyle(
                color: Colors.redAccent,
                fontSize: 19,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Skor Akhir: $finalScore',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Analisis Soal Terakhir:',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '• Desimal: $targetValue',
                    style: const TextStyle(color: Colors.white, fontSize: 13.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '• Biner: $binaryStr',
                    style: const TextStyle(
                        color: AppColors.primaryNeon, fontSize: 13.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '• Hex: $hexStr',
                    style: const TextStyle(
                        color: Colors.pinkAccent, fontSize: 13.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white38),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).pop();
                      onBackToLobby?.call();
                    },
                    child: const Text(
                      'KE LOBBY',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryNeon,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    onPressed: () {
                      Navigator.of(context).pop();
                      onRestart();
                    },
                    child: const Text(
                      'MAIN LAGI',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}