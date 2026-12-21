import 'package:flutter/material.dart';

import '../models/order.dart';
import '../models/product.dart';
import '../models/sales_report.dart';
import '../models/user_role.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../services/report_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../utils/currency_formatter.dart';
import '../widgets/app_drawer.dart';
import '../widgets/placeholder_notice_banner.dart';

enum _ReportPeriod { today, week, month, year, all, custom }

/// Halaman Laporan Penjualan & Keuntungan, khusus Owner.
/// Admin tidak dapat membuka rute ini (guard rute + menu tersembunyi + RPC Owner-only).
class SalesReportScreen extends StatefulWidget {
  final AuthUser currentUser;
  final AuthService authService;
  final ReportService reportService;
  final OrderService? orderService;
  final ProductService? productService;

  const SalesReportScreen({
    super.key,
    required this.currentUser,
    required this.authService,
    required this.reportService,
    this.orderService,
    this.productService,
  });

  @override
  State<SalesReportScreen> createState() => _SalesReportScreenState();
}

class _SalesReportScreenState extends State<SalesReportScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _txSearchController = TextEditingController();

  _ReportPeriod _period = _ReportPeriod.all;
  DateTime? _from;
  DateTime? _to;
  DateTimeRange? _customRange;

  SalesReport? _report;
  List<SalesReportBreakdown> _brands = [];
  List<SalesReportBreakdown> _categories = [];

  List<Order> _allOrders = [];
  Map<String, Product> _productsById = {};
  String? _txCategory;
  String? _txBrand;
  String _txSearch = '';

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.currentUser.role.canViewProfit) {
      _loadReport();
    } else {
      _isLoading = false;
      _errorMessage = 'Akses ditolak: laporan penjualan dan keuntungan hanya tersedia untuk Owner.';
    }
  }

  @override
  void dispose() {
    _txSearchController.dispose();
    super.dispose();
  }

  DateTime _startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime _endOfDay(DateTime d) =>
      DateTime(d.year, d.month, d.day, 23, 59, 59, 999);

  void _applyPeriod(_ReportPeriod period) {
    final now = DateTime.now();
    DateTime? from;
    DateTime? to;

    switch (period) {
      case _ReportPeriod.today:
        from = _startOfDay(now);
        to = _endOfDay(now);
        break;
      case _ReportPeriod.week:
        final start = _startOfDay(
          now.subtract(Duration(days: now.weekday - 1)),
        );
        from = start;
        to = _endOfDay(start.add(const Duration(days: 6)));
        break;
      case _ReportPeriod.month:
        from = DateTime(now.year, now.month, 1);
        to = _endOfDay(DateTime(now.year, now.month + 1, 0));
        break;
      case _ReportPeriod.year:
        from = DateTime(now.year, 1, 1);
        to = _endOfDay(DateTime(now.year, 12, 31));
        break;
      case _ReportPeriod.all:
      case _ReportPeriod.custom:
        from = null;
        to = null;
        break;
    }

    setState(() {
      _period = period;
      _from = from;
      _to = to;
      if (period != _ReportPeriod.custom) {
        _customRange = null;
      }
    });
    _loadReport();
  }

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final initial =
        _customRange ??
        DateTimeRange(
          start: _startOfDay(now.subtract(const Duration(days: 30))),
          end: _endOfDay(now),
        );

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 1, 12, 31),
      initialDateRange: initial,
      helpText: 'Pilih rentang tanggal laporan',
      saveText: 'Terapkan',
    );

    if (picked == null) return;

    setState(() {
      _period = _ReportPeriod.custom;
      _customRange = picked;
      _from = _startOfDay(picked.start);
      _to = _endOfDay(picked.end);
    });
    _loadReport();
  }

  Future<void> _loadReport() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final role = widget.currentUser.role;
      final futures = <Future<Object?>>[
        widget.reportService.getSalesReport(
          from: _from,
          to: _to,
          actorRole: role,
        ),
        widget.reportService.getBrandSales(
          from: _from,
          to: _to,
          actorRole: role,
        ),
        widget.reportService.getCategorySales(
          from: _from,
          to: _to,
          actorRole: role,
        ),
        widget.orderService?.getOrders() ?? Future.value(<Order>[]),
        widget.productService?.getProducts() ?? Future.value(<Product>[]),
      ];

      final results = await Future.wait(futures);

      if (!mounted) return;
      final products = results[4] as List<Product>;
      setState(() {
        _report = results[0] as SalesReport;
        _brands = results[1] as List<SalesReportBreakdown>;
        _categories = results[2] as List<SalesReportBreakdown>;
        _allOrders = results[3] as List<Order>;
        _productsById = {for (final p in products) p.id: p};
        _isLoading = false;
      });
    } on ReportException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat laporan: $e';
        _isLoading = false;
      });
    }
  }

  bool _isPaidCompleted(Order o) =>
      o.paymentStatus == PaymentStatus.paid &&
      o.status == OrderStatus.completed;

  bool _inSelectedRange(DateTime date) {
    if (_from != null && date.isBefore(_from!)) return false;
    if (_to != null && date.isAfter(_to!)) return false;
    return true;
  }

  List<String> get _categoryOptions {
    final set = <String>{};
    for (final p in _productsById.values) {
      final c = p.category.trim();
      if (c.isNotEmpty) set.add(c);
    }
    final list = set.toList()..sort();
    return list;
  }

  List<String> get _brandOptions {
    final set = <String>{};
    for (final p in _productsById.values) {
      final b = p.brand.trim();
      if (b.isNotEmpty) set.add(b);
    }
    final list = set.toList()..sort();
    return list;
  }

  /// Daftar transaksi berhasil (lunas + selesai) pada periode dan filter aktif.
  List<Order> get _visibleTransactions {
    final query = _txSearch.trim().toLowerCase();
    final list = _allOrders.where((order) {
      if (!_isPaidCompleted(order)) return false;
      if (!_inSelectedRange(order.orderDate)) return false;

      final product = _productsById[order.productId];
      if (_txCategory != null && _txCategory!.isNotEmpty) {
        if ((product?.category.trim() ?? '') != _txCategory) return false;
      }
      if (_txBrand != null && _txBrand!.isNotEmpty) {
        if ((product?.brand.trim() ?? '') != _txBrand) return false;
      }

      if (query.isNotEmpty) {
        final haystack =
            '${order.orderCode} ${order.customerName} ${order.customerPhone}'
                .toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      return true;
    }).toList();

    list.sort((a, b) => b.orderDate.compareTo(a.orderDate));
    return list;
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

  void _handleDrawerMenu(AppMenuItem menu) {
    Navigator.of(context).pop();

    if (!widget.currentUser.role.canAccess(menu.id)) {
      _showSnackBar(
        'Akses ditolak: menu ${menu.title} hanya tersedia untuk Owner.',
      );
      return;
    }

    if (menu.id == AppMenuId.salesReports) {
      return;
    }

    final route = AppRoutes.routeForMenu(menu.id);
    if (route != null) {
      Navigator.of(context)
          .pushReplacementNamed(route, arguments: widget.currentUser);
      return;
    }

    _showSnackBar('Menu ${menu.title} belum tersedia.');
  }

  Future<void> _handleLogout() async {
    Navigator.of(context).pop();
    await widget.authService.logout();
    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  String _formatRangeLabel() {
    if (_period == _ReportPeriod.custom && _customRange != null) {
      String d(DateTime x) =>
          '${x.day.toString().padLeft(2, '0')}/${x.month.toString().padLeft(2, '0')}/${x.year}';
      return '${d(_customRange!.start)} - ${d(_customRange!.end)}';
    }
    switch (_period) {
      case _ReportPeriod.today:
        return 'Hari ini';
      case _ReportPeriod.week:
        return 'Minggu ini';
      case _ReportPeriod.month:
        return 'Bulan ini';
      case _ReportPeriod.year:
        return 'Tahun ini';
      case _ReportPeriod.all:
        return 'Semua periode';
      case _ReportPeriod.custom:
        return 'Rentang kustom';
    }
  }

  String _formatDateTime(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString();
    final h = date.hour.toString().padLeft(2, '0');
    final min = date.minute.toString().padLeft(2, '0');
    return '$d/$m/$y • $h:$min';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: AppDrawer(
        currentUser: widget.currentUser,
        selectedMenu: AppMenuId.salesReports,
        onSelectMenu: _handleDrawerMenu,
        onLogout: _handleLogout,
        isSimulationMode: widget.authService.isSimulationMode,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 640;
            final padding = isWide
                ? AppConstants.pagePaddingTablet
                : AppConstants.pagePaddingMobile;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(padding, 16, padding, 0),
                      child: _buildHeader(),
                    ),
                    Expanded(child: _buildBody(padding)),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.warmBorder),
          ),
          child: IconButton(
            key: const Key('reports_menu_button'),
            tooltip: 'Buka menu navigasi',
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            icon: const Icon(Icons.menu_rounded, color: AppColors.darkBrown),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Laporan Penjualan', style: AppStyles.headlineLarge),
              Text(
                'Omset, modal, keuntungan, dan riwayat transaksi (khusus Owner)',
                style: AppStyles.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('reports_back_dashboard_button'),
          tooltip: 'Kembali ke Dashboard',
          onPressed: () {
            Navigator.of(context).pushReplacementNamed(
              AppRoutes.dashboard,
              arguments: widget.currentUser,
            );
          },
          icon: const Icon(
            Icons.dashboard_outlined,
            color: AppColors.coralRedDark,
          ),
        ),
      ],
    );
  }

  Widget _buildBody(double padding) {
    if (_isLoading) {
      return const Center(
        key: ValueKey('reports_loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.coralRed),
            SizedBox(height: 12),
            Text('Memuat laporan penjualan...', style: AppStyles.bodySmall),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        key: const ValueKey('reports_error'),
        child: Padding(
          padding: EdgeInsets.all(padding),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: AppStyles.cardDecoration(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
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
                  key: const Key('reports_retry_button'),
                  onPressed: _loadReport,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Muat Ulang'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final report = _report ?? const SalesReport();
    final transactions = _visibleTransactions;

    return RefreshIndicator(
      color: AppColors.coralRed,
      onRefresh: _loadReport,
      child: ListView(
        key: const ValueKey('reports_content'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(padding, 14, padding, 96),
        children: [
          if (widget.reportService.isLocalStorage) ...[
            const PlaceholderNoticeBanner(
              title: 'Data Simulasi Lokal',
              message: 'Laporan dihitung dari order dan produk pada penyimpanan lokal. Pada backend Supabase, angka berasal dari RPC laporan (Owner-only) dan product_costs.',
            ),
            const SizedBox(height: 14),
          ],
          _buildPeriodFilters(),
          const SizedBox(height: 6),
          Text(
            'Periode: ${_formatRangeLabel()}',
            style: AppStyles.bodySmall.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
          _buildSummaryGrid(report),
          const SizedBox(height: 20),
          _buildBreakdownSection(
            title: 'Penjualan per Kategori',
            items: _categories,
            emptyMessage: 'Belum ada penjualan kategori pada periode ini.',
          ),
          const SizedBox(height: 20),
          _buildBreakdownSection(
            title: 'Penjualan per Brand',
            items: _brands,
            emptyMessage: 'Belum ada penjualan brand pada periode ini.',
          ),
          const SizedBox(height: 24),
          _buildTransactionsSection(transactions),
          if (report.orderCount == 0) ...[
            const SizedBox(height: 20),
            _buildEmptyReport(),
          ],
        ],
      ),
    );
  }

  Widget _buildPeriodFilters() {
    final chips = <_ReportPeriod, String>{
      _ReportPeriod.today: 'Hari Ini',
      _ReportPeriod.week: 'Minggu Ini',
      _ReportPeriod.month: 'Bulan Ini',
      _ReportPeriod.year: 'Tahun Ini',
      _ReportPeriod.all: 'Semua',
    };

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          ...chips.entries.map((entry) {
            final selected = _period == entry.key;
            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                key: Key('report_period_${entry.key.name}'),
                selected: selected,
                showCheckmark: false,
                selectedColor: AppColors.coralRed,
                backgroundColor: AppColors.pureWhite,
                side: BorderSide(
                  color: selected ? AppColors.coralRed : AppColors.warmBorder,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
                ),
                label: Text(
                  entry.value,
                  style: AppStyles.labelBadge.copyWith(
                    fontSize: 12,
                    color: selected ? AppColors.pureWhite : AppColors.darkBrown,
                  ),
                ),
                onSelected: (_) => _applyPeriod(entry.key),
              ),
            );
          }),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: OutlinedButton.icon(
              key: const Key('report_custom_range_button'),
              onPressed: _pickCustomRange,
              icon: const Icon(Icons.date_range_outlined, size: 18),
              label: Text(
                _period == _ReportPeriod.custom ? 'Rentang Aktif' : 'Rentang',
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.coralRedDark,
                side: BorderSide(
                  color: _period == _ReportPeriod.custom
                      ? AppColors.coralRed
                      : AppColors.peach,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryGrid(SalesReport report) {
    final cards = <Widget>[
      _summaryCard(
        label: 'Total Omset',
        value: CurrencyFormatter.formatRupiah(report.totalRevenue),
        icon: Icons.payments_rounded,
        bg: AppColors.cream,
        color: AppColors.darkBrown,
      ),
      _summaryCard(
        label: 'Transaksi Berhasil',
        value: '${report.orderCount}',
        icon: Icons.receipt_long_rounded,
        bg: AppColors.statusAvailableBg,
        color: AppColors.statusAvailable,
      ),
      _summaryCard(
        label: 'Produk Terjual',
        value: '${report.productsSold}',
        icon: Icons.checkroom_rounded,
        bg: AppColors.peachLight,
        color: AppColors.coralRedDark,
      ),
      _summaryCard(
        label: 'Total Modal',
        value: CurrencyFormatter.formatRupiah(report.totalCost),
        icon: Icons.inventory_2_outlined,
        bg: AppColors.statusBookedBg,
        color: AppColors.statusBooked,
      ),
    ];

    return Column(
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final itemWidth = (constraints.maxWidth - 12) / 2;
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: cards
                  .map((c) => SizedBox(width: itemWidth, child: c))
                  .toList(),
            );
          },
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.coralRed, AppColors.coralRedDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(AppStyles.cardRadius),
          ),
          child: Row(
            children: [
              const Icon(Icons.trending_up_rounded, color: AppColors.pureWhite),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Keuntungan',
                      style: AppStyles.bodySmall.copyWith(
                        color: AppColors.pureWhite.withValues(alpha: 0.85),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      CurrencyFormatter.formatRupiah(report.totalProfit),
                      style: AppStyles.headlineLarge.copyWith(
                        color: AppColors.pureWhite,
                        fontSize: 22,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _summaryCard({
    required String label,
    required String value,
    required IconData icon,
    required Color bg,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppStyles.cardRadius),
        border: Border.all(color: AppColors.warmBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 8),
          Text(
            label,
            style: AppStyles.bodySmall.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppStyles.titleMedium.copyWith(fontSize: 16, color: color),
          ),
        ],
      ),
    );
  }

  Widget _buildBreakdownSection({
    required String title,
    required List<SalesReportBreakdown> items,
    required String emptyMessage,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: AppStyles.titleMedium),
        const SizedBox(height: 8),
        if (items.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: AppStyles.cardDecoration(),
            child: Row(
              children: [
                const Icon(Icons.inbox_outlined, color: AppColors.brownMuted),
                const SizedBox(width: 10),
                Expanded(child: Text(emptyMessage, style: AppStyles.bodySmall)),
              ],
            ),
          )
        else
          ...items.map(_buildBreakdownRow),
      ],
    );
  }

  Widget _buildBreakdownRow(SalesReportBreakdown item) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: AppStyles.cardDecoration(),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppStyles.titleMedium.copyWith(fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(
                  '${item.orderCount} transaksi',
                  style: AppStyles.bodySmall,
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                CurrencyFormatter.formatRupiah(item.revenue),
                style: AppStyles.titleMedium.copyWith(fontSize: 14),
              ),
              const SizedBox(height: 2),
              Text(
                'Laba ${CurrencyFormatter.formatRupiah(item.profit)}',
                style: AppStyles.labelBadge.copyWith(
                  fontSize: 10.5,
                  color: AppColors.statusAvailable,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ----------------------- Riwayat transaksi ------------------------------

  Widget _buildTransactionsSection(List<Order> transactions) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Riwayat Transaksi Berhasil (${transactions.length})',
          style: AppStyles.titleMedium,
        ),
        const SizedBox(height: 10),
        _buildTransactionFilters(),
        const SizedBox(height: 12),
        if (transactions.isEmpty)
          Container(
            key: const Key('reports_transactions_empty'),
            padding: const EdgeInsets.all(18),
            decoration: AppStyles.cardDecoration(),
            child: Row(
              children: [
                const Icon(
                  Icons.receipt_long_outlined,
                  color: AppColors.brownMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tidak ada transaksi lunas yang cocok pada periode/filter ini.',
                    style: AppStyles.bodySmall,
                  ),
                ),
              ],
            ),
          )
        else
          ...transactions.map(_buildTransactionTile),
      ],
    );
  }

  Widget _buildTransactionFilters() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        children: [
          TextField(
            key: const Key('report_tx_search_field'),
            controller: _txSearchController,
            onChanged: (v) => setState(() => _txSearch = v),
            decoration: AppStyles.inputDecoration(
              label: 'Cari transaksi',
              hint: 'Nomor order, nama, atau WhatsApp pelanggan',
              prefixIcon: const Icon(
                Icons.search_rounded,
                color: AppColors.brownMuted,
              ),
              suffixIcon: _txSearch.isNotEmpty
                  ? IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: () {
                        _txSearchController.clear();
                        setState(() => _txSearch = '');
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        color: AppColors.brownMuted,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildDropdown(
                  key: const Key('report_category_filter'),
                  label: 'Kategori',
                  value: _txCategory,
                  options: _categoryOptions,
                  allLabel: 'Semua Kategori',
                  onChanged: (v) => setState(() => _txCategory = v),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildDropdown(
                  key: const Key('report_brand_filter'),
                  label: 'Brand',
                  value: _txBrand,
                  options: _brandOptions,
                  allLabel: 'Semua Brand',
                  onChanged: (v) => setState(() => _txBrand = v),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDropdown({
    required Key key,
    required String label,
    required String? value,
    required List<String> options,
    required String allLabel,
    required ValueChanged<String?> onChanged,
  }) {
    final items = <String?>[null, ...options];
    return InputDecorator(
      key: key,
      decoration: AppStyles.inputDecoration(label: label),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          isExpanded: true,
          value: value,
          hint: Text(allLabel, style: AppStyles.bodySmall),
          items: items
              .map(
                (v) => DropdownMenuItem<String?>(
                  value: v,
                  child: Text(
                    v ?? allLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppStyles.bodyMedium.copyWith(fontSize: 13),
                  ),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget _buildTransactionTile(Order order) {
    final product = _productsById[order.productId];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  order.orderCode,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppStyles.titleMedium.copyWith(fontSize: 14),
                ),
              ),
              _miniBadge(
                order.paymentStatus.label,
                order.paymentStatus.textColor,
                order.paymentStatus.backgroundColor,
              ),
              const SizedBox(width: 6),
              _miniBadge(
                order.status.label,
                order.status.textColor,
                order.status.backgroundColor,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            order.customerName,
            style: AppStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 2),
          Text(
            '${_formatDateTime(order.orderDate)} • 1 produk'
            '${product != null ? ' (${product.productName})' : ''}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppStyles.bodySmall,
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total ${CurrencyFormatter.formatRupiah(order.totalAmount)}',
                style: AppStyles.titleMedium.copyWith(
                  fontSize: 14,
                  color: AppColors.coralRedDark,
                ),
              ),
              if (product != null && product.brand.trim().isNotEmpty)
                Text(product.brand, style: AppStyles.bodySmall),
            ],
          ),
        ],
      ),
    );
  }

  Widget _miniBadge(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
      ),
      child: Text(
        label,
        style: AppStyles.labelBadge.copyWith(fontSize: 10, color: textColor),
      ),
    );
  }

  Widget _buildEmptyReport() {
    return Container(
      key: const Key('reports_empty_state'),
      padding: const EdgeInsets.all(24),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.peachLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.bar_chart_rounded,
              size: 28,
              color: AppColors.coralRedDark,
            ),
          ),
          const SizedBox(height: 12),
          const Text('Belum ada penjualan lunas', style: AppStyles.titleMedium),
          const SizedBox(height: 6),
          const Text(
            'Order yang sudah dibayar dan selesai akan dihitung sebagai omset, modal, dan keuntungan. Order Unpaid/Cancelled tidak dihitung.',
            textAlign: TextAlign.center,
            style: AppStyles.bodySmall,
          ),
        ],
      ),
    );
  }
}
