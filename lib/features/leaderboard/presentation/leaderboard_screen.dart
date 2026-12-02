import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../app/constants/app_colors.dart';
import '../../../main.dart';
import '../../gameplay/providers/game_provider.dart';
import '../data/leaderboard_service.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});

  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

class _LeaderboardScreenState extends ConsumerState<LeaderboardScreen> {
  final LeaderboardService _service = LeaderboardService();
  late Future<List<LeaderboardEntry>> _scoresFuture;

  @override
  void initState() {
    super.initState();
    _scoresFuture = _syncAndFetch();
  }

  Future<List<LeaderboardEntry>> _syncAndFetch() async {
    await ref.read(gameProvider.notifier).syncHighScoreToLeaderboard();
    return _service.fetchTopScores();
  }

  void _refresh() {
    setState(() {
      _scoresFuture = _syncAndFetch();
    });
  }

  @override
  Widget build(BuildContext context) {
    final currentUid =
        isFirebaseInitialized ? FirebaseAuth.instance.currentUser?.uid : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text(
          'GLOBAL LEADERBOARD',
          style: TextStyle(
            color: AppColors.primaryNeon,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppColors.primaryNeon),
            onPressed: _refresh,
          ),
        ],
      ),
      body: FutureBuilder<List<LeaderboardEntry>>(
        future: _scoresFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primaryNeon),
            );
          }

          final entries = snapshot.data ?? [];
          final firestoreErr = LeaderboardService.lastFirestoreError;

          return Column(
            children: [
              if (firestoreErr != null &&
                  firestoreErr.contains('permission-denied'))
                Container(
                  width: double.infinity,
                  margin: const EdgeInsets.all(12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orangeAccent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.orangeAccent),
                  ),
                  child: const Text(
                    'Info: Firestore Rules masih tertutup. Pastikan Rules berisi: allow read, write: if request.auth != null;',
                    style: TextStyle(color: Colors.orangeAccent, fontSize: 11.5),
                  ),
                ),
              Expanded(
                child: entries.isEmpty
                    ? const Center(
                        child: Text(
                          'Belum ada skor tercatat.',
                          style: TextStyle(color: Colors.white54),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: entries.length,
                        itemBuilder: (context, index) {
                          final item = entries[index];
                          final rank = index + 1;
                          final isMe = (currentUid != null &&
                                  item.userId == currentUid) ||
                              (currentUid == null &&
                                  item.userId == 'guest_local');

                          Color rankColor = Colors.white70;
                          if (rank == 1) rankColor = AppColors.accentYellow;
                          if (rank == 2) rankColor = Colors.grey.shade300;
                          if (rank == 3) rankColor = Colors.orangeAccent;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 14),
                            decoration: BoxDecoration(
                              color: isMe
                                  ? AppColors.primaryNeon.withValues(alpha: 0.15)
                                  : AppColors.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isMe
                                    ? AppColors.primaryNeon
                                    : (rank <= 3
                                        ? rankColor.withValues(alpha: 0.5)
                                        : Colors.white12),
                              ),
                            ),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 34,
                                  child: Text(
                                    '#$rank',
                                    style: TextStyle(
                                      color: rankColor,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: Text(
                                    isMe
                                        ? '${item.username} (Kamu)'
                                        : item.username,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ),
                                Text(
                                  '${item.score} pts',
                                  style: TextStyle(
                                    color: rankColor,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}