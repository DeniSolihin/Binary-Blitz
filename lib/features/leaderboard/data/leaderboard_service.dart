import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../main.dart';

class LeaderboardEntry {
  final String userId;
  final String username;
  final int score;

  LeaderboardEntry({
    required this.userId,
    required this.username,
    required this.score,
  });

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'username': username,
        'score': score,
      };

  factory LeaderboardEntry.fromJson(Map<String, dynamic> json) {
    return LeaderboardEntry(
      userId: (json['userId'] ?? '').toString(),
      username: (json['username'] ?? 'Player').toString(),
      score: (json['score'] as num?)?.toInt() ?? 0,
    );
  }
}

class LeaderboardService {
  static String? lastFirestoreError;

  Future<void> submitScore({
    required String userId,
    required String username,
    required int score,
  }) async {
    if (score <= 0) return;

    // 1. Simpan ke cache lokal terlebih dahulu
    await _saveLocalScore(userId: userId, username: username, score: score);

    // 2. Simpan ke Cloud Firestore
    if (!isFirebaseInitialized) return;
    try {
      final docRef =
          FirebaseFirestore.instance.collection('leaderboard').doc(userId);
      final existing = await docRef.get();
      final prevScore =
          (existing.data()?['score'] as num?)?.toInt() ?? 0;

      if (score >= prevScore) {
        await docRef.set({
          'userId': userId,
          'username': username,
          'score': score,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
      lastFirestoreError = null;
    } catch (e) {
      lastFirestoreError = e.toString();
      debugPrint('Leaderboard Firestore write error: $e');
    }
  }

  Future<void> _saveLocalScore({
    required String userId,
    required String username,
    required int score,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('bb_local_leaderboard') ?? '[]';
    final List<dynamic> decoded = jsonDecode(raw);
    final entries =
        decoded.map((e) => LeaderboardEntry.fromJson(e)).toList();

    final idx = entries.indexWhere((e) => e.userId == userId);
    if (idx >= 0) {
      final best = max(entries[idx].score, score);
      entries[idx] = LeaderboardEntry(
        userId: userId,
        username: username,
        score: best,
      );
    } else {
      entries.add(LeaderboardEntry(
        userId: userId,
        username: username,
        score: score,
      ));
    }

    entries.sort((a, b) => b.score.compareTo(a.score));
    await prefs.setString(
      'bb_local_leaderboard',
      jsonEncode(entries.map((e) => e.toJson()).toList()),
    );
  }

  Future<List<LeaderboardEntry>> fetchTopScores() async {
    final Map<String, LeaderboardEntry> merged = {};

    // Ambil dari lokal
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('bb_local_leaderboard') ?? '[]';
    final List<dynamic> decoded = jsonDecode(raw);
    for (final item in decoded) {
      final entry = LeaderboardEntry.fromJson(item);
      merged[entry.userId] = entry;
    }

    // Ambil dari Cloud Firestore
    if (isFirebaseInitialized) {
      try {
        final snapshot = await FirebaseFirestore.instance
            .collection('leaderboard')
            .orderBy('score', descending: true)
            .limit(30)
            .get();

        for (final doc in snapshot.docs) {
          final entry = LeaderboardEntry.fromJson(doc.data());
          final key = entry.userId.isNotEmpty ? entry.userId : doc.id;
          if (!merged.containsKey(key) || entry.score >= merged[key]!.score) {
            merged[key] = LeaderboardEntry(
              userId: key,
              username: entry.username,
              score: entry.score,
            );
          }
        }
        lastFirestoreError = null;
      } catch (e) {
        lastFirestoreError = e.toString();
        debugPrint('Leaderboard Firestore read error: $e');
      }
    }

    final result = merged.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    return result;
  }
}