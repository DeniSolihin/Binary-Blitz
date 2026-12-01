import 'package:flutter/material.dart';
import '../../../app/constants/app_colors.dart';
import '../../../core/services/audio_service.dart';
import '../../../core/services/auth_service.dart';
import '../../../main.dart';
import '../../lobby/presentation/lobby_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthService _authService = AuthService();
  bool _isLoading = false;

  void _showError(String message) {
    if (!mounted) return;
    final readableMsg = message.contains('10')
        ? 'Login Google gagal (Kode 10: SHA-1 APK belum didaftarkan di Firebase Console).'
        : message;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(readableMsg),
        backgroundColor: Colors.redAccent,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 5),
      ),
    );
  }

  Future<void> _handleGuestLogin() async {
    if (!isFirebaseInitialized) {
      AudioService.playBGM();
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (context) => const LobbyScreen()),
      );
      return;
    }

    setState(() => _isLoading = true);
    final user = await _authService.signInAsGuest();
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (user != null) {
      AudioService.playBGM();
    } else if (AuthService.lastError != null) {
      _showError(AuthService.lastError!);
    }
  }

  Future<void> _handleGoogleLogin() async {
    setState(() => _isLoading = true);
    final user = await _authService.signInWithGoogle();
    if (!mounted) return;
    setState(() => _isLoading = false);

    if (user != null) {
      AudioService.playBGM();
    } else if (AuthService.lastError != null) {
      _showError(AuthService.lastError!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.memory,
                size: 80,
                color: AppColors.primaryNeon,
              ),
              const SizedBox(height: 16),
              const Text(
                'BINARY BLITZ',
                style: TextStyle(
                  color: AppColors.primaryNeon,
                  fontSize: 32,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Kuasai Konversi Biner, Desimal & Hexadesimal',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white60, fontSize: 14),
              ),
              const SizedBox(height: 48),
              if (_isLoading)
                const CircularProgressIndicator(color: AppColors.primaryNeon)
              else ...[
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.g_mobiledata, size: 28),
                    label: const Text(
                      'MASUK DENGAN GOOGLE',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: _handleGoogleLogin,
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryNeon,
                      side: const BorderSide(color: AppColors.primaryNeon),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: const Icon(Icons.person_outline),
                    label: const Text(
                      'MAIN SEBAGAI GUEST',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: _handleGuestLogin,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}