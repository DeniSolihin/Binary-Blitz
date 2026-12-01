import 'package:flutter/material.dart';
import '../../../../app/constants/app_colors.dart';

class TutorialDialog extends StatefulWidget {
  const TutorialDialog({super.key});

  static void show(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const TutorialDialog(),
    );
  }

  @override
  State<TutorialDialog> createState() => _TutorialDialogState();
}

class _TutorialDialogState extends State<TutorialDialog> {
  bool _showHexGuide = false;

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: _showHexGuide ? AppColors.accentYellow : AppColors.primaryNeon,
          width: 2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.school,
                        color: _showHexGuide
                            ? AppColors.accentYellow
                            : AppColors.primaryNeon,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'PANDUAN PEMULA',
                        style: TextStyle(
                          color: _showHexGuide
                              ? AppColors.accentYellow
                              : AppColors.primaryNeon,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white54),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // Tombol Pilih Penjelasan: Desimal vs Hexadesimal
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _showHexGuide = false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: !_showHexGuide
                              ? AppColors.primaryNeon
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '1. MODE DESIMAL',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: !_showHexGuide ? Colors.black : Colors.white70,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _showHexGuide = true),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: _showHexGuide
                              ? AppColors.accentYellow
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '2. MODE HEXADESIMAL',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: _showHexGuide ? Colors.black : Colors.white70,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(color: Colors.white24, height: 22),

              if (!_showHexGuide) ...[
                const Text(
                  'Apa itu Biner & Desimal?',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Komputer hanya mengenal angka 0 (Mati) dan 1 (Nyala). Setiap kotak tombol punya nilai tetap dari kanan ke kiri: 1, 2, 4, 8, 16, dst.\n\n'
                  'Tugasmu: Tekan kotak menjadi angka 1 agar jumlah nilainya sama dengan angka soal!',
                  style: TextStyle(
                      color: Colors.white70, fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: const [
                    _BitCard(value: '16', bit: '1'),
                    _BitCard(value: '8', bit: '1'),
                    _BitCard(value: '4', bit: '0'),
                    _BitCard(value: '2', bit: '0'),
                    _BitCard(value: '1', bit: '1'),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Contoh soal angka 25:\nNyalakan kotak 16, 8, dan 1 → 16 + 8 + 1 = 25!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.primaryNeon,
                      fontWeight: FontWeight.bold,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ] else ...[
                const Text(
                  'Apa itu Hexadesimal (0x...)?',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Hexadesimal memakai 16 simbol: angka 0 sampai 9, lalu dilanjutkan huruf A sampai F untuk menggantikan angka 10 sampai 15:\n'
                  '• A = 10    • B = 11    • C = 12\n'
                  '• D = 13    • E = 14    • F = 15',
                  style: TextStyle(
                      color: Colors.white70, fontSize: 12.5, height: 1.4),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    'Contoh 1 Digit (Tutorial & Normal): Soal 0xB\n'
                    'Huruf B = 11. Pakai 4 kotak (8, 4, 2, 1):\n'
                    'Nyalakan 8 + 2 + 1 = 11 (Biner: 1011).\n\n'
                    'Contoh 2 Digit (Mode Hard): Soal 0x2A\n'
                    '• 4 kotak KIRI buat angka 2 (0010)\n'
                    '• 4 kotak KANAN buat huruf A = 10 (1010)',
                    style: TextStyle(
                      color: AppColors.accentYellow,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 16),
              const Text(
                'Perbedaan Tingkat Kesulitan:',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                '• Tutorial: Angka bantuan tampil di atas kotak, tanpa batas waktu.\n'
                '• Normal: Angka bantuan disembunyikan (uji ingatan), waktu 60 detik.\n'
                '• Hard: Tanpa angka bantuan + muncul Power-Up spesial di kotak!',
                style: TextStyle(
                    color: Colors.white70, fontSize: 12, height: 1.35),
              ),
              const SizedBox(height: 18),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _showHexGuide
                        ? AppColors.accentYellow
                        : AppColors.primaryNeon,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(
                    'SAYA PAHAM!',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BitCard extends StatelessWidget {
  final String value;
  final String bit;

  const _BitCard({required this.value, required this.bit});

  @override
  Widget build(BuildContext context) {
    final isActive = bit == '1';
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(color: Colors.white54, fontSize: 11),
        ),
        const SizedBox(height: 4),
        Container(
          width: 38,
          height: 46,
          decoration: BoxDecoration(
            color: isActive ? AppColors.primaryNeon : AppColors.background,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isActive ? AppColors.primaryNeon : Colors.white24,
            ),
          ),
          child: Center(
            child: Text(
              bit,
              style: TextStyle(
                color: isActive ? Colors.black : Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 18,
              ),
            ),
          ),
        ),
      ],
    );
  }
}