import 'package:flutter/material.dart';
import '../models/dashboard_summary.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';

/// Kartu modul yang direncanakan untuk tahap pengembangan selanjutnya.
class PlannedModuleCard extends StatelessWidget {
  final PlannedModuleItem module;
  final VoidCallback? onTap;

  const PlannedModuleCard({
    super.key,
    required this.module,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final badgeBgColor = module.isAvailable
        ? AppColors.statusAvailableBg
        : AppColors.cream;
    final badgeTextColor = module.isAvailable
        ? AppColors.statusAvailable
        : AppColors.brownMuted;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('roadmap_card_${module.targetMenuId?.name ?? module.title}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppStyles.cardRadius),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: AppStyles.cardDecoration(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: module.isAvailable
                      ? AppColors.statusAvailableBg
                      : AppColors.peachLight,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  module.icon,
                  color: module.isAvailable
                      ? AppColors.statusAvailable
                      : AppColors.coralRed,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            module.title,
                            style: AppStyles.titleMedium,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBgColor,
                            borderRadius: BorderRadius.circular(
                              AppStyles.badgeRadius,
                            ),
                          ),
                          child: Text(
                            module.stageLabel,
                            style: AppStyles.labelBadge.copyWith(
                              fontSize: 10,
                              color: badgeTextColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      module.description,
                      style: AppStyles.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
