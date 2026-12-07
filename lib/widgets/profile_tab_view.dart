import 'package:flutter/material.dart';

import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'simikro_brand.dart';
import 'state_views.dart';

/// Tab Profil seragam bergaya Olive & Honey untuk Mahasiswa dan Admin,
/// lengkap dengan fitur Edit Profil (Nama & NIM).
class ProfileTabView extends StatefulWidget {
  const ProfileTabView({
    super.key,
    required this.user,
    required this.authService,
    required this.roleSubtitle,
    required this.onLogout,
    this.badges = const [],
    this.extraSections = const [],
  });

  final UserModel user;
  final AuthService authService;
  final String roleSubtitle;
  final List<({IconData icon, String label})> badges;
  final List<Widget> extraSections;
  final VoidCallback onLogout;

  @override
  State<ProfileTabView> createState() => _ProfileTabViewState();
}

class _ProfileTabViewState extends State<ProfileTabView> {
  Future<void> _showEditProfileDialog() async {
    final result = await showDialog<({String nama, String nim})>(
      context: context,
      builder: (_) => _EditProfileDialog(
        initialName: widget.user.nama,
        initialNim: widget.user.nim,
      ),
    );

    if (!mounted || result == null) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const PopScope(
        canPop: false,
        child: Center(child: CircularProgressIndicator()),
      ),
    );

    try {
      await widget.authService.updateProfile(
        uid: widget.user.id,
        nama: result.nama,
        nim: result.nim,
      );
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      showAppSnack(context, 'Profil berhasil diperbarui.');
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context, rootNavigator: true).pop();
      showAppSnack(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final user = widget.user;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      children: [
        EditorialHeaderCard(
          badgeText: user.role.label.toUpperCase(),
          title: user.nama,
          subtitle: widget.roleSubtitle,
          leading: CircleAvatar(
            radius: 30,
            backgroundColor: AppColors.sandBeige,
            foregroundColor: AppColors.charcoalOlive,
            child: Icon(
              user.isAdmin ? Icons.admin_panel_settings : Icons.person,
              size: 30,
            ),
          ),
        ),
        if (widget.badges.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.md),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            alignment: WrapAlignment.center,
            children: widget.badges
                .map(
                  (b) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.sandBeige.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      border: Border.all(color: AppColors.outlineVariant),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(b.icon, size: 15, color: AppColors.deepOlive),
                        const SizedBox(width: 6),
                        Text(
                          b.label,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.charcoalOlive,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'INFORMASI AKUN',
              style: theme.textTheme.labelSmall?.copyWith(
                color: AppColors.onSurfaceVariant,
              ),
            ),
            TextButton.icon(
              onPressed: _showEditProfileDialog,
              icon: const Icon(Icons.edit_outlined, size: 16),
              label: const Text('Edit Profil'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs),
        Material(
          color: AppColors.warmLinen,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
            side: const BorderSide(color: AppColors.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              _ProfileInfoTile(
                icon: Icons.person_outline,
                label: 'Nama Lengkap',
                value: user.nama,
              ),
              const Divider(height: 1),
              _ProfileInfoTile(
                icon: Icons.badge_outlined,
                label: 'NIM',
                value: user.nim,
              ),
              const Divider(height: 1),
              _ProfileInfoTile(
                icon: Icons.email_outlined,
                label: 'Email',
                value: user.email,
              ),
              const Divider(height: 1),
              _ProfileInfoTile(
                icon: Icons.verified_user_outlined,
                label: 'Peran',
                value: '${user.role.label} (${user.role.firestoreValue})',
              ),
            ],
          ),
        ),
        for (final section in widget.extraSections) ...[
          const SizedBox(height: AppSpacing.md),
          section,
        ],
        const SizedBox(height: AppSpacing.lg),
        OutlinedButton.icon(
          onPressed: widget.onLogout,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.error,
            side: BorderSide(color: AppColors.error.withValues(alpha: 0.45)),
            padding: const EdgeInsets.symmetric(vertical: 14),
          ),
          icon: const Icon(Icons.logout),
          label: const Text('Logout'),
        ),
      ],
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({
    required this.initialName,
    required this.initialNim,
  });

  final String initialName;
  final String initialNim;

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController = TextEditingController(
    text: widget.initialName,
  );
  late final TextEditingController _nimController = TextEditingController(
    text: widget.initialNim,
  );

  @override
  void dispose() {
    _nameController.dispose();
    _nimController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: AppColors.warmLinen,
      title: const Text('Edit Profil'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Lengkap',
                  prefixIcon: Icon(Icons.person_outline),
                ),
                validator: (v) => (v?.trim().length ?? 0) < 3
                    ? 'Nama minimal 3 karakter.'
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              TextFormField(
                controller: _nimController,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'NIM',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                validator: (v) => (v?.trim().length ?? 0) < 3
                    ? 'NIM minimal 3 karakter.'
                    : null,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            if (_formKey.currentState?.validate() ?? false) {
              Navigator.of(context).pop((
                nama: _nameController.text.trim(),
                nim: _nimController.text.trim(),
              ));
            }
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}

class _ProfileInfoTile extends StatelessWidget {
  const _ProfileInfoTile({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(icon, color: AppColors.deepOlive),
      title: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(
          color: AppColors.onSurfaceVariant,
        ),
      ),
      subtitle: Text(
        value,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: AppColors.charcoalOlive,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
