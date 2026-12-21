import 'package:flutter/material.dart';

import '../models/product.dart';
import '../models/user_role.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../widgets/app_drawer.dart';
import '../widgets/placeholder_notice_banner.dart';
import '../widgets/product_card.dart';
import 'product_detail_screen.dart';
import 'product_form_screen.dart';

/// Halaman daftar dan pengelolaan produk Thriftivy (penyimpanan lokal sementara).
class ProductListScreen extends StatefulWidget {
  final AuthUser currentUser;
  final AuthService authService;
  final ProductService productService;
  final Future<String?> Function()? onPickGalleryImage;

  const ProductListScreen({
    super.key,
    required this.currentUser,
    required this.authService,
    required this.productService,
    this.onPickGalleryImage,
  });

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  List<Product> _allProducts = [];
  List<Product> _filteredProducts = [];

  String _searchQuery = '';
  String? _selectedCategory;
  String? _selectedBrand;
  ProductStatus? _selectedStatus;
  bool _showArchived = false;

  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _canViewArchived => widget.currentUser.role.canViewArchivedProducts;

  List<Product> get _activeProducts =>
      _allProducts.where((p) => !p.isArchived).toList();

  List<Product> get _archivedProducts =>
      _allProducts.where((p) => p.isArchived).toList();

  List<Product> get _tabScopedProducts =>
      (_canViewArchived && _showArchived) ? _archivedProducts : _activeProducts;

  bool get _hasActiveFilter =>
      _searchQuery.trim().isNotEmpty ||
      _selectedCategory != null ||
      _selectedBrand != null ||
      _selectedStatus != null;

  List<String> get _availableBrands {
    final brands = <String>{
      for (final brand in Brand.defaults) brand.name,
      for (final product in _tabScopedProducts)
        if (product.brand.trim().isNotEmpty) product.brand.trim(),
    };
    return brands.toList()..sort();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final products = await widget.productService.getProducts();
      if (!mounted) return;
      setState(() {
        _allProducts = products;
        if (!_canViewArchived) {
          _showArchived = false;
        }
        _applyFilters();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat daftar produk: $e';
        _isLoading = false;
      });
    }
  }

  void _applyFilters() {
    _filteredProducts = widget.productService.filterProducts(
      products: _allProducts,
      query: _searchQuery,
      category: _selectedCategory,
      brand: _selectedBrand,
      status: _selectedStatus,
      isArchived: _canViewArchived ? _showArchived : false,
    );
  }

  void _resetFilters() {
    setState(() {
      _searchController.clear();
      _searchQuery = '';
      _selectedCategory = null;
      _selectedBrand = null;
      _selectedStatus = null;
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

  Future<void> _openAddProductForm() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final result = await Navigator.of(context).push<Product>(
      MaterialPageRoute<Product>(
        builder: (_) => ProductFormScreen(
          currentUser: widget.currentUser,
          productService: widget.productService,
          onPickGalleryImage: widget.onPickGalleryImage,
        ),
      ),
    );

    if (result != null && mounted) {
      await _loadProducts();
      if (!mounted) return;
      _showSnackBar('Produk "${result.productName}" berhasil ditambahkan.');
    }
  }

  Future<void> _openProductDetail(Product product) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProductDetailScreen(
          currentUser: widget.currentUser,
          product: product,
          productService: widget.productService,
          onPickGalleryImage: widget.onPickGalleryImage,
        ),
      ),
    );

    if (changed == true && mounted) {
      await _loadProducts();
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

    if (menu.id == AppMenuId.products) {
      return;
    }

    if (menu.id == AppMenuId.dashboard) {
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.dashboard,
        arguments: widget.currentUser,
      );
      return;
    }

    if (menu.id == AppMenuId.bookings) {
      Navigator.of(
        context,
      ).pushReplacementNamed(AppRoutes.bookings, arguments: widget.currentUser);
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
    final counts = widget.productService.calculateCounts(_activeProducts);

    return Scaffold(
      key: _scaffoldKey,
      drawer: AppDrawer(
        currentUser: widget.currentUser,
        selectedMenu: AppMenuId.products,
        onSelectMenu: _handleDrawerMenu,
        onLogout: _handleLogout,
        isSimulationMode: widget.authService.isSimulationMode,
      ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add_product_fab'),
        onPressed: _openAddProductForm,
        backgroundColor: AppColors.coralRed,
        foregroundColor: AppColors.pureWhite,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Tambah Produk'),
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
                      child: _buildHeader(counts),
                    ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: _buildBodyContent(
                          horizontalPadding: horizontalPadding,
                          isWide: isWide,
                          counts: counts,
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

  Widget _buildHeader(ProductSummaryCounts counts) {
    return Row(
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.warmBorder),
          ),
          child: IconButton(
            key: const Key('products_menu_button'),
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
              const Text('Produk & Stok', style: AppStyles.headlineLarge),
              Text(
                widget.productService.isLocalStorage
                    ? '${counts.total} produk aktif (simulasi lokal)'
                    : '${counts.total} produk aktif',
                style: AppStyles.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('products_back_dashboard_button'),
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
    required ProductSummaryCounts counts,
  }) {
    if (_isLoading) {
      return const Center(
        key: ValueKey('products_loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.coralRed),
            SizedBox(height: 12),
            Text('Memuat daftar produk...', style: AppStyles.bodySmall),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        key: const ValueKey('products_error'),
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
                  onPressed: _loadProducts,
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
      onRefresh: _loadProducts,
      child: CustomScrollView(
        key: const ValueKey('products_content'),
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
                  if (widget.productService.isLocalStorage) ...[
                    const PlaceholderNoticeBanner(
                      title: 'Penyimpanan Lokal Sementara',
                      message: 'Data produk disimpan sementara di perangkat (belum terhubung ke REST API atau database PostgreSQL).',
                    ),
                    const SizedBox(height: 14),
                  ],
                  _buildSummaryRow(counts, isWide: isWide),
                  if (_canViewArchived) ...[
                    const SizedBox(height: 12),
                    _buildArchiveFilterChips(),
                  ],
                  const SizedBox(height: 14),
                  _buildSearchAndFilters(isWide: isWide),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _showArchived && _canViewArchived
                              ? 'Menampilkan ${_filteredProducts.length} dari ${_archivedProducts.length} produk diarsipkan'
                              : 'Menampilkan ${_filteredProducts.length} dari ${_activeProducts.length} produk',
                          style: AppStyles.bodySmall.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_hasActiveFilter) ...[
                        const SizedBox(width: 8),
                        TextButton.icon(
                          key: const Key('reset_filter_button'),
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
          if (_filteredProducts.isEmpty)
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
                itemCount: _filteredProducts.length,
                itemBuilder: (context, index) {
                  final product = _filteredProducts[index];
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: ProductCard(
                      product: product,
                      showPurchaseInfo:
                          widget.currentUser.role.canViewPurchasePrice,
                      onTap: () => _openProductDetail(product),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(ProductSummaryCounts counts, {required bool isWide}) {
    final items = [
      _SummaryChipData(
        label: 'Total Produk',
        value: counts.total,
        bgColor: AppColors.cream,
        textColor: AppColors.darkBrown,
      ),
      _SummaryChipData(
        label: 'Available',
        value: counts.available,
        bgColor: AppColors.statusAvailableBg,
        textColor: AppColors.statusAvailable,
      ),
      _SummaryChipData(
        label: 'Booked',
        value: counts.booked,
        bgColor: AppColors.statusBookedBg,
        textColor: AppColors.statusBooked,
      ),
      _SummaryChipData(
        label: 'Sold',
        value: counts.sold,
        bgColor: AppColors.statusSoldBg,
        textColor: AppColors.statusSold,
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
      ],
    );
  }

  Widget _buildSummaryMiniCard(_SummaryChipData data) {
    return Container(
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

  Widget _buildSearchAndFilters({required bool isWide}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('product_search_field'),
            controller: _searchController,
            onChanged: (value) {
              setState(() {
                _searchQuery = value;
                _applyFilters();
              });
            },
            decoration: AppStyles.inputDecoration(
              label: 'Cari produk',
              hint: 'Cari nama atau kode produk (mis. TF-BJ-001)',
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
          const SizedBox(height: 12),
          if (isWide)
            Row(
              children: [
                Expanded(child: _buildCategoryDropdown()),
                const SizedBox(width: 10),
                Expanded(child: _buildBrandDropdown()),
                const SizedBox(width: 10),
                Expanded(child: _buildStatusDropdown()),
              ],
            )
          else
            Column(
              children: [
                Row(
                  children: [
                    Expanded(child: _buildCategoryDropdown()),
                    const SizedBox(width: 10),
                    Expanded(child: _buildBrandDropdown()),
                  ],
                ),
                const SizedBox(height: 10),
                _buildStatusDropdown(),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildCategoryDropdown() {
    return DropdownButtonFormField<String?>(
      key: const Key('filter_category_dropdown'),
      initialValue: _selectedCategory,
      isExpanded: true,
      decoration: AppStyles.inputDecoration(label: 'Kategori'),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Semua Kategori'),
        ),
        ...Category.defaults.map(
          (cat) =>
              DropdownMenuItem<String?>(value: cat.name, child: Text(cat.name)),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _selectedCategory = value;
          _applyFilters();
        });
      },
    );
  }

  Widget _buildBrandDropdown() {
    return DropdownButtonFormField<String?>(
      key: const Key('filter_brand_dropdown'),
      initialValue: _selectedBrand,
      isExpanded: true,
      decoration: AppStyles.inputDecoration(label: 'Brand'),
      items: [
        const DropdownMenuItem<String?>(
          value: null,
          child: Text('Semua Brand'),
        ),
        ..._availableBrands.map(
          (brand) =>
              DropdownMenuItem<String?>(value: brand, child: Text(brand)),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _selectedBrand = value;
          _applyFilters();
        });
      },
    );
  }

  Widget _buildStatusDropdown() {
    return DropdownButtonFormField<ProductStatus?>(
      key: const Key('filter_status_dropdown'),
      initialValue: _selectedStatus,
      isExpanded: true,
      decoration: AppStyles.inputDecoration(label: 'Status'),
      items: [
        const DropdownMenuItem<ProductStatus?>(
          value: null,
          child: Text('Semua Status'),
        ),
        ...ProductStatus.values.map(
          (status) => DropdownMenuItem<ProductStatus?>(
            value: status,
            child: Text(status.label),
          ),
        ),
      ],
      onChanged: (value) {
        setState(() {
          _selectedStatus = value;
          _applyFilters();
        });
      },
    );
  }

  Widget _buildArchiveFilterChips() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ChoiceChip(
          key: const Key('product_tab_active'),
          selected: !_showArchived,
          showCheckmark: false,
          selectedColor: AppColors.coralRed,
          backgroundColor: AppColors.pureWhite,
          side: BorderSide(
            color: !_showArchived ? AppColors.coralRed : AppColors.warmBorder,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
          ),
          label: Text(
            'Aktif (${_activeProducts.length})',
            style: AppStyles.labelBadge.copyWith(
              fontSize: 12,
              color: !_showArchived ? AppColors.pureWhite : AppColors.darkBrown,
            ),
          ),
          onSelected: (_) {
            if (!_showArchived) return;
            setState(() {
              _showArchived = false;
              _applyFilters();
            });
          },
        ),
        ChoiceChip(
          key: const Key('product_tab_archived'),
          selected: _showArchived,
          showCheckmark: false,
          selectedColor: AppColors.darkBrown,
          backgroundColor: AppColors.pureWhite,
          side: BorderSide(
            color: _showArchived ? AppColors.darkBrown : AppColors.warmBorder,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
          ),
          label: Text(
            'Diarsipkan (${_archivedProducts.length})',
            style: AppStyles.labelBadge.copyWith(
              fontSize: 12,
              color: _showArchived ? AppColors.pureWhite : AppColors.darkBrown,
            ),
          ),
          onSelected: (_) {
            if (_showArchived) return;
            setState(() {
              _showArchived = true;
              _applyFilters();
            });
          },
        ),
      ],
    );
  }

  Widget _buildEmptyState() {
    final isFiltering = _hasActiveFilter;
    final isArchivedTab = _canViewArchived && _showArchived;
    return Container(
      key: const Key('products_empty_state'),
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
                  : (isArchivedTab
                        ? Icons.archive_outlined
                        : Icons.inventory_2_outlined),
              size: 28,
              color: AppColors.coralRedDark,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            isFiltering
                ? 'Produk tidak ditemukan'
                : (isArchivedTab
                      ? 'Belum ada produk yang diarsipkan'
                      : 'Belum ada data produk'),
            style: AppStyles.titleMedium,
          ),
          const SizedBox(height: 6),
          Text(
            isFiltering
                ? 'Coba ubah kata kunci pencarian atau reset filter yang aktif.'
                : (isArchivedTab
                      ? 'Produk yang diarsipkan akan tampil di sini tanpa menghapus riwayat transaksi.'
                      : 'Tambahkan produk thrift pertama menggunakan tombol di bawah.'),
            textAlign: TextAlign.center,
            style: AppStyles.bodySmall,
          ),
          const SizedBox(height: 16),
          if (isFiltering)
            OutlinedButton.icon(
              onPressed: _resetFilters,
              icon: const Icon(Icons.filter_alt_off_outlined),
              label: const Text('Reset Filter'),
            )
          else if (!isArchivedTab)
            ElevatedButton.icon(
              onPressed: _openAddProductForm,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah Produk'),
            ),
        ],
      ),
    );
  }
}

class _SummaryChipData {
  final String label;
  final int value;
  final Color bgColor;
  final Color textColor;

  const _SummaryChipData({
    required this.label,
    required this.value,
    required this.bgColor,
    required this.textColor,
  });
}
