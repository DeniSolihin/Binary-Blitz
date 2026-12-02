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

  const LeaderboardEntry({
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
  static const String _localCacheKey = 'bb_global_leaderboard_cache';

  Future<void> _saveLocalCache(LeaderboardEntry entry) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getStringList(_localCacheKey) ?? [];
      final Map<String, LeaderboardEntry> entries = {};

      for (final item in rawList) {
        final parsed = LeaderboardEntry.fromJson(
            jsonDecode(item) as Map<String, dynamic>);
        entries[parsed.userId] = parsed;
      }

      final existing = entries[entry.userId];
      final bestScore =
          existing != null ? max(existing.score, entry.score) : entry.score;

      entries[entry.userId] = LeaderboardEntry(
        userId: entry.userId,
        username: entry.username,
        score: bestScore,
      );

      final encoded = entries.values.map((e) => jsonEncode(e.toJson())).toList();
      await prefs.setStringList(_localCacheKey, encoded);
    } catch (e) {
      debugPrint('Local leaderboard cache error: $e');
    }
  }

  Future<List<LeaderboardEntry>> _loadLocalCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawList = prefs.getStringList(_localCacheKey) ?? [];
      return rawList
          .map((item) => LeaderboardEntry.fromJson(
              jsonDecode(item) as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> submitScore({
    required String userId,
    required String username,
    required int score,
  }) async {
    final cleanName = username.trim().isEmpty ? 'Player' : username.trim();
    final safeScore = max(0, score);

    await _saveLocalCache(
      LeaderboardEntry(
        userId: userId,
        username: cleanName,
        score: safeScore,
      ),
    );

    if (!isFirebaseInitialized) return;

    try {
      final docRef =
          FirebaseFirestore.instance.collection('leaderboard').doc(userId);
      final snap = await docRef.get().timeout(const Duration(seconds: 5));
      int finalScore = safeScore;
      if (snap.exists && snap.data() != null) {
        final existingScore = (snap.data()!['score'] as num?)?.toInt() ?? 0;
        finalScore = max(existingScore, safeScore);
      }

      await docRef.set({
        'userId': userId,
        'username': cleanName,
        'score': finalScore,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 5));

      lastFirestoreError = null;
    } catch (e) {
      lastFirestoreError = e.toString();
      debugPrint('Leaderboard submitScore error: $e');
    }
  }

  Future<List<LeaderboardEntry>> fetchTopScores() async {
    final Map<String, LeaderboardEntry> merged = {};

    final localEntries = await _loadLocalCache();
    for (final entry in localEntries) {
      merged[entry.userId] = entry;
    }

    if (isFirebaseInitialized) {
      try {
        final query = await FirebaseFirestore.instance
            .collection('leaderboard')
            .orderBy('score', descending: true)
            .limit(50)
            .get()
            .timeout(const Duration(seconds: 6));

        for (final doc in query.docs) {
          final data = doc.data();
          final uid = (data['userId'] ?? doc.id).toString();
          final name = (data['username'] ?? 'Player').toString();
          final sc = (data['score'] as num?)?.toInt() ?? 0;

          final existing = merged[uid];
          merged[uid] = LeaderboardEntry(
            userId: uid,
            username: name,
            score: existing != null ? max(existing.score, sc) : sc,
          );
        }
        lastFirestoreError = null;
      } catch (e) {
        lastFirestoreError = e.toString();
        debugPrint('Leaderboard fetch error: $e');
      }
    }

    final result = merged.values.toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    return result;
  }
}