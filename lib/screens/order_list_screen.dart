import 'package:flutter/material.dart';

import '../models/order.dart';
import '../models/product.dart';
import '../models/user_role.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../widgets/app_drawer.dart';
import '../widgets/order_card.dart';
import '../widgets/placeholder_notice_banner.dart';
import 'order_detail_screen.dart';

/// Halaman pusat pengelolaan Order (akses Owner & Admin).
/// Menampilkan data dari [OrderService] yang dipadukan dengan [ProductService].
class OrderListScreen extends StatefulWidget {
  final AuthUser currentUser;
  final AuthService authService;
  final OrderService orderService;
  final ProductService productService;

  const OrderListScreen({
    super.key,
    required this.currentUser,
    required this.authService,
    required this.orderService,
    required this.productService,
  });

  @override
  State<OrderListScreen> createState() => _OrderListScreenState();
}

class _OrderListScreenState extends State<OrderListScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  List<Order> _allOrders = [];
  List<Order> _filteredOrders = [];
  Map<String, Product> _productsById = {};

  String _searchQuery = '';
  OrderStatus? _selectedStatus;
  PaymentStatus? _selectedPaymentStatus;

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _hasActiveFilter =>
      _searchQuery.trim().isNotEmpty ||
      _selectedStatus != null ||
      _selectedPaymentStatus != null;

  Future<void> _loadData({bool showLoading = true}) async {
    setState(() {
      if (showLoading) {
        _isLoading = true;
      }
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        widget.orderService.getOrders(),
        widget.productService.getProducts(),
      ]);

      if (!mounted) return;
      final orders = results[0] as List<Order>;
      final products = results[1] as List<Product>;

      setState(() {
        _allOrders = orders;
        _productsById = {for (final product in products) product.id: product};
        _applyFilters();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat data order: $e';
        _isLoading = false;
      });
    }
  }

  void _applyFilters() {
    final query = _searchQuery.trim().toLowerCase();
    _filteredOrders = _allOrders.where((order) {
      final matchesStatus =
          _selectedStatus == null || order.status == _selectedStatus;
      if (!matchesStatus) return false;

      final matchesPayment =
          _selectedPaymentStatus == null ||
          order.paymentStatus == _selectedPaymentStatus;
      if (!matchesPayment) return false;

      if (query.isEmpty) return true;

      final product = _productsById[order.productId];
      final productName = product?.productName.toLowerCase() ?? '';
      final productCode = product?.productCode.toLowerCase() ?? '';

      return order.orderCode.toLowerCase().contains(query) ||
          order.customerName.toLowerCase().contains(query) ||
          order.customerPhone.toLowerCase().contains(query) ||
          productName.contains(query) ||
          productCode.contains(query);
    }).toList();
  }

  void _resetFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _selectedStatus = null;
      _selectedPaymentStatus = null;
      _applyFilters();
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

  Future<void> _openOrderDetail(Order order) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => OrderDetailScreen(
          currentUser: widget.currentUser,
          order: order,
          orderService: widget.orderService,
          productService: widget.productService,
        ),
      ),
    );

    if (changed == true && mounted) {
      await _loadData(showLoading: false);
    }
  }

  void _handleDrawerMenu(AppMenuItem menu) {
    Navigator.of(context).pop();

    if (!widget.currentUser.role.canAccess(menu.id)) {
      _showSnackBar(
        'Akses ditolak: menu ${menu.title} hanya tersedia untuk Owner.',
      );
      return;
    }

    if (menu.id == AppMenuId.orders) {
      return;
    }

    if (menu.id == AppMenuId.dashboard) {
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.dashboard,
        arguments: widget.currentUser,
      );
      return;
    }

    if (menu.id == AppMenuId.products) {
      Navigator.of(
        context,
      ).pushReplacementNamed(AppRoutes.products, arguments: widget.currentUser);
      return;
    }

    if (menu.id == AppMenuId.bookings) {
      Navigator.of(
        context,
      ).pushReplacementNamed(AppRoutes.bookings, arguments: widget.currentUser);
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

  int _countByStatus(OrderStatus? status) {
    if (status == null) return _allOrders.length;
    return _allOrders.where((order) => order.status == status).length;
  }

  int _countByPaymentStatus(PaymentStatus status) {
    return _allOrders.where((order) => order.paymentStatus == status).length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: AppDrawer(
        currentUser: widget.currentUser,
        selectedMenu: AppMenuId.orders,
        onSelectMenu: _handleDrawerMenu,
        onLogout: _handleLogout,
        isSimulationMode: widget.authService.isSimulationMode,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 640;
            final horizontalPadding = isWide
                ? AppConstants.pagePaddingTablet
                : AppConstants.pagePaddingMobile;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        horizontalPadding,
                        16,
                        horizontalPadding,
                        0,
                      ),
                      child: _buildHeader(),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: _buildBodyContent(
                          horizontalPadding: horizontalPadding,
                          isWide: isWide,
                        ),
                      ),
                    ),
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
            key: const Key('orders_menu_button'),
            tooltip: 'Buka menu navigasi',
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            icon: const Icon(Icons.menu_rounded, color: AppColors.darkBrown),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Pesanan', style: AppStyles.headlineLarge),
              Text(
                '${_allOrders.length} data order tersimpan',
                style: AppStyles.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('orders_back_dashboard_button'),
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

  Widget _buildBodyContent({
    required double horizontalPadding,
    required bool isWide,
  }) {
    if (_isLoading) {
      return const Center(
        key: ValueKey('orders_loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.coralRed),
            SizedBox(height: 12),
            Text('Memuat daftar order lokal...', style: AppStyles.bodySmall),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        key: const ValueKey('orders_error'),
        child: Padding(
          padding: EdgeInsets.all(horizontalPadding),
          child: Container(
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
                  key: const Key('orders_retry_button'),
                  onPressed: _loadData,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Muat Ulang'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.coralRed,
      onRefresh: () => _loadData(showLoading: false),
      child: CustomScrollView(
        key: const ValueKey('orders_content'),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              14,
              horizontalPadding,
              0,
            ),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.orderService.isLocalStorage) ...[
                    const PlaceholderNoticeBanner(
                      title: 'Data Simulasi Lokal',
                      message: 'Daftar order ini masih menggunakan data simulasi lokal sementara dan belum terhubung ke REST API maupun PostgreSQL.',
                    ),
                    const SizedBox(height: 14),
                  ],
                  _buildSummaryRow(isWide: isWide),
                  const SizedBox(height: 14),
                  _buildSearchBar(),
                  const SizedBox(height: 12),
                  _buildFilterDropdowns(),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Menampilkan ${_filteredOrders.length} dari ${_allOrders.length} order',
                          style: AppStyles.bodySmall.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_hasActiveFilter) ...[
                        const SizedBox(width: 8),
                        TextButton.icon(
                          key: const Key('order_reset_filter_button'),
                          onPressed: _resetFilters,
                          icon: const Icon(
                            Icons.filter_alt_off_outlined,
                            size: 18,
                          ),
                          label: const Text('Reset Filter'),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.coralRedDark,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          if (_filteredOrders.isEmpty)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                8,
                horizontalPadding,
                96,
              ),
              sliver: SliverToBoxAdapter(child: _buildEmptyState()),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                4,
                horizontalPadding,
                96,
              ),
              sliver: SliverList.builder(
                itemCount: _filteredOrders.length,
                itemBuilder: (context, index) {
                  final order = _filteredOrders[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: OrderCard(
                      order: order,
                      product: _productsById[order.productId],
                      onTap: () => _openOrderDetail(order),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow({required bool isWide}) {
    final items = [
      _OrderSummaryData(
        label: 'Total Order',
        value: _allOrders.length,
        bgColor: AppColors.cream,
        textColor: AppColors.darkBrown,
      ),
      _OrderSummaryData(
        label: 'Pending',
        value: _countByStatus(OrderStatus.pending),
        bgColor: AppColors.statusBookedBg,
        textColor: AppColors.statusBooked,
      ),
      _OrderSummaryData(
        label: 'Completed',
        value: _countByStatus(OrderStatus.completed),
        bgColor: AppColors.statusAvailableBg,
        textColor: AppColors.statusAvailable,
      ),
      _OrderSummaryData(
        label: 'Cancelled',
        value: _countByStatus(OrderStatus.cancelled),
        bgColor: const Color(0xFFFDECEA),
        textColor: const Color(0xFFC62828),
      ),
      _OrderSummaryData(
        label: 'Belum Dibayar',
        value: _countByPaymentStatus(PaymentStatus.unpaid),
        bgColor: AppColors.peachLight,
        textColor: AppColors.coralRedDark,
      ),
    ];

    if (isWide) {
      return Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            Expanded(child: _buildSummaryMiniCard(items[i])),
            if (i < items.length - 1) const SizedBox(width: 10),
          ],
        ],
      );
    }

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _buildSummaryMiniCard(items[0])),
            const SizedBox(width: 10),
            Expanded(child: _buildSummaryMiniCard(items[1])),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _buildSummaryMiniCard(items[2])),
            const SizedBox(width: 10),
            Expanded(child: _buildSummaryMiniCard(items[3])),
          ],
        ),
        const SizedBox(height: 10),
        _buildSummaryMiniCard(items[4]),
      ],
    );
  }

  Widget _buildSummaryMiniCard(_OrderSummaryData data) {
    return Container(
      key: Key(
        'order_summary_${data.label.toLowerCase().replaceAll(' ', '_')}',
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: data.bgColor,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.warmBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              data.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppStyles.bodySmall.copyWith(
                color: data.textColor,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '${data.value}',
            style: AppStyles.titleLarge.copyWith(
              fontSize: 18,
              color: data.textColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppStyles.cardDecoration(),
      child: TextField(
        key: const Key('order_search_field'),
        controller: _searchController,
        onChanged: (value) {
          setState(() {
            _searchQuery = value;
            _applyFilters();
          });
        },
        decoration: AppStyles.inputDecoration(
          label: 'Cari order',
          hint: 'Kode order, nama pelanggan, WhatsApp, nama/kode produk',
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.brownMuted,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  tooltip: 'Hapus pencarian',
                  onPressed: () {
                    setState(() {
                      _searchController.clear();
                      _searchQuery = '';
                      _applyFilters();
                    });
                  },
                  icon: const Icon(
                    Icons.close_rounded,
                    color: AppColors.brownMuted,
                  ),
                )
              : null,
        ),
      ),
    );
  }

  Widget _buildFilterDropdowns() {
    return Row(
      children: [
        Expanded(child: _buildStatusFilterDropdown()),
        const SizedBox(width: 10),
        Expanded(child: _buildPaymentFilterDropdown()),
      ],
    );
  }

  Widget _buildStatusFilterDropdown() {
    final options = <OrderStatus?>[
      null,
      OrderStatus.pending,
      OrderStatus.completed,
      OrderStatus.cancelled,
    ];

    return _buildFilterDropdownField<OrderStatus?>(
      dropdownKey: const Key('order_status_filter_dropdown'),
      label: 'Status Order',
      value: _selectedStatus,
      isActive: _selectedStatus != null,
      activeBorderColor: AppColors.coralRed,
      items: options.map((status) {
        final labelText = status == null ? 'Semua' : status.label;
        final count = _countByStatus(status);
        final itemKey = Key(
          'order_filter_${status == null ? 'all' : status.name}',
        );
        return DropdownMenuItem<OrderStatus?>(
          key: itemKey,
          value: status,
          child: Text(
            '$labelText ($count)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppStyles.bodyMedium.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.darkBrown,
            ),
          ),
        );
      }).toList(),
      selectedLabels: options
          .map(
            (status) =>
                '${status == null ? 'Semua' : status.label} (${_countByStatus(status)})',
          )
          .toList(),
      onChanged: (status) {
        setState(() {
          _selectedStatus = status;
          _applyFilters();
        });
      },
    );
  }

  Widget _buildPaymentFilterDropdown() {
    final options = <PaymentStatus?>[
      null,
      PaymentStatus.unpaid,
      PaymentStatus.paid,
    ];

    return _buildFilterDropdownField<PaymentStatus?>(
      dropdownKey: const Key('order_payment_filter_dropdown'),
      label: 'Pembayaran',
      value: _selectedPaymentStatus,
      isActive: _selectedPaymentStatus != null,
      activeBorderColor: AppColors.darkBrown,
      items: options.map((status) {
        final labelText = status == null ? 'Semua' : status.label;
        final count = status == null
            ? _allOrders.length
            : _countByPaymentStatus(status);
        final itemKey = Key(
          'order_payment_filter_${status == null ? 'all' : status.name}',
        );
        return DropdownMenuItem<PaymentStatus?>(
          key: itemKey,
          value: status,
          child: Text(
            '$labelText ($count)',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppStyles.bodyMedium.copyWith(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: AppColors.darkBrown,
            ),
          ),
        );
      }).toList(),
      selectedLabels: options.map((status) {
        final labelText = status == null ? 'Semua' : status.label;
        final count = status == null
            ? _allOrders.length
            : _countByPaymentStatus(status);
        return '$labelText ($count)';
      }).toList(),
      onChanged: (status) {
        setState(() {
          _selectedPaymentStatus = status;
          _applyFilters();
        });
      },
    );
  }

  Widget _buildFilterDropdownField<T>({
    required Key dropdownKey,
    required String label,
    required T value,
    required bool isActive,
    required Color activeBorderColor,
    required List<DropdownMenuItem<T>> items,
    required List<String> selectedLabels,
    required ValueChanged<T?> onChanged,
  }) {
    final borderColor = isActive ? activeBorderColor : AppColors.warmBorder;
    final borderSide = BorderSide(
      color: borderColor,
      width: isActive ? 1.2 : 1,
    );

    return DropdownButtonFormField<T>(
      key: dropdownKey,
     initialValue: value,
      isExpanded: true,
      dropdownColor: AppColors.pureWhite,
      borderRadius: BorderRadius.circular(14),
      icon: const Icon(
        Icons.keyboard_arrow_down_rounded,
        size: 20,
        color: AppColors.brownMuted,
      ),
      style: AppStyles.bodyMedium.copyWith(
        fontSize: 13,
        fontWeight: FontWeight.w500,
        color: AppColors.darkBrown,
      ),
      selectedItemBuilder: (context) => selectedLabels
          .map(
            (text) => Align(
              alignment: Alignment.centerLeft,
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppStyles.bodyMedium.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.darkBrown,
                ),
              ),
            ),
          )
          .toList(),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: AppStyles.bodySmall.copyWith(
          color: isActive ? activeBorderColor : AppColors.brownMuted,
          fontWeight: FontWeight.w600,
        ),
        floatingLabelBehavior: FloatingLabelBehavior.always,
        filled: true,
        fillColor: AppColors.pureWhite,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: borderSide,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: borderSide,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: AppColors.coralRed, width: 1.5),
        ),
      ),
      items: items,
      onChanged: onChanged,
    );
  }

  Widget _buildEmptyState() {
    final hasAnyOrders = _allOrders.isNotEmpty;
    final isFiltering = _hasActiveFilter;

    return Container(
      key: const Key('orders_empty_state'),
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
            child: Icon(
              isFiltering
                  ? Icons.search_off_rounded
                  : Icons.receipt_long_outlined,
              size: 28,
              color: AppColors.coralRedDark,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            hasAnyOrders && isFiltering
                ? 'Order tidak ditemukan'
                : 'Belum ada data order',
            style: AppStyles.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            hasAnyOrders && isFiltering
                ? 'Tidak ada order yang cocok dengan kata kunci atau filter yang aktif.'
                : 'Order dibuat dari Booking yang valid melalui halaman Detail Booking.',
            textAlign: TextAlign.center,
            style: AppStyles.bodySmall,
          ),
          const SizedBox(height: 16),
          if (isFiltering)
            OutlinedButton.icon(
              key: const Key('empty_reset_filter_button'),
              onPressed: _resetFilters,
              icon: const Icon(Icons.filter_alt_off_outlined),
              label: const Text('Reset Filter'),
            )
          else
            OutlinedButton.icon(
              onPressed: _loadData,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Muat Ulang'),
            ),
        ],
      ),
    );
  }
}

class _OrderSummaryData {
  final String label;
  final int value;
  final Color bgColor;
  final Color textColor;

  const _OrderSummaryData({
    required this.label,
    required this.value,
    required this.bgColor,
    required this.textColor,
  });
}
