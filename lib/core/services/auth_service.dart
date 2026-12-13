import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../main.dart';

class AuthService {
  FirebaseAuth get _auth => FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);

  static String? lastError;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => isFirebaseInitialized ? _auth.currentUser : null;

  Future<UserCredential?> signInAsGuest() async {
    lastError = null;
    if (!isFirebaseInitialized) {
      lastError = 'Firebase belum aktif di platform ini.';
      return null;
    }
    try {
      final cred = await _auth.signInAnonymously();
      // Tidak di-await: login tidak boleh macet kalau Firestore lambat/offline.
      unawaited(_syncUserMetadataOnly(cred.user, isGuest: true));
      return cred;
    } on FirebaseAuthException catch (e) {
      lastError = 'Guest gagal [${e.code}]: ${e.message}';
      debugPrint('GUEST ERR: $lastError');
      return null;
    } catch (e) {
      lastError = 'Guest gagal: $e';
      debugPrint('GUEST ERR: $lastError');
      return null;
    }
  }

  Future<UserCredential?> signInWithGoogle() async {
    lastError = null;
    if (!isFirebaseInitialized) {
      lastError =
          'Firebase belum dikonfigurasi untuk Web. Jalankan di Android atau jalankan flutterfire configure.';
      return null;
    }
    try {
      UserCredential cred;

      if (kIsWeb) {
        final GoogleAuthProvider googleProvider = GoogleAuthProvider();
        googleProvider.addScope('email');
        googleProvider.addScope('profile');
        cred = await _auth.signInWithPopup(googleProvider);
      } else {
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        if (googleUser == null) {
          lastError = 'Login dibatalkan atau tidak ada akun yang dipilih.';
          debugPrint('GOOGLE: $lastError');
          return null;
        }

        final GoogleSignInAuthentication googleAuth =
            await googleUser.authentication;

        final OAuthCredential credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );

        cred = await _auth.signInWithCredential(credential);
      }

      // Tidak di-await: login tidak boleh macet kalau Firestore lambat/offline.
      unawaited(_syncUserMetadataOnly(cred.user, isGuest: false));
      return cred;
    } on FirebaseAuthException catch (e) {
      lastError = 'Firebase [${e.code}]: ${e.message}';
      debugPrint('GOOGLE ERR: $lastError');
      return null;
    } catch (e) {
      lastError = 'Google gagal: $e';
      debugPrint('GOOGLE ERR: $lastError');
      return null;
    }
  }

  // Hanya menyimpan metadata email/isGuest dengan merge: true
  // tanpa menyentuh username, coins, highScore, maupun totalSolved.
  Future<void> _syncUserMetadataOnly(User? user, {required bool isGuest}) async {
    if (user == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .set({
        'uid': user.uid,
        'email': user.email ?? '',
        'isGuest': isGuest,
        'lastLoginAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)).timeout(const Duration(seconds: 10));
      debugPrint('[BB] META ok users/${user.uid}');
    } on TimeoutException {
      debugPrint('[BB] META timeout users/${user.uid} (masih antre di cache)');
    } catch (e) {
      debugPrint('[BB] META ERR users/${user.uid}: $e');
    }
  }

  Future<void> signOut() async {
    if (!isFirebaseInitialized) return;
    try {
      if (!kIsWeb) {
        await _googleSignIn.signOut();
      }
    } catch (e) {
      debugPrint('[BB] signOut Google ERR: $e');
    }
    await _auth.signOut();
  }
}