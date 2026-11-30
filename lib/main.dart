import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';
import 'screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  Object? initError;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (e) {
    initError = e;
    debugPrint('Gagal inisialisasi Firebase: $e');
  }

  runApp(SiMikroApp(initError: initError));
}

class SiMikroApp extends StatelessWidget {
  const SiMikroApp({super.key, this.initError});

  /// Diisi bila Firebase gagal diinisialisasi (mis. platform belum dikonfigurasi).
  final Object? initError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SiMikro',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF1565C0),
        ),
        useMaterial3: true,
      ),
      home: initError == null
          ? const SplashScreen()
          : _FirebaseErrorScreen(error: initError!),
    );
  }
}

class _FirebaseErrorScreen extends StatelessWidget {
  const _FirebaseErrorScreen({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.cloud_off, size: 56, color: Colors.red.shade700),
                const SizedBox(height: 12),
                Text(
                  'Firebase belum terkonfigurasi untuk platform ini.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Jalankan "flutterfire configure" lalu jalankan ulang aplikasi.\n\n$error',
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
