import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Logo geometris resmi SiMikro (Olive & Honey).
class SiMikroLogo extends StatelessWidget {
  const SiMikroLogo({super.key, this.size = 52});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _SiMikroLogoPainter()),
    );
  }
}

class _SiMikroLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 56;
    final cornerPaint = Paint()
      ..color = AppColors.onPrimary
      ..strokeWidth = 1.5 * s
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.square;

    canvas.drawPath(
      Path()
        ..moveTo(10 * s, 16 * s)
        ..lineTo(10 * s, 10 * s)
        ..lineTo(16 * s, 10 * s),
      cornerPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(40 * s, 10 * s)
        ..lineTo(46 * s, 10 * s)
        ..lineTo(46 * s, 16 * s),
      cornerPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(10 * s, 40 * s)
        ..lineTo(10 * s, 46 * s)
        ..lineTo(16 * s, 46 * s),
      cornerPaint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(40 * s, 46 * s)
        ..lineTo(46 * s, 46 * s)
        ..lineTo(46 * s, 40 * s),
      cornerPaint,
    );

    final linePaint = Paint()
      ..color = AppColors.primaryContainer
      ..strokeWidth = 1.25 * s;
    canvas.drawLine(Offset(28 * s, 6 * s), Offset(28 * s, 17 * s), linePaint);
    canvas.drawLine(Offset(28 * s, 39 * s), Offset(28 * s, 50 * s), linePaint);
    canvas.drawLine(Offset(6 * s, 28 * s), Offset(17 * s, 28 * s), linePaint);
    canvas.drawLine(Offset(39 * s, 28 * s), Offset(50 * s, 28 * s), linePaint);

    final frameRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(17 * s, 17 * s, 22 * s, 22 * s),
      Radius.circular(2 * s),
    );
    canvas.drawRRect(frameRect, Paint()..color = AppColors.deepOlive);
    canvas.drawRRect(
      frameRect,
      Paint()
        ..color = AppColors.onPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.75 * s,
    );

    canvas.drawRect(
      Rect.fromLTWH(21 * s, 21 * s, 6 * s, 6 * s),
      Paint()..color = AppColors.onPrimary,
    );
    canvas.drawRect(
      Rect.fromLTWH(29 * s, 21 * s, 6 * s, 6 * s),
      Paint()..color = AppColors.mutedOlive,
    );
    canvas.drawRect(
      Rect.fromLTWH(21 * s, 29 * s, 6 * s, 6 * s),
      Paint()..color = AppColors.mutedOlive,
    );
    canvas.drawRect(
      Rect.fromLTWH(29 * s, 29 * s, 6 * s, 6 * s),
      Paint()..color = AppColors.honeyGold,
    );

    canvas.drawCircle(
      Offset(28 * s, 6 * s),
      2 * s,
      Paint()..color = AppColors.honeyGold,
    );
    canvas.drawCircle(
      Offset(28 * s, 50 * s),
      2 * s,
      Paint()..color = AppColors.onPrimary,
    );
    canvas.drawCircle(
      Offset(6 * s, 28 * s),
      2 * s,
      Paint()..color = AppColors.onPrimary,
    );
    canvas.drawCircle(
      Offset(50 * s, 28 * s),
      2 * s,
      Paint()..color = AppColors.honeyGold,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Header halaman berbingkai Deep Olive + pita Honey Gold opsional.
class EditorialHeaderCard extends StatelessWidget {
  const EditorialHeaderCard({
    super.key,
    required this.title,
    required this.subtitle,
    this.badgeText,
    this.leading,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final String? badgeText;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        badgeText != null ? 0 : AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: AppColors.deepOlive,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: AppColors.charcoalOlive.withValues(alpha: 0.30),
        ),
      ),
      child: Column(
        children: [
          if (badgeText != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.honeyGold,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(AppRadius.lg),
                ),
                border: Border(
                  bottom: BorderSide(
                    color: AppColors.charcoalOlive.withValues(alpha: 0.30),
                    width: 2,
                  ),
                ),
              ),
              child: Text(
                badgeText!,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.onAccent,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
          ],
          if (leading != null) ...[
            leading!,
            const SizedBox(height: AppSpacing.md),
          ],
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: trailing != null
                      ? CrossAxisAlignment.start
                      : CrossAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      textAlign:
                          trailing != null ? TextAlign.start : TextAlign.center,
                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.onPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      subtitle,
                      textAlign:
                          trailing != null ? TextAlign.start : TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: AppColors.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: AppSpacing.md),
                trailing!,
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// Sel metrik angka monospasi bergaya Olive & Honey.
class EditorialMetricCell extends StatelessWidget {
  const EditorialMetricCell({
    super.key,
    required this.value,
    required this.label,
    this.valueColor,
  });

  final String value;
  final String label;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: AppSpacing.md,
        horizontal: AppSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: AppTheme.monoMetric.copyWith(color: valueColor),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            label,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Definisi tab untuk [EditorialBottomNav].
class EditorialNavItem {
  const EditorialNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Bottom navigation bar berbingkai bergaya Olive & Honey.
class EditorialBottomNav extends StatelessWidget {
  const EditorialBottomNav({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<EditorialNavItem> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.md,
        ),
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.warmLinen,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.outlineVariant),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md - 1),
            child: IntrinsicHeight(
              child: Row(
                children: List.generate(items.length, (index) {
                  final item = items[index];
                  final selected = index == currentIndex;
                  return Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        color: selected
                            ? AppColors.sandBeige.withValues(alpha: 0.55)
                            : Colors.transparent,
                        border: index > 0
                            ? Border(
                                left: BorderSide(
                                  color: AppColors.outlineVariant
                                      .withValues(alpha: 0.50),
                                ),
                              )
                            : null,
                      ),
                      child: InkWell(
                        onTap: () => onTap(index),
                        child: Stack(
                          children: [
                            if (selected)
                              Positioned(
                                top: 0,
                                left: 0,
                                right: 0,
                                child: Container(
                                  height: 2,
                                  color: AppColors.deepOlive,
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: AppSpacing.sm,
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      selected ? item.activeIcon : item.icon,
                                      size: 20,
                                      color: selected
                                          ? AppColors.deepOlive
                                          : AppColors.onSurfaceVariant,
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Text(
                                      item.label,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        color: selected
                                            ? AppColors.charcoalOlive
                                            : AppColors.onSurfaceVariant,
                                        fontWeight: selected
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
