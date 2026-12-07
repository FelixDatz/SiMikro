import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/user_model.dart';

/// Layanan autentikasi Firebase Auth + profil `users/{uid}`.
class AuthService {
  AuthService({FirebaseAuth? auth, FirebaseFirestore? firestore})
      : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');

  Stream<User?> authStateChanges() => _auth.authStateChanges();

  User? get currentUser => _auth.currentUser;

  /// Stream profil pengguna dari Firestore (real-time).
  Stream<UserModel?> userProfileStream(String uid) {
    return _users.doc(uid).snapshots().map(
          (doc) => doc.exists ? UserModel.fromDoc(doc) : null,
        );
  }

  Future<UserModel?> getUserProfile(String uid) async {
    final doc = await _users.doc(uid).get();
    if (!doc.exists) return null;
    return UserModel.fromDoc(doc);
  }

  /// Registrasi mahasiswa: buat akun Auth lalu simpan profil `role: student`.
  /// Jika penyimpanan Firestore gagal, akun Auth baru dicoba dihapus agar
  /// pengguna tidak terjebak pada status `email-already-in-use`.
  Future<UserModel> register({
    required String nama,
    required String nim,
    required String email,
    required String password,
  }) async {
    User? createdUser;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user!;
      createdUser = user;
      await user.updateDisplayName(nama.trim());

      final resolvedEmail = (user.email ?? email).trim();
      final profile = UserModel(
        id: user.uid,
        nama: nama.trim(),
        nim: nim.trim(),
        email: resolvedEmail,
        role: UserRole.student,
        createdAt: DateTime.now(),
      );
      await _users.doc(user.uid).set({
        ...profile.toMap(),
        'created_at': FieldValue.serverTimestamp(),
      });
      return profile;
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapAuthError(e));
    } on FirebaseException catch (e) {
      if (createdUser != null) {
        try {
          await createdUser.delete();
        } catch (_) {
          // Jika gagal rollback, SplashScreen tetap menyediakan fallback profil.
        }
      }
      throw AuthFailure('Gagal menyimpan profil: ${e.message ?? e.code}');
    }
  }

  Future<void> login({required String email, required String password}) async {
    try {
      await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapAuthError(e));
    }
  }

  /// Membuat ulang dokumen profil jika akun Auth ada tetapi dokumen
  /// `users/{uid}` belum ada (mis. akun dibuat manual di Console).
  Future<void> createMissingProfile(User user) async {
    final display = user.displayName?.trim() ?? '';
    final fallbackName = user.email?.split('@').first ?? 'Pengguna';
    await _users.doc(user.uid).set({
      'nama': display.isNotEmpty ? display : fallbackName,
      'nim': '-',
      'email': user.email ?? '',
      'role': UserRole.student.firestoreValue,
      'created_at': FieldValue.serverTimestamp(),
    });
  }

  Future<void> logout() => _auth.signOut();

  /// Memperbarui nama & NIM pemilik akun di Firestore dan Auth displayName.
  Future<void> updateProfile({
    required String uid,
    required String nama,
    required String nim,
  }) async {
    final cleanName = nama.trim();
    final cleanNim = nim.trim();
    if (cleanName.length < 3) {
      throw const AuthFailure('Nama minimal 3 karakter.');
    }
    if (cleanNim.length < 3) {
      throw const AuthFailure('NIM minimal 3 karakter.');
    }

    try {
      await _users.doc(uid).update({
        'nama': cleanName,
        'nim': cleanNim,
      });
      if (_auth.currentUser?.uid == uid) {
        try {
          await _auth.currentUser?.updateDisplayName(cleanName);
        } catch (_) {
          // DisplayName Auth bersifat opsional jika update Firestore sudah sukses.
        }
      }
    } on FirebaseException catch (e) {
      throw AuthFailure('Gagal memperbarui profil: ${e.message ?? e.code}');
    }
  }

  /// Menyimpan token FCM perangkat untuk notifikasi pengingat keterlambatan.
  Future<void> saveFcmToken(String uid, String token) async {
    final clean = token.trim();
    if (clean.isEmpty) return;
    await _users.doc(uid).update({
      'fcm_tokens': FieldValue.arrayUnion([clean]),
    });
  }

  /// Menghapus token FCM saat logout atau token tidak lagi dipakai.
  Future<void> removeFcmToken(String uid, String token) async {
    final clean = token.trim();
    if (clean.isEmpty) return;
    await _users.doc(uid).update({
      'fcm_tokens': FieldValue.arrayRemove([clean]),
    });
  }

  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(_mapAuthError(e));
    }
  }

  String _mapAuthError(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-disabled':
        return 'Akun ini telah dinonaktifkan.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau password salah.';
      case 'email-already-in-use':
        return 'Email sudah terdaftar. Silakan login.';
      case 'weak-password':
        return 'Password terlalu lemah (minimal 6 karakter).';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi beberapa saat.';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet.';
      default:
        return e.message ?? 'Terjadi kesalahan autentikasi (${e.code}).';
    }
  }
}

class AuthFailure implements Exception {
  const AuthFailure(this.message);
  final String message;

  @override
  String toString() => message;
}
