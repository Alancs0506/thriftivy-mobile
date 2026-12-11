import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';

/// Header bagian yang reusable agar judul dan badge keterangan tampil konsisten.
class SectionHeader extends StatelessWidget {
  final String title;
  final String? badgeText;
  final Color badgeColor;
  final Color badgeBackgroundColor;

  const SectionHeader({
    super.key,
    required this.title,
    this.badgeText,
    this.badgeColor = AppColors.brownMuted,
    this.badgeBackgroundColor = AppColors.cream,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            title,
            style: AppStyles.titleLarge,
          ),
        ),
        if (badgeText != null) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: badgeBackgroundColor,
              borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
              border: Border.all(color: AppColors.warmBorder),
            ),
            child: Text(
              badgeText!,
              style: AppStyles.labelBadge.copyWith(color: badgeColor),
            ),
          ),
        ],
      ],
    );
  }
}
