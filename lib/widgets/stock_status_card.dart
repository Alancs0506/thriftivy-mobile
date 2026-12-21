import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';

/// Kartu visualisasi distribusi status produk thrift (Available, Booked, Sold).
class StockStatusCard extends StatelessWidget {
  final List<StockStatusItem> statuses;
  final int totalCount;

  /// Label opsional. Jika null, tidak ada badge yang dirender.
  final String? badgeLabel;

  const StockStatusCard({
    super.key,
    required this.statuses,
    required this.totalCount,
    this.badgeLabel,
  });

  @override
  Widget build(BuildContext context) {
    final activeSegments = totalCount > 0
        ? statuses.where((item) => item.count > 0).toList()
        : <StockStatusItem>[];

    return Container(
      padding: const EdgeInsets.all(18),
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
              Text(
                '$totalCount item',
                style: AppStyles.bodySmall.copyWith(
                  color: AppColors.darkBrown,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Setiap item thrift memiliki 1 stok dengan status Available, Booked, atau Sold.',
            style: AppStyles.bodySmall,
          ),
          const SizedBox(height: 16),
          _buildDistributionBar(activeSegments),
          const SizedBox(height: 16),
          const Divider(height: 1, thickness: 1, color: AppColors.warmBorder),
          const SizedBox(height: 14),
          _buildStatusBreakdown(),
        ],
      ),
    );
  }

  /// Bar horizontal minimalis tanpa segmen palsu untuk kategori bernilai nol.
  Widget _buildDistributionBar(List<StockStatusItem> activeSegments) {
    return Container(
      height: 12,
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
      ),
      clipBehavior: Clip.antiAlias,
      child: activeSegments.isEmpty
          ? const SizedBox.expand()
          : Row(
              children: [
                for (var i = 0; i < activeSegments.length; i++) ...[
                  if (i > 0) const SizedBox(width: 2),
                  Expanded(
                    flex: activeSegments[i].count,
                    child: Container(
                      color: activeSegments[i].color,
                    ),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _buildStatusBreakdown() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 300;
        if (isCompact) {
          return Column(
            children: [
              for (var i = 0; i < statuses.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _buildLegendRow(statuses[i]),
              ],
            ],
          );
        }
        return Row(
          children: [
            for (var i = 0; i < statuses.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(child: _buildLegendItem(statuses[i])),
            ],
          ],
        );
      },
    );
  }

  Widget _buildLegendItem(StockStatusItem item) {
    final pct = totalCount > 0
        ? ((item.count / totalCount) * 100).round()
        : 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: item.count > 0 ? item.color : AppColors.peach,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppStyles.bodySmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text(
              '${item.count}',
              style: AppStyles.titleMedium.copyWith(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(width: 5),
            Text(
              '$pct%',
              style: AppStyles.bodySmall.copyWith(fontSize: 11),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLegendRow(StockStatusItem item) {
    final pct = totalCount > 0
        ? ((item.count / totalCount) * 100).round()
        : 0;

    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: item.count > 0 ? item.color : AppColors.peach,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            item.label,
            style: AppStyles.bodySmall.copyWith(color: AppColors.darkBrown),
          ),
        ),
        Text(
          '${item.count}',
          style: AppStyles.titleMedium.copyWith(
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(
          width: 34,
          child: Text(
            '$pct%',
            textAlign: TextAlign.right,
            style: AppStyles.bodySmall.copyWith(fontSize: 11),
          ),
        ),
      ],
    );
  }
}
