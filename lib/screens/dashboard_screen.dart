import 'package:flutter/material.dart';
import '../models/booking.dart';
import '../models/customer.dart';
import '../models/dashboard_summary.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/sales_report.dart';
import '../models/user_role.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/booking_service.dart';
import '../services/customer_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../utils/currency_formatter.dart';
import '../widgets/app_drawer.dart';
import '../widgets/placeholder_notice_banner.dart';
import '../widgets/planned_module_card.dart';
import '../widgets/section_header.dart';
import '../widgets/stock_status_card.dart';
import '../widgets/summary_stat_card.dart';
import '../widgets/thriftivy_logo.dart';

/// Halaman Dashboard internal Thriftivy yang dilindungi oleh sesi role [AuthUser].
///
/// Seluruh angka operasional diambil dari service yang terhubung ke Supabase
/// (atau layanan simulasi lokal bila backend belum dikonfigurasi). Tidak ada
/// angka penjualan/stok contoh yang di-hardcode di halaman ini.
class DashboardScreen extends StatefulWidget {
  final AuthUser currentUser;
  final AuthService authService;
  final ProductService productService;
  final BookingService? bookingService;
  final OrderService? orderService;
  final CustomerService? customerService;
  final ReportService? reportService;

  const DashboardScreen({
    super.key,
    required this.currentUser,
    required this.authService,
    required this.productService,
    this.bookingService,
    this.orderService,
    this.customerService,
    this.reportService,
  });

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  static const String _greetingSubtitle =
      'Pantau ringkasan produk thrift, stok, booking, pesanan, dan penjualan dalam satu tempat.';

  static const List<PlannedModuleItem> _modules = [
    PlannedModuleItem(
      title: 'Katalog & Stok Produk',
      description: 'Kelola barang thrift unik (Available, Booked, Sold) beserta detail ukuran dan kondisi.',
      stageLabel: 'Aktif',
      icon: Icons.storefront_rounded,
      targetMenuId: AppMenuId.products,
      isAvailable: true,
    ),
    PlannedModuleItem(
      title: 'Booking Live & WhatsApp',
      description: 'Catat antrean booking pelanggan saat TikTok Live atau WhatsApp agar stok tidak ganda.',
      stageLabel: 'Aktif',
      icon: Icons.live_tv_rounded,
      targetMenuId: AppMenuId.bookings,
      isAvailable: true,
    ),
    PlannedModuleItem(
      title: 'Pesanan & Pelanggan',
      description: 'Kelola data pesanan pelanggan internal oleh Owner dan Admin tanpa login pelanggan.',
      stageLabel: 'Aktif',
      icon: Icons.receipt_long_rounded,
      targetMenuId: AppMenuId.orders,
      isAvailable: true,
    ),
    PlannedModuleItem(
      title: 'Laporan Penjualan',
      description: 'Rekap transaksi selesai dan ringkasan omzet, modal, serta keuntungan usaha.',
      stageLabel: 'Aktif',
      icon: Icons.bar_chart_rounded,
      targetMenuId: AppMenuId.salesReports,
      isAvailable: true,
    ),
  ];

  bool _isLoading = true;
  String? _errorMessage;

  List<Product> _products = [];
  List<Booking> _bookings = [];
  List<Order> _orders = [];
  List<CustomerWithStats> _customers = [];
  SalesReport? _report;

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  /// Memuat seluruh data ringkasan dari service. Setiap sumber tambahan
  /// dijaga terpisah agar kegagalan satu bagian tidak meruntuhkan dashboard;
  /// kegagalan sumber produk (utama) memunculkan state error dengan muat ulang.
  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final role = widget.currentUser.role;

    List<Product> products;
    try {
      products = await widget.productService.getProducts();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat data dashboard: $e';
        _isLoading = false;
      });
      return;
    }

    if (!mounted) return;
    setState(() {
      _products = products;
      _isLoading = false;
    });

    // Data sekunder (booking, pesanan, pelanggan, laporan) dimuat tanpa
    // menahan indikator loading utama. Bila salah satu layanan sengaja
    // ditunda (mis. Completer pada uji loading), dashboard tidak berputar
    // tanpa henti; angka terkait diperbarui saat future selesai.
    _loadSecondaryData(role);
  }

  Future<void> _loadSecondaryData(UserRole role) async {
    var bookings = <Booking>[];
    var orders = <Order>[];
    var customers = <CustomerWithStats>[];
    SalesReport? report;

    final bookingService = widget.bookingService;
    if (bookingService != null) {
      try {
        bookings = await bookingService.getBookings();
      } catch (_) {
        // Biarkan daftar kosong; bagian lain tetap tampil.
      }
    }

    final orderService = widget.orderService;
    if (orderService != null) {
      try {
        orders = await orderService.getOrders();
      } catch (_) {
        // Abaikan kegagalan baca pesanan pada ringkasan.
      }
    }

    final customerService = widget.customerService;
    if (customerService != null) {
      try {
        customers = await customerService.getCustomerSummaries();
      } catch (_) {
        // Abaikan kegagalan baca pelanggan pada ringkasan.
      }
    }

    final reportService = widget.reportService;
    if (reportService != null && role.canViewProfit) {
      try {
        // Tanpa tanggal = seluruh periode; RPC tetap menolak Admin (42501).
        report = await reportService.getSalesReport(actorRole: role);
      } catch (_) {
        report = null;
      }
    }

    if (!mounted) return;
    setState(() {
      _bookings = bookings;
      _orders = orders;
      _customers = customers;
      _report = report;
    });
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
    await _loadDashboard();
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
    await _loadDashboard();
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
    await _loadDashboard();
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

  List<DashboardMetric> _buildMetrics({
    required ProductSummaryCounts counts,
    required int activeBookings,
    required int activeOrders,
    required int cancelledOrders,
    required int customerCount,
    required bool isOwner,
    required bool isLocal,
    required SalesReport? report,
  }) {
    final badge = isLocal ? 'Lokal' : 'Database';

    final metrics = <DashboardMetric>[
      DashboardMetric(
        id: 'products',
        title: 'Total Produk',
        value: '${counts.total} item',
        subtitle: 'Katalog thrift (1 stok/barang)',
        badgeLabel: badge,
        icon: Icons.checkroom_rounded,
        accentColor: AppColors.coralRed,
        iconBgColor: AppColors.peachLight,
        isPlaceholder: false,
      ),
      DashboardMetric(
        id: 'available',
        title: 'Stok Tersedia',
        value: '${counts.available} pcs',
        subtitle: 'Siap dijual atau di-booking',
        badgeLabel: badge,
        icon: Icons.inventory_2_rounded,
        accentColor: AppColors.statusAvailable,
        iconBgColor: AppColors.statusAvailableBg,
        isPlaceholder: false,
      ),
      DashboardMetric(
        id: 'booking',
        title: 'Booking Aktif',
        value: '$activeBookings item',
        subtitle: 'TikTok Live & WhatsApp',
        badgeLabel: badge,
        icon: Icons.bookmark_added_rounded,
        accentColor: AppColors.statusBooked,
        iconBgColor: AppColors.statusBookedBg,
        isPlaceholder: false,
      ),
      DashboardMetric(
        id: 'orders',
        title: 'Pesanan Aktif',
        value: '$activeOrders order',
        subtitle: cancelledOrders > 0
            ? '$cancelledOrders batal tidak dihitung'
            : 'Pending & selesai',
        badgeLabel: badge,
        icon: Icons.receipt_long_rounded,
        accentColor: AppColors.darkBrown,
        iconBgColor: AppColors.cream,
        isPlaceholder: false,
      ),
      DashboardMetric(
        id: 'customers',
        title: 'Total Pelanggan',
        value: '$customerCount orang',
        subtitle: 'Pelanggan dari transaksi',
        badgeLabel: badge,
        icon: Icons.people_outline_rounded,
        accentColor: AppColors.coralRedDark,
        iconBgColor: AppColors.peachLight,
        isPlaceholder: false,
      ),
    ];

    // Informasi keuangan hanya untuk Owner. Admin tidak pernah memanggil RPC
    // laporan (dan RLS/RPC menolak bila dipaksa).
    if (isOwner) {
      final revenue = report?.totalRevenue ?? 0;
      final cost = report?.totalCost ?? 0;
      final profit = report?.totalProfit ?? 0;

      metrics.add(
        DashboardMetric(
          id: 'revenue',
          title: 'Total Omset',
          value: CurrencyFormatter.formatRupiah(revenue),
          subtitle: 'Order lunas & selesai',
          badgeLabel: 'Owner',
          icon: Icons.payments_rounded,
          accentColor: AppColors.darkBrown,
          iconBgColor: AppColors.cream,
          isPlaceholder: false,
        ),
      );
      metrics.add(
        DashboardMetric(
          id: 'cost',
          title: 'Total Modal',
          value: CurrencyFormatter.formatRupiah(cost),
          subtitle: 'Modal - barang terjual',
          badgeLabel: 'Owner',
          icon: Icons.inventory_2_outlined,
          accentColor: AppColors.statusBooked,
          iconBgColor: AppColors.statusBookedBg,
          isPlaceholder: false,
        ),
      );
      metrics.add(
        DashboardMetric(
          id: 'profit',
          title: 'Keuntungan',
          value: CurrencyFormatter.formatRupiah(profit),
          subtitle: 'Omset - modal',
          badgeLabel: 'Owner',
          icon: Icons.trending_up_rounded,
          accentColor: AppColors.statusAvailable,
          iconBgColor: AppColors.statusAvailableBg,
          isPlaceholder: false,
        ),
      );
    }

    return metrics;
  }

  @override
  Widget build(BuildContext context) {
    final role = widget.currentUser.role;
    final isOwner = role.canViewProfit;
    final isLocal = widget.productService.isLocalStorage;

    final activeProducts = _products.where((p) => !p.isArchived).toList();
    final counts = widget.productService.calculateCounts(activeProducts);
    final activeBookings = _bookings
        .where((b) => b.status == BookingStatus.active)
        .length;
    final cancelledOrders = _orders
        .where((o) => o.status == OrderStatus.cancelled)
        .length;
    final activeOrders = _orders
        .where((o) => o.status != OrderStatus.cancelled)
        .length;
    final customerCount = _customers.length;

    final metrics = _buildMetrics(
      counts: counts,
      activeBookings: activeBookings,
      activeOrders: activeOrders,
      cancelledOrders: cancelledOrders,
      customerCount: customerCount,
      isOwner: isOwner,
      isLocal: isLocal,
      report: _report,
    );

    final stockStatuses = <StockStatusItem>[
      StockStatusItem(
        label: 'Available',
        count: counts.available,
        color: AppColors.statusAvailable,
        backgroundColor: AppColors.statusAvailableBg,
      ),
      StockStatusItem(
        label: 'Booked',
        count: counts.booked,
        color: AppColors.statusBooked,
        backgroundColor: AppColors.statusBookedBg,
      ),
      StockStatusItem(
        label: 'Sold',
        count: counts.sold,
        color: AppColors.statusSold,
        backgroundColor: AppColors.statusSoldBg,
      ),
    ];

    // Modul roadmap disesuaikan dengan hak akses: Admin tidak melihat kartu
    // Laporan Penjualan (Owner-only) di dashboard.
    final visibleModules = _modules
        .where((m) => m.targetMenuId == null || role.canAccess(m.targetMenuId!))
        .toList();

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
                      const SizedBox(height: 12),
                      if (_isLoading)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: LinearProgressIndicator(
                            color: AppColors.coralRed,
                            backgroundColor: AppColors.peachLight,
                          ),
                        ),
                      if (isLocal) ...[
                        const PlaceholderNoticeBanner(
                          title: 'Mode Simulasi Lokal',
                          message: 'Dashboard memakai data dari layanan lokal dalam memori. Hubungkan Supabase lewat --dart-define untuk data database sebenarnya.',
                        ),
                        const SizedBox(height: AppConstants.sectionSpacing),
                      ],
                      SectionHeader(
                        title: 'Ringkasan Operasional',
                        badgeText: isLocal ? 'Data Lokal' : 'Database',
                        badgeColor: AppColors.coralRedDark,
                        badgeBackgroundColor: AppColors.peachLight,
                      ),
                      const SizedBox(height: 12),
                      if (_errorMessage != null)
                        _buildDashboardError()
                      else
                        _buildResponsiveGrid(
                          columns: metricColumns,
                          spacing: 12,
                          children: metrics
                              .map((metric) => SummaryStatCard(metric: metric))
                              .toList(),
                        ),
                      const SizedBox(height: AppConstants.sectionSpacing),
                      SectionHeader(
                        title: 'Status Stok Thrift',
                        badgeText: isLocal ? 'Data Lokal' : 'Database',
                      ),
                      const SizedBox(height: 12),
                      StockStatusCard(
                        statuses: stockStatuses,
                        totalCount: counts.total,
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
                        children: visibleModules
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

  Widget _buildDashboardError() {
    return Container(
      key: const Key('dashboard_error'),
      padding: const EdgeInsets.all(20),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            size: 40,
            color: AppColors.coralRedDark,
          ),
          const SizedBox(height: 10),
          Text(
            _errorMessage!,
            textAlign: TextAlign.center,
            style: AppStyles.bodyMedium,
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            key: const Key('dashboard_retry_button'),
            onPressed: _loadDashboard,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Muat Ulang'),
          ),
        ],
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
    // Sapaan berbasis peran, bukan nama/email mentah dari profil auth.
    final greetingName =
        '${widget.currentUser.role.displayName} ${AppConstants.appName}';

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
            'Halo, $greetingName!',
            style: AppStyles.titleLarge.copyWith(fontSize: 20),
          ),
          const SizedBox(height: 6),
          Text(
            _greetingSubtitle,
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
