import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../theme/app_styles.dart';

/// Kartu ringkasan metrik Dashboard (Produk, Stok, Booking, Penjualan).
class SummaryStatCard extends StatelessWidget {
  final DashboardMetric metric;

  const SummaryStatCard({super.key, required this.metric});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: metric.iconBgColor,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(metric.icon, color: metric.accentColor, size: 20),
          ),
          const SizedBox(height: 14),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(metric.value, style: AppStyles.metricValue),
              ),
              const SizedBox(height: 4),
              Text(
                metric.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppStyles.titleMedium.copyWith(fontSize: 14),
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
