import 'package:flutter/material.dart';
import '../models/dashboard_summary.dart';
import '../services/dashboard_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../widgets/placeholder_notice_banner.dart';
import '../widgets/planned_module_card.dart';
import '../widgets/section_header.dart';
import '../widgets/stock_status_card.dart';
import '../widgets/summary_stat_card.dart';
import '../widgets/thriftivy_logo.dart';

/// Halaman Dashboard awal Thriftivy.
/// Menampilkan identitas usaha, sapaan, ringkasan data contoh, dan rencana modul.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final DashboardService _dashboardService = DashboardService();
  late final DashboardOverview _overview;

  @override
  void initState() {
    super.initState();
    _overview = _dashboardService.getInitialOverview();
  }

  void _showPlannedModuleMessage(PlannedModuleItem module) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '${module.title} masih dalam tahap perencanaan (${module.stageLabel}).',
          ),
          backgroundColor: AppColors.darkBrown,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isTabletOrWide = constraints.maxWidth >= 640;
            final horizontalPadding = isTabletOrWide
                ? AppConstants.pagePaddingTablet
                : AppConstants.pagePaddingMobile;
            final metricColumns = isTabletOrWide ? 4 : 2;
            final moduleColumns = isTabletOrWide ? 2 : 1;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: horizontalPadding,
                    vertical: 16,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildTopBrandHeader(),
                      const SizedBox(height: 16),
                      _buildGreetingCard(),
                      const SizedBox(height: 16),
                      if (_overview.isUsingPlaceholderData) ...[
                        const PlaceholderNoticeBanner(
                          title: 'Data Contoh / Placeholder Lokal',
                          message:
                              'Angka produk, stok, booking, dan penjualan di bawah ini masih berupa data contoh sementara dan belum terhubung ke backend.',
                        ),
                        const SizedBox(height: AppConstants.sectionSpacing),
                      ],
                      const SectionHeader(
                        title: 'Ringkasan Operasional',
                        badgeText: 'Data Contoh',
                        badgeColor: AppColors.coralRedDark,
                        badgeBackgroundColor: AppColors.peachLight,
                      ),
                      const SizedBox(height: 12),
                      _buildResponsiveGrid(
                        columns: metricColumns,
                        spacing: 12,
                        children: _overview.metrics
                            .map((metric) => SummaryStatCard(metric: metric))
                            .toList(),
                      ),
                      const SizedBox(height: AppConstants.sectionSpacing),
                      const SectionHeader(
                        title: 'Status Stok Thrift',
                        badgeText: 'Placeholder',
                      ),
                      const SizedBox(height: 12),
                      StockStatusCard(
                        statuses: _overview.stockStatuses,
                        totalCount: _overview.totalStockCount,
                      ),
                      const SizedBox(height: AppConstants.sectionSpacing),
                      const SectionHeader(
                        title: 'Rencana Modul Aplikasi',
                        badgeText: 'Roadmap',
                      ),
                      const SizedBox(height: 12),
                      _buildResponsiveGrid(
                        columns: moduleColumns,
                        spacing: 12,
                        children: _overview.plannedModules
                            .map(
                              (module) => PlannedModuleCard(
                                module: module,
                                onTap: () => _showPlannedModuleMessage(module),
                              ),
                            )
                            .toList(),
                      ),
                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopBrandHeader() {
    return Row(
      children: [
        const ThriftivyLogo(size: 50),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                AppConstants.appName,
                style: AppStyles.headlineLarge,
              ),
              Text(
                AppConstants.appTagline,
                style: AppStyles.bodySmall,
              ),
            ],
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.peachLight,
            borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
            border: Border.all(color: AppColors.peach),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.verified_user_outlined,
                size: 15,
                color: AppColors.coralRedDark,
              ),
              const SizedBox(width: 6),
              Text(
                AppConstants.defaultRoleLabel,
                style: AppStyles.labelBadge.copyWith(
                  color: AppColors.darkBrown,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGreetingCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.highlightCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.coralRed,
                  borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
                ),
                child: Text(
                  'Dashboard Internal',
                  style: AppStyles.labelBadge.copyWith(
                    color: AppColors.pureWhite,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _overview.greetingTitle,
            style: AppStyles.titleLarge.copyWith(fontSize: 20),
          ),
          const SizedBox(height: 6),
          Text(
            _overview.greetingSubtitle,
            style: AppStyles.bodyMedium.copyWith(
              color: AppColors.brownMuted,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.offWhite.withValues(alpha: 0.85),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.peach),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.handshake_outlined,
                  size: 16,
                  color: AppColors.coralRedDark,
                ),
                SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Mitra Usaha: ${AppConstants.partnerName}',
                    style: AppStyles.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Menyusun daftar widget menjadi baris-baris grid responsif dengan tinggi seragam.
  Widget _buildResponsiveGrid({
    required int columns,
    required double spacing,
    required List<Widget> children,
  }) {
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i += columns) {
      final rowChildren = <Widget>[];
      for (var j = 0; j < columns; j++) {
        final index = i + j;
        if (index < children.length) {
          rowChildren.add(Expanded(child: children[index]));
        } else {
          rowChildren.add(const Expanded(child: SizedBox.shrink()));
        }
        if (j < columns - 1) {
          rowChildren.add(SizedBox(width: spacing));
        }
      }
      rows.add(
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rowChildren,
          ),
        ),
      );
      if (i + columns < children.length) {
        rows.add(SizedBox(height: spacing));
      }
    }
    return Column(children: rows);
  }
}
