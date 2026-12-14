import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/product.dart';
import '../models/user_role.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/booking_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../widgets/app_drawer.dart';
import '../widgets/booking_card.dart';
import '../widgets/placeholder_notice_banner.dart';
import 'booking_detail_screen.dart';
import 'booking_form_screen.dart';

/// Halaman daftar Booking barang thrift (akses Owner & Admin).
/// Menampilkan data dari [BookingService] yang dipadukan dengan [ProductService].
class BookingListScreen extends StatefulWidget {
  final AuthUser currentUser;
  final AuthService authService;
  final BookingService bookingService;
  final ProductService productService;
  final OrderService? orderService;

  const BookingListScreen({
    super.key,
    required this.currentUser,
    required this.authService,
    required this.bookingService,
    required this.productService,
    this.orderService,
  });

  @override
  State<BookingListScreen> createState() => _BookingListScreenState();
}

class _BookingListScreenState extends State<BookingListScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  List<Booking> _allBookings = [];
  List<Booking> _filteredBookings = [];
  Map<String, Product> _productsById = {};

  String _searchQuery = '';
  BookingStatus? _selectedStatus;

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
      _searchQuery.trim().isNotEmpty || _selectedStatus != null;

  Future<void> _loadData({bool showLoading = true}) async {
    setState(() {
      if (showLoading) {
        _isLoading = true;
      }
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        widget.bookingService.getBookings(),
        widget.productService.getProducts(),
      ]);

      if (!mounted) return;
      final bookings = results[0] as List<Booking>;
      final products = results[1] as List<Product>;

      setState(() {
        _allBookings = bookings;
        _productsById = {for (final product in products) product.id: product};
        _applyFilters();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat data booking: $e';
        _isLoading = false;
      });
    }
  }

  void _applyFilters() {
    final query = _searchQuery.trim().toLowerCase();
    _filteredBookings = _allBookings.where((booking) {
      final matchesStatus =
          _selectedStatus == null || booking.status == _selectedStatus;
      if (!matchesStatus) return false;

      if (query.isEmpty) return true;

      final product = _productsById[booking.productId];
      final productName = product?.productName.toLowerCase() ?? '';
      final productCode = product?.productCode.toLowerCase() ?? '';

      return booking.bookingCode.toLowerCase().contains(query) ||
          booking.customerName.toLowerCase().contains(query) ||
          booking.customerPhone.toLowerCase().contains(query) ||
          productName.contains(query) ||
          productCode.contains(query);
    }).toList();
  }

  void _resetFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _selectedStatus = null;
      _applyFilters();
    });
  }

  Future<void> _openAddBookingForm() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final created = await Navigator.of(context).push<Booking>(
      MaterialPageRoute<Booking>(
        builder: (_) => BookingFormScreen(
          currentUser: widget.currentUser,
          bookingService: widget.bookingService,
          productService: widget.productService,
        ),
      ),
    );

    if (created != null && mounted) {
      await _loadData(showLoading: false);
      if (!mounted) return;
      _showSnackBar('Booking ${created.bookingCode} berhasil ditambahkan.');
    }
  }

  Future<void> _openBookingDetail(Booking booking) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => BookingDetailScreen(
          currentUser: widget.currentUser,
          booking: booking,
          product: _productsById[booking.productId],
          bookingService: widget.bookingService,
          productService: widget.productService,
          orderService: widget.orderService,
        ),
      ),
    );

    if (changed == true && mounted) {
      await _loadData(showLoading: false);
    }
  }

  int _countByStatus(BookingStatus? status) {
    if (status == null) return _allBookings.length;
    return _allBookings.where((booking) => booking.status == status).length;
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

    if (menu.id == AppMenuId.bookings) {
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

    if (menu.id == AppMenuId.orders) {
      Navigator.of(
        context,
      ).pushReplacementNamed(AppRoutes.orders, arguments: widget.currentUser);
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
        selectedMenu: AppMenuId.bookings,
        onSelectMenu: _handleDrawerMenu,
        onLogout: _handleLogout,
        isSimulationMode: widget.authService.isSimulationMode,
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_booking_fab'),
        onPressed: _openAddBookingForm,
        backgroundColor: AppColors.coralRed,
        foregroundColor: AppColors.pureWhite,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Booking'),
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
            key: const Key('bookings_menu_button'),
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
              const Text('Daftar Booking', style: AppStyles.headlineLarge),
              Text(
                '${_allBookings.length} data booking tersimpan lokal',
                style: AppStyles.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('bookings_back_dashboard_button'),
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

  Widget _buildBodyContent({required double horizontalPadding}) {
    if (_isLoading) {
      return const Center(
        key: ValueKey('bookings_loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.coralRed),
            SizedBox(height: 12),
            Text('Memuat daftar booking lokal...', style: AppStyles.bodySmall),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        key: const ValueKey('bookings_error'),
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
                  key: const Key('bookings_retry_button'),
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
        key: const ValueKey('bookings_content'),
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
                  if (widget.bookingService.isLocalStorage) ...[
                    const PlaceholderNoticeBanner(
                      title: 'Data Simulasi Lokal',
                      message: 'Daftar booking ini masih menggunakan data simulasi lokal sementara dan belum terhubung ke REST API maupun PostgreSQL.',
                    ),
                    const SizedBox(height: 14),
                  ],
                  _buildSearchBar(),
                  const SizedBox(height: 12),
                  _buildStatusFilterChips(),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Menampilkan ${_filteredBookings.length} dari ${_allBookings.length} booking',
                          style: AppStyles.bodySmall.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_hasActiveFilter) ...[
                        const SizedBox(width: 8),
                        TextButton.icon(
                          key: const Key('booking_reset_filter_button'),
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
          if (_filteredBookings.isEmpty)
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
                itemCount: _filteredBookings.length,
                itemBuilder: (context, index) {
                  final booking = _filteredBookings[index];
                  final product = _productsById[booking.productId];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: BookingCard(
                      booking: booking,
                      product: product,
                      onTap: () => _openBookingDetail(booking),
                    ),
                  );
                },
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
        key: const Key('booking_search_field'),
        controller: _searchController,
        onChanged: (value) {
          setState(() {
            _searchQuery = value;
            _applyFilters();
          });
        },
        decoration: AppStyles.inputDecoration(
          label: 'Cari booking',
          hint: 'Kode booking, nama pembeli, WhatsApp, nama/kode produk',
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

  Widget _buildStatusFilterChips() {
    final options = <BookingStatus?>[
      null,
      BookingStatus.active,
      BookingStatus.expired,
      BookingStatus.cancelled,
      BookingStatus.converted,
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: options.map((status) {
          final isSelected = _selectedStatus == status;
          final labelText = status == null ? 'Semua' : status.label;
          final count = _countByStatus(status);
          final chipKey = Key(
            'booking_filter_${status == null ? 'all' : status.name}',
          );

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              key: chipKey,
              selected: isSelected,
              showCheckmark: false,
              selectedColor: AppColors.coralRed,
              backgroundColor: AppColors.pureWhite,
              side: BorderSide(
                color: isSelected ? AppColors.coralRed : AppColors.warmBorder,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
              ),
              label: Text(
                '$labelText ($count)',
                style: AppStyles.labelBadge.copyWith(
                  fontSize: 12,
                  color: isSelected ? AppColors.pureWhite : AppColors.darkBrown,
                ),
              ),
              onSelected: (_) {
                setState(() {
                  _selectedStatus = status;
                  _applyFilters();
                });
              },
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEmptyState() {
    final hasAnyBookings = _allBookings.isNotEmpty;
    final isFiltering = _hasActiveFilter;

    return Container(
      key: const Key('bookings_empty_state'),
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
                  : Icons.bookmark_border_rounded,
              size: 28,
              color: AppColors.coralRedDark,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            hasAnyBookings && isFiltering
                ? 'Booking tidak ditemukan'
                : 'Belum ada data booking',
            style: AppStyles.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            hasAnyBookings && isFiltering
                ? 'Tidak ada booking yang cocok dengan kata kunci atau filter status saat ini.'
                : 'Data booking dari TikTok Live dan WhatsApp akan muncul di halaman ini.',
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
