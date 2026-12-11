import 'package:flutter/material.dart';
import '../models/dashboard_summary.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';

/// Kartu ringkasan metrik Dashboard (Produk, Stok, Booking, Penjualan).
class SummaryStatCard extends StatelessWidget {
  final DashboardMetric metric;

  const SummaryStatCard({
    super.key,
    required this.metric,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: metric.iconBgColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  metric.icon,
                  color: metric.accentColor,
                  size: 22,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cream,
                      borderRadius: BorderRadius.circular(
                        AppStyles.badgeRadius,
                      ),
                      border: Border.all(color: AppColors.peach),
                    ),
                    child: Text(
                      metric.badgeLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppStyles.labelBadge.copyWith(
                        fontSize: 10,
                        color: AppColors.coralRedDark,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  metric.value,
                  style: AppStyles.metricValue,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                metric.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppStyles.titleMedium,
              ),
              const SizedBox(height: 2),
              Text(
                metric.subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppStyles.bodySmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
