import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'app/constants/app_colors.dart';
import 'core/services/audio_service.dart';
import 'core/services/auth_service.dart';
import 'features/auth/presentation/login_screen.dart';
import 'features/lobby/presentation/lobby_screen.dart';

bool isFirebaseInitialized = false;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    isFirebaseInitialized = true;
  } catch (e) {
    debugPrint('Firebase init error: $e');
    isFirebaseInitialized = false;
  }
  runApp(const ProviderScope(child: BinaryBlitzApp()));
}

class BinaryBlitzApp extends StatefulWidget {
  const BinaryBlitzApp({super.key});

  @override
  State<BinaryBlitzApp> createState() => _BinaryBlitzAppState();
}

class _BinaryBlitzAppState extends State<BinaryBlitzApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      AudioService.pauseBGM();
    } else if (state == AppLifecycleState.resumed) {
      AudioService.resumeBGM();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => AudioService.ensureBGMStarted(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'Binary Blitz',
        theme: ThemeData.dark().copyWith(
          scaffoldBackgroundColor: AppColors.background,
        ),
        home: const AuthGate(),
      ),
    );
  }
}

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    if (!isFirebaseInitialized) {
      return const LoginScreen();
    }

    final authService = AuthService();

    return StreamBuilder<User?>(
      stream: authService.authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(
              child: CircularProgressIndicator(color: AppColors.primaryNeon),
            ),
          );
        }
        if (snapshot.hasData && snapshot.data != null) {
          return const LobbyScreen();
        }
        return const LoginScreen();
      },
    );
  }
}