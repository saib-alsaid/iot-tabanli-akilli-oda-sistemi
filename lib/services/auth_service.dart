// services/auth_service.dart
// ignore_for_file: file_names

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart';

class AuthService {
  static final AuthService _i = AuthService._();
  factory AuthService() => _i;
  AuthService._();

  final _auth = FirebaseAuth.instance;

  // ✅ الطريقة الصحيحة — GoogleSignIn() بدون .instance
  final _google = GoogleSignIn(
    // TODO (public build): set your Google OAuth Web client ID
    // (Firebase Console / google-services.json), then rebuild.
    serverClientId: 'YOUR_GOOGLE_SERVER_CLIENT_ID.apps.googleusercontent.com',
  );

  final _db = FirebaseDatabase.instanceFor(
    app: FirebaseDatabase.instance.app,
    databaseURL:
        'https://iot-tabanli-akilli-oda-sistemi-default-rtdb.firebaseio.com',
  );

  User? get currentUser => _auth.currentUser;
  Stream<User?> get authStream => _auth.authStateChanges();

  // ── Email / Password — تسجيل جديد ─────────────────────────────────────
  Future<UserCredential?> signUp(
      String email, String password, String name) async {
    final cred = await _auth.createUserWithEmailAndPassword(
        email: email, password: password);
    await cred.user?.updateDisplayName(name);
    if (cred.user != null) {
      await _saveUserToRTDB(
        uid: cred.user!.uid,
        name: name,
        email: email,
        provider: 'email',
      );
    }
    return cred;
  }

  // ── Email / Password — تسجيل دخول ─────────────────────────────────────
  Future<UserCredential?> signIn(String email, String password) async {
    final cred = await _auth.signInWithEmailAndPassword(
        email: email, password: password);
    if (cred.user != null) {
      await _db.ref('users/${cred.user!.uid}/profile').update({
        'lastLogin': ServerValue.timestamp,
      });
    }
    return cred;
  }

  // ── إعادة تعيين كلمة المرور ───────────────────────────────────────────
  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  // ── Google Sign-In ─────────────────────────────────────────────────────
  Future<UserCredential?> signInWithGoogle() async {
    try {
      // إلغاء أي جلسة سابقة لضمان ظهور شاشة اختيار الحساب
      await _google.signOut();

      // ✅ هذا هو الأمر الصحيح الذي يفتح شاشة اختيار حساب Google
      final GoogleSignInAccount? googleUser = await _google.signIn();

      // المستخدم أغلق الشاشة بدون اختيار
      if (googleUser == null) return null;

      // ✅ الحصول على بيانات المصادقة
      final GoogleSignInAuthentication googleAuth =
          // ignore: await_only_futures
          await googleUser.authentication;

      // التحقق من الـ idToken
      if (googleAuth.idToken == null) {
        throw FirebaseAuthException(
          code: 'invalid-credential',
          message:
              'Google idToken فارغ — تأكد من إضافة SHA-1 في Firebase Console وتحميل google-services.json الجديد',
        );
      }

      // ✅ إنشاء credential وتسجيل الدخول في Firebase
      final OAuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential cred =
          await _auth.signInWithCredential(credential);

      // حفظ بيانات المستخدم في RTDB
      if (cred.user != null) {
        await _saveUserToRTDB(
          uid: cred.user!.uid,
          name: cred.user!.displayName ??
              googleUser.displayName ??
              'User',
          email: cred.user!.email ?? googleUser.email,
          provider: 'google',
          photoUrl: cred.user!.photoURL ?? googleUser.photoUrl,
        );
      }

      return cred;
    } on FirebaseAuthException {
      rethrow;
    } catch (e) {
      final msg = e.toString();
      // المستخدم ألغى — ليس خطأ
      if (msg.contains('canceled') ||
          msg.contains('sign_in_canceled') ||
          msg.contains('12501') ||
          msg.contains('network_error')) {
        return null;
      }
      rethrow;
    }
  }

  // ── تسجيل الخروج ──────────────────────────────────────────────────────
  Future<void> signOut() async {
    try {
      await _google.signOut();
    } catch (_) {}
    await _auth.signOut();
  }

  // ── حفظ المستخدم في RTDB ──────────────────────────────────────────────
  Future<void> _saveUserToRTDB({
    required String uid,
    required String name,
    required String email,
    required String provider,
    String? photoUrl,
  }) async {
    try {
      await _db.ref('users/$uid/profile').update({
        'uid': uid,
        'name': name,
        'email': email,
        'provider': provider,
        'photoUrl': photoUrl ?? '',
        'lastLogin': ServerValue.timestamp,
      });

      final snap = await _db.ref('users/$uid/settings').get();
      if (!snap.exists) {
        await _db.ref('users/$uid/settings').set({
          'maxTemp': 28.0,
          'minTemp': 18.0,
          'maxHumidity': 75.0,
          'minHumidity': 30.0,
          'autoMode': true,
          'createdAt': ServerValue.timestamp,
        });
      }
    } catch (e) {
      debugPrint('[RTDB] saveUserToRTDB error: $e');
    }
  }
}
// ✅ لا يوجد Extension هنا — كان يسبب accessToken يرجع null دائماً