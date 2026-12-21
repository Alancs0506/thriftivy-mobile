import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';

/// Kartu visualisasi distribusi status produk thrift (Available, Booked, Sold).
class StockStatusCard extends StatelessWidget {
  final List<StockStatusItem> statuses;
  final int totalCount;

  /// Label opsional sumber data (mis. 'Data Lokal'/'Database'). Jika null,
  /// tidak ada badge yang dirender — tidak ada label contoh hardcoded.
  final String? badgeLabel;

  const StockStatusCard({
    super.key,
    required this.statuses,
    required this.totalCount,
    this.badgeLabel,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Distribusi Status Barang Unik',
                  style: AppStyles.titleMedium,
                ),
              ),
              if (badgeLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
                  ),
                  child: Text(
                    badgeLabel!,
                    style: AppStyles.labelBadge.copyWith(
                      color: AppColors.coralRedDark,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Setiap item thrift memiliki 1 stok dengan status Available, Booked, atau Sold.',
            style: AppStyles.bodySmall,
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
            child: SizedBox(
              height: 10,
              child: Row(
                children: statuses.map((item) {
                  final flexValue = totalCount > 0 && item.count > 0
                      ? item.count
                      : 1;
                  return Expanded(
                    flex: flexValue,
                    child: Container(color: item.color),
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: statuses.map((item) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: item.backgroundColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: item.color,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '${item.label}: ${item.count}',
                      style: AppStyles.bodySmall.copyWith(
                        color: AppColors.darkBrown,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}
