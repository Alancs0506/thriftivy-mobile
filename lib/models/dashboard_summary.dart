import 'package:flutter/material.dart';

import 'user_role.dart';

/// Model data untuk satu kartu ringkasan pada Dashboard.
class DashboardMetric {
  final String id;
  final String title;
  final String value;
  final String subtitle;
  final String badgeLabel;
  final IconData icon;
  final Color accentColor;
  final Color iconBgColor;
  final bool isPlaceholder;

  const DashboardMetric({
    required this.id,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.badgeLabel,
    required this.icon,
    required this.accentColor,
    required this.iconBgColor,
    this.isPlaceholder = true,
  });
}

/// Model ringkasan status barang thrift (Available, Booked, Sold).
class StockStatusItem {
  final String label;
  final int count;
  final Color color;
  final Color backgroundColor;

  const StockStatusItem({
    required this.label,
    required this.count,
    required this.color,
    required this.backgroundColor,
  });
}

/// Model preview modul yang tersedia maupun yang direncanakan.
class PlannedModuleItem {
  final String title;
  final String description;
  final String stageLabel;
  final IconData icon;
  final AppMenuId? targetMenuId;
  final bool isAvailable;

  const PlannedModuleItem({
    required this.title,
    required this.description,
    required this.stageLabel,
    required this.icon,
    this.targetMenuId,
    this.isAvailable = false,
  });
}

/// Model agregat data Dashboard awal Thriftivy.
class DashboardOverview {
  final String greetingTitle;
  final String greetingSubtitle;
  final List<DashboardMetric> metrics;
  final List<StockStatusItem> stockStatuses;
  final List<PlannedModuleItem> plannedModules;
  final bool isUsingPlaceholderData;

  const DashboardOverview({
    required this.greetingTitle,
    required this.greetingSubtitle,
    required this.metrics,
    required this.stockStatuses,
    required this.plannedModules,
    this.isUsingPlaceholderData = true,
  });

  int get totalStockCount =>
      stockStatuses.fold<int>(0, (sum, item) => sum + item.count);
}
