import 'package:flutter/material.dart';

import '../models/customer.dart';
import '../models/user_role.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/customer_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../widgets/app_drawer.dart';
import '../widgets/placeholder_notice_banner.dart';
import 'customer_detail_screen.dart';

/// Halaman Manajemen Pelanggan (Owner & Admin).
/// Menampilkan pelanggan dari data transaksi nyata dengan pencarian dan jumlah transaksi.
class CustomerListScreen extends StatefulWidget {
  final AuthUser currentUser;
  final AuthService authService;
  final CustomerService customerService;

  const CustomerListScreen({
    super.key,
    required this.currentUser,
    required this.authService,
    required this.customerService,
  });

  @override
  State<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends State<CustomerListScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  List<CustomerWithStats> _all = [];
  List<CustomerWithStats> _filtered = [];
  String _searchQuery = '';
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

  Future<void> _loadData({bool showLoading = true}) async {
    setState(() {
      if (showLoading) _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await widget.customerService.getCustomerSummaries();
      if (!mounted) return;
      setState(() {
        _all = data;
        _applyFilter();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat data pelanggan: $e';
        _isLoading = false;
      });
    }
  }

  void _applyFilter() {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) {
      _filtered = List<CustomerWithStats>.from(_all);
      return;
    }
    _filtered = _all.where((item) {
      final name = item.customer.name.toLowerCase();
      final phone = item.customer.whatsappNumber.toLowerCase();
      return name.contains(query) || phone.contains(query);
    }).toList();
  }

  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value;
      _applyFilter();
    });
  }

  void _resetSearch() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _applyFilter();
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

  void _handleDrawerMenu(AppMenuItem menu) {
    Navigator.of(context).pop();

    if (!widget.currentUser.role.canAccess(menu.id)) {
      _showSnackBar(
        'Akses ditolak: menu ${menu.title} hanya tersedia untuk Owner.',
      );
      return;
    }

    if (menu.id == AppMenuId.customers) {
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

  Future<void> _openDetail(CustomerWithStats item) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CustomerDetailScreen(
          currentUser: widget.currentUser,
          authService: widget.authService,
          customer: item.customer,
          customerService: widget.customerService,
        ),
      ),
    );
    if (mounted) {
      await _loadData(showLoading: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: AppDrawer(
        currentUser: widget.currentUser,
        selectedMenu: AppMenuId.customers,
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
            key: const Key('customers_menu_button'),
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
              const Text('Pelanggan', style: AppStyles.headlineLarge),
              Text(
                '${_all.length} pelanggan tercatat dari transaksi',
                style: AppStyles.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('customers_back_dashboard_button'),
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
        key: ValueKey('customers_loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.coralRed),
            SizedBox(height: 12),
            Text('Memuat data pelanggan...', style: AppStyles.bodySmall),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        key: const ValueKey('customers_error'),
        child: Padding(
          padding: EdgeInsets.all(padding),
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
                  key: const Key('customers_retry_button'),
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
      child: ListView(
        key: const ValueKey('customers_content'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(padding, 14, padding, 96),
        children: [
          if (widget.customerService.isLocalStorage) ...[
            const PlaceholderNoticeBanner(
              title: 'Data Simulasi Lokal',
              message: 'Pelanggan diturunkan dari booking dan order pada penyimpanan lokal sementara, bukan data pelanggan palsu.',
            ),
            const SizedBox(height: 14),
          ],
          _buildSearchBar(),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  'Menampilkan ${_filtered.length} dari ${_all.length} pelanggan',
                  style: AppStyles.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (_searchQuery.isNotEmpty)
                TextButton.icon(
                  key: const Key('customers_reset_search_button'),
                  onPressed: _resetSearch,
                  icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                  label: const Text('Reset'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.coralRedDark,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_filtered.isEmpty)
            _buildEmptyState()
          else
            ..._filtered.map(_buildCustomerCard),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppStyles.cardDecoration(),
      child: TextField(
        key: const Key('customer_search_field'),
        controller: _searchController,
        onChanged: _onSearchChanged,
        decoration: AppStyles.inputDecoration(
          label: 'Cari pelanggan',
          hint: 'Nama atau nomor WhatsApp',
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.brownMuted,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  tooltip: 'Hapus pencarian',
                  onPressed: _resetSearch,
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

  Widget _buildCustomerCard(CustomerWithStats item) {
    final customer = item.customer;
    final initial = customer.name.trim().isNotEmpty
        ? customer.name.trim()[0].toUpperCase()
        : '?';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.pureWhite,
        borderRadius: BorderRadius.circular(AppStyles.cardRadius),
        child: InkWell(
          key: Key('customer_card_${customer.id}'),
          borderRadius: BorderRadius.circular(AppStyles.cardRadius),
          onTap: () => _openDetail(item),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: AppStyles.cardDecoration(),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: AppColors.peachLight,
                  child: Text(
                    initial,
                    style: AppStyles.titleMedium.copyWith(
                      color: AppColors.coralRedDark,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        customer.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppStyles.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        customer.whatsappNumber,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppStyles.bodySmall,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${item.bookingCount} booking • ${item.orderCount} pesanan'
                        '${item.paidOrderCount > 0 ? ' • ${item.paidOrderCount} lunas' : ''}',
                        style: AppStyles.labelBadge.copyWith(
                          color: AppColors.coralRedDark,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.brownMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    final isSearching = _searchQuery.trim().isNotEmpty;
    return Container(
      key: const Key('customers_empty_state'),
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
              isSearching
                  ? Icons.search_off_rounded
                  : Icons.people_outline_rounded,
              size: 28,
              color: AppColors.coralRedDark,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isSearching ? 'Pelanggan tidak ditemukan' : 'Belum ada pelanggan',
            style: AppStyles.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            isSearching
                ? 'Tidak ada pelanggan yang cocok dengan kata kunci pencarian.'
                : 'Pelanggan akan muncul dari data booking dan order yang sudah ada.',
            textAlign: TextAlign.center,
            style: AppStyles.bodySmall,
          ),
          if (isSearching) ...[
            const SizedBox(height: 16),
            OutlinedButton.icon(
              key: const Key('customers_empty_reset_button'),
              onPressed: _resetSearch,
              icon: const Icon(Icons.filter_alt_off_outlined),
              label: const Text('Reset Pencarian'),
            ),
          ],
        ],
      ),
    );
  }
}
