import 'package:flutter/material.dart';

import '../models/dashboard_summary.dart';
import '../models/user_role.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/dashboard_service.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../widgets/app_drawer.dart';
import '../widgets/placeholder_notice_banner.dart';
import '../widgets/planned_module_card.dart';
import '../widgets/section_header.dart';
import '../widgets/stock_status_card.dart';
import '../widgets/summary_stat_card.dart';
import '../widgets/thriftivy_logo.dart';

/// Halaman Dashboard internal Thriftivy yang dilindungi oleh sesi role [AuthUser].
class DashboardScreen extends StatefulWidget {
  final AuthUser currentUser;
  final AuthService authService;
  final ProductService productService;

  const DashboardScreen({
    super.key,
    required this.currentUser,
    required this.authService,
    required this.productService,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final DashboardService _dashboardService = DashboardService();
  late DashboardOverview _overview;

  @override
  void initState() {
    super.initState();
    _overview = _dashboardService.getInitialOverview();
    _syncProductSummary();
  }

  Future<void> _syncProductSummary() async {
    try {
      final products = await widget.productService.getProducts();
      if (!mounted) return;
      final counts = widget.productService.calculateCounts(products);
      setState(() {
        _overview = _dashboardService.getInitialOverview(productCounts: counts);
      });
    } catch (_) {
      // Pertahankan ringkasan awal jika sinkronisasi lokal gagal.
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.darkBrown,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  Future<void> _openProductsPage({bool replaceRoute = true}) async {
    if (!widget.currentUser.role.canAccess(AppMenuId.products)) {
      _showSnackBar('Akses ditolak untuk menu Produk & Stok.');
      return;
    }
    if (replaceRoute) {
      await Navigator.of(
        context,
      ).pushReplacementNamed(AppRoutes.products, arguments: widget.currentUser);
      return;
    }

    await Navigator.of(context)
        .pushNamed(AppRoutes.products, arguments: widget.currentUser);
    await _syncProductSummary();
  }

  Future<void> _openBookingsPage({bool replaceRoute = true}) async {
    if (!widget.currentUser.role.canAccess(AppMenuId.bookings)) {
      _showSnackBar('Akses ditolak untuk menu Booking.');
      return;
    }
    if (replaceRoute) {
      await Navigator.of(
        context,
      ).pushReplacementNamed(AppRoutes.bookings, arguments: widget.currentUser);
      return;
    }

    await Navigator.of(context)
        .pushNamed(AppRoutes.bookings, arguments: widget.currentUser);
    await _syncProductSummary();
  }

  Future<void> _openOrdersPage({bool replaceRoute = true}) async {
    if (!widget.currentUser.role.canAccess(AppMenuId.orders)) {
      _showSnackBar('Akses ditolak untuk menu Pesanan.');
      return;
    }
    if (replaceRoute) {
      await Navigator.of(
        context,
      ).pushReplacementNamed(AppRoutes.orders, arguments: widget.currentUser);
      return;
    }

    await Navigator.of(context)
        .pushNamed(AppRoutes.orders, arguments: widget.currentUser);
    await _syncProductSummary();
  }

  void _handlePlannedModuleTap(PlannedModuleItem module) {
    if (module.isAvailable && module.targetMenuId == AppMenuId.products) {
      _openProductsPage(replaceRoute: false);
      return;
    }
    if (module.isAvailable && module.targetMenuId == AppMenuId.bookings) {
      _openBookingsPage(replaceRoute: false);
      return;
    }
    if (module.isAvailable && module.targetMenuId == AppMenuId.orders) {
      _openOrdersPage(replaceRoute: false);
      return;
    }
    if (module.targetMenuId != null &&
        !widget.currentUser.role.canAccess(module.targetMenuId!)) {
      _showSnackBar(
        'Akses ditolak: modul ${module.title} hanya tersedia untuk Owner.',
      );
      return;
    }

    if (module.targetMenuId == AppMenuId.salesReports) {
      Navigator.of(context)
          .pushNamed(AppRoutes.salesReports, arguments: widget.currentUser);
      return;
    }

    _showSnackBar(
      'Modul ${module.title} belum tersedia (${module.stageLabel}) dan akan dikembangkan pada tahap berikutnya.',
    );
  }

  void _handleMenuSelection(AppMenuItem menu) {
    Navigator.of(context).pop();

    // Penegakan hak akses berdasarkan role (bukan sekadar menyembunyikan UI).
    if (!widget.currentUser.role.canAccess(menu.id)) {
      _showSnackBar(
        'Akses ditolak: menu ${menu.title} hanya tersedia untuk Owner.',
      );
      return;
    }

    if (menu.id == AppMenuId.dashboard) {
      return;
    }

    if (menu.id == AppMenuId.products) {
      _openProductsPage(replaceRoute: true);
      return;
    }

    if (menu.id == AppMenuId.bookings) {
      _openBookingsPage(replaceRoute: true);
      return;
    }

    if (menu.id == AppMenuId.orders) {
      _openOrdersPage(replaceRoute: true);
      return;
    }

    final fallbackRoute = AppRoutes.routeForMenu(menu.id);
    if (fallbackRoute != null) {
      Navigator.of(context)
          .pushReplacementNamed(fallbackRoute, arguments: widget.currentUser);
      return;
    }

    _showSnackBar(
      'Menu ${menu.title} belum tersedia untuk akses ${widget.currentUser.role.displayName}.',
    );
  }

  Future<void> _handleLogout() async {
    Navigator.of(context).pop();
    await widget.authService.logout();
    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: AppDrawer(
        currentUser: widget.currentUser,
        selectedMenu: AppMenuId.dashboard,
        onSelectMenu: _handleMenuSelection,
        onLogout: _handleLogout,
        isSimulationMode: widget.authService.isSimulationMode,
      ),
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
                          title: 'Penyimpanan Lokal & Data Contoh',
                          message: 'Data produk menggunakan penyimpanan lokal sementara, sedangkan angka penjualan masih data contoh dan belum terhubung ke REST API atau PostgreSQL.',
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
                        badgeText: 'Data Lokal',
                      ),
                      const SizedBox(height: 12),
                      StockStatusCard(
                        statuses: _overview.stockStatuses,
                        totalCount: _overview.totalStockCount,
                      ),
                      const SizedBox(height: AppConstants.sectionSpacing),
                      const SectionHeader(
                        title: 'Modul & Roadmap Aplikasi',
                        badgeText: 'Status Fitur',
                      ),
                      const SizedBox(height: 12),
                      _buildResponsiveGrid(
                        columns: moduleColumns,
                        spacing: 12,
                        children: _overview.plannedModules
                            .map(
                              (module) => PlannedModuleCard(
                                module: module,
                                onTap: () => _handlePlannedModuleTap(module),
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
        Container(
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.warmBorder),
          ),
          child: IconButton(
            key: const Key('dashboard_menu_button'),
            tooltip: 'Buka menu navigasi',
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            icon: const Icon(Icons.menu_rounded, color: AppColors.darkBrown),
          ),
        ),
        const SizedBox(width: 12),
        const ThriftivyLogo(size: 48),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppConstants.appName, style: AppStyles.headlineLarge),
              Text(AppConstants.appTagline, style: AppStyles.bodySmall),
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
                  'Dashboard ${widget.currentUser.role.displayName}',
                  style: AppStyles.labelBadge.copyWith(
                    color: AppColors.pureWhite,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Halo, ${widget.currentUser.name}!',
            style: AppStyles.titleLarge.copyWith(fontSize: 20),
          ),
          const SizedBox(height: 6),
          Text(
            _overview.greetingSubtitle,
            style: AppStyles.bodyMedium.copyWith(color: AppColors.brownMuted),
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
                    AppConstants.partnerName,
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
