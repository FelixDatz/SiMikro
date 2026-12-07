import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Indikator loading standar.
class LoadingView extends StatelessWidget {
  const LoadingView({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AppColors.deepOlive),
            if (message != null) ...[
              const SizedBox(height: AppSpacing.md),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Tampilan data kosong (ikon + pesan + aksi opsional).
class EmptyStateView extends StatelessWidget {
  const EmptyStateView({
    super.key,
    required this.icon,
    required this.message,
    this.action,
  });

  final IconData icon;
  final String message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.warmLinen,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 40, color: AppColors.onSurfaceVariant),
          const SizedBox(height: AppSpacing.sm),
          Text(
            message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: AppSpacing.md),
            action!,
          ],
        ],
      ),
    );
  }
}

/// Tampilan error ramah pengguna dengan tombol Coba Lagi opsional.
class ErrorStateView extends StatelessWidget {
  const ErrorStateView({super.key, required this.error, this.onRetry});

  final Object? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final text = error.toString();
    final friendly = text.contains('permission-denied')
        ? 'Akses ditolak oleh Firestore Security Rules. Pastikan rules sudah '
            'di-deploy dan peran akun Anda sesuai.'
        : text.contains('failed-precondition')
            ? 'Indeks Firestore belum tersedia untuk query ini. '
                'Deploy firestore.indexes.json atau klik tautan indeks di log.'
            : text.contains('unavailable')
                ? 'Tidak dapat terhubung ke server. Periksa koneksi internet.'
                : 'Terjadi kesalahan saat memuat data.\n$text';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: AppColors.warmLinen,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(
              color: AppColors.error.withValues(alpha: 0.40),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 44,
                color: AppColors.error,
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                friendly,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (onRetry != null) ...[
                const SizedBox(height: AppSpacing.md),
                OutlinedButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Coba Lagi'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Helper SnackBar bergaya Olive & Honey.
void showAppSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? AppColors.error : AppColors.charcoalOlive,
        behavior: SnackBarBehavior.floating,
      ),
    );
}

/// Mengubah exception menjadi pesan yang ramah pengguna.
String friendlyError(Object error) {
  final text = error.toString();
  if (text.contains('permission-denied')) {
    return 'Akses ditolak. Akun Anda tidak memiliki izin untuk aksi ini.';
  }
  if (text.contains('failed-precondition')) {
    return 'Indeks Firestore belum siap. Deploy firestore.indexes.json terlebih dahulu.';
  }
  if (text.contains('unavailable') || text.contains('network')) {
    return 'Koneksi bermasalah. Periksa internet lalu coba lagi.';
  }
  return text.replaceFirst('Exception: ', '');
}
