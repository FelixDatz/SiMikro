import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../widgets/simikro_brand.dart';
import 'admin_main_screen.dart';
import 'login_screen.dart';
import 'student_main_screen.dart';

/// Splash + gerbang autentikasi.
/// Mendengarkan `authStateChanges()`, lalu membaca `users/{uid}` untuk
/// mengarahkan pengguna ke [AdminMainScreen] atau [StudentMainScreen].
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  final _authService = AuthService();
  late final Stream<User?> _authStream = _authService.authStateChanges();
  bool _minDelayDone = false;

  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _minDelayDone = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authStream,
      builder: (context, authSnap) {
        if (!_minDelayDone ||
            authSnap.connectionState == ConnectionState.waiting) {
          return const _SplashView();
        }
        final user = authSnap.data;
        if (user == null) return const LoginScreen();
        return _RoleRouter(
          key: ValueKey(user.uid),
          user: user,
          authService: _authService,
        );
      },
    );
  }
}

class _RoleRouter extends StatefulWidget {
  const _RoleRouter({
    super.key,
    required this.user,
    required this.authService,
  });

  final User user;
  final AuthService authService;

  @override
  State<_RoleRouter> createState() => _RoleRouterState();
}

class _RoleRouterState extends State<_RoleRouter> {
  final _notificationService = NotificationService();
  late Stream<UserModel?> _profileStream =
      widget.authService.userProfileStream(widget.user.uid);
  bool _repairing = false;
  bool _notificationScheduled = false;

  @override
  void dispose() {
    _notificationService.dispose();
    super.dispose();
  }

  void _retry() {
    setState(() {
      _profileStream = widget.authService.userProfileStream(widget.user.uid);
    });
  }

  void _ensureNotificationsRegistered(String uid) {
    if (_notificationScheduled) return;
    _notificationScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _notificationService.registerForUser(uid);
    });
  }

  Future<void> _repairProfile() async {
    if (_repairing) return;
    setState(() => _repairing = true);
    try {
      await widget.authService.createMissingProfile(widget.user);
    } catch (_) {
      // Ditampilkan melalui tampilan error di bawah.
    } finally {
      if (mounted) setState(() => _repairing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<UserModel?>(
      stream: _profileStream,
      builder: (context, snap) {
        if (snap.hasError) {
          return _ProfileProblem(
            message:
                'Profil tidak dapat dimuat.\n${snap.error}\n\nPastikan Firestore Security Rules sudah di-deploy.',
            actionLabel: 'Coba Lagi',
            onAction: _retry,
            onLogout: widget.authService.logout,
          );
        }
        if (snap.connectionState == ConnectionState.waiting) {
          return const _SplashView(message: 'Memuat profil...');
        }
        final profile = snap.data;
        if (profile == null) {
          return _ProfileProblem(
            message:
                'Profil pengguna belum ada di Firestore (koleksi users). '
                'Buat profil sebagai Mahasiswa?',
            actionLabel: _repairing ? 'Menyimpan...' : 'Buat Profil',
            onAction: _repairing ? null : _repairProfile,
            onLogout: widget.authService.logout,
          );
        }
        _ensureNotificationsRegistered(profile.id);
        return profile.isAdmin
            ? AdminMainScreen(user: profile)
            : StudentMainScreen(user: profile);
      },
    );
  }
}

class _SplashView extends StatelessWidget {
  const _SplashView({this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      backgroundColor: AppColors.deepOlive,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SiMikroLogo(size: 64),
              const SizedBox(height: AppSpacing.md),
              Text(
                'SiMikro',
                style: theme.textTheme.headlineLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.onPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Sistem Peminjaman Inventaris HMP Mikroptik',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: AppColors.primaryContainer,
                ),
              ),
              const SizedBox(height: AppSpacing.xl),
              const CircularProgressIndicator(color: AppColors.honeyGold),
              if (message != null) ...[
                const SizedBox(height: AppSpacing.md),
                Text(
                  message!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.onPrimary,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfileProblem extends StatelessWidget {
  const _ProfileProblem({
    required this.message,
    required this.onLogout,
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final Future<void> Function() onLogout;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Container(
              padding: const EdgeInsets.all(AppSpacing.lg),
              decoration: BoxDecoration(
                color: AppColors.warmLinen,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.outlineVariant),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.person_off_outlined,
                    size: 52,
                    color: AppColors.error,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(message, textAlign: TextAlign.center),
                  const SizedBox(height: AppSpacing.md),
                  if (actionLabel != null) ...[
                    FilledButton(onPressed: onAction, child: Text(actionLabel!)),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  TextButton.icon(
                    onPressed: onLogout,
                    icon: const Icon(Icons.logout),
                    label: const Text('Keluar'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
