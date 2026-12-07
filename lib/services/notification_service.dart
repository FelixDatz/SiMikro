import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'auth_service.dart';

/// Mengelola izin dan registrasi Firebase Cloud Messaging (FCM) untuk
/// pengingat keterlambatan pengembalian.
class NotificationService {
  NotificationService({
    FirebaseMessaging? messaging,
    AuthService? authService,
  }) : _injectedMessaging = messaging,
       _injectedAuth = authService;

  final FirebaseMessaging? _injectedMessaging;
  final AuthService? _injectedAuth;

  StreamSubscription<String>? _registeredSub;
  String? _registeredUid;
  String? _currentToken;

  AuthService get _auth => _injectedAuth ?? AuthService();

  bool get _isSupportedPlatform {
    if (_injectedMessaging != null) return true;
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<void> registerForUser(String uid) async {
    if (_registeredUid == uid) return;
    if (!_isSupportedPlatform) return;

    try {
      final messaging = _injectedMessaging ?? FirebaseMessaging.instance;
      await _registeredSub?.cancel();
      _registeredSub = messaging.onRegistered.listen((token) {
        if (token.trim().isEmpty) return;
        _currentToken = token;
        _auth.saveFcmToken(uid, token).catchError((Object _) {});
      });

      await messaging.requestPermission();
      await messaging.register();
      _registeredUid = uid;
    } catch (e) {
      debugPrint('Registrasi FCM dilewati: $e');
    }
  }

  Future<void> unregisterForUser(String uid) async {
    await _registeredSub?.cancel();
    _registeredSub = null;
    _registeredUid = null;
    if (!_isSupportedPlatform) return;

    try {
      final token = _currentToken;
      _currentToken = null;
      if (token != null && token.trim().isNotEmpty) {
        await _auth.removeFcmToken(uid, token);
      }
      final messaging = _injectedMessaging ?? FirebaseMessaging.instance;
      await messaging.unregister();
    } catch (e) {
      debugPrint('Hapus token FCM dilewati: $e');
    }
  }

  Future<void> dispose() async {
    await _registeredSub?.cancel();
    _registeredSub = null;
    _registeredUid = null;
    _currentToken = null;
  }
}
