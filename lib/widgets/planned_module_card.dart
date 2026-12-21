import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';

/// Kartu modul aplikasi pada bagian Roadmap Dashboard.
class PlannedModuleCard extends StatelessWidget {
  final PlannedModuleItem module;
  final VoidCallback? onTap;

  const PlannedModuleCard({super.key, required this.module, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('roadmap_card_${module.targetMenuId?.name ?? module.title}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppStyles.cardRadius),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: AppStyles.cardDecoration(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  module.icon,
                  color: AppColors.coralRedDark,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      module.title,
                      style: AppStyles.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      module.description,
                      style: AppStyles.bodySmall,
                    ),
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: AppColors.brownMuted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
