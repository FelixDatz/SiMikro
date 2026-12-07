import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/firestore_parsers.dart';

enum UserRole {
  admin,
  student;

  String get label {
    switch (this) {
      case UserRole.admin:
        return 'Admin';
      case UserRole.student:
        return 'Mahasiswa';
    }
  }

  String get firestoreValue => name;

  static UserRole fromValue(dynamic value) {
    return value == 'admin' ? UserRole.admin : UserRole.student;
  }
}

/// Representasi dokumen `users/{uid}`.
class UserModel {
  const UserModel({
    required this.id,
    required this.nama,
    required this.nim,
    required this.email,
    required this.role,
    required this.createdAt,
  });

  final String id;
  final String nama;
  final String nim;
  final String email;
  final UserRole role;
  final DateTime createdAt;

  bool get isAdmin => role == UserRole.admin;

  factory UserModel.fromMap(String id, Map<String, dynamic> data) {
    return UserModel(
      id: id,
      nama: parseString(data['nama'], fallback: 'Pengguna SiMikro'),
      nim: parseString(data['nim'], fallback: '-'),
      email: parseString(data['email']),
      role: UserRole.fromValue(data['role']),
      createdAt:
          parseDate(data['created_at']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
    );
  }

  factory UserModel.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    return UserModel.fromMap(doc.id, doc.data() ?? const {});
  }

  Map<String, dynamic> toMap() {
    return {
      'nama': nama,
      'nim': nim,
      'email': email,
      'role': role.firestoreValue,
      'created_at': Timestamp.fromDate(createdAt),
    };
  }
}
