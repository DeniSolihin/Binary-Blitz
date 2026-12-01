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
      await _syncUserProfile(cred.user, isGuest: true);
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

      await _syncUserProfile(cred.user, isGuest: false);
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

  Future<void> _syncUserProfile(User? user, {required bool isGuest}) async {
    if (user == null) return;
    try {
      final docRef =
          FirebaseFirestore.instance.collection('users').doc(user.uid);
      final snap = await docRef.get();
      if (!snap.exists) {
        await docRef.set({
          'uid': user.uid,
          'username': isGuest
              ? 'Guest_${user.uid.substring(0, 5)}'
              : (user.displayName ?? 'Player'),
          'email': user.email ?? '',
          'isGuest': isGuest,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }
    } catch (_) {}
  }

  Future<void> signOut() async {
    if (!isFirebaseInitialized) return;
    try {
      if (!kIsWeb) {
        await _googleSignIn.signOut();
      }
    } catch (_) {}
    await _auth.signOut();
  }
}