import 'package:flutter/material.dart';
import '../models/product.dart';
import '../models/user_role.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../utils/currency_formatter.dart';
import '../widgets/product_image_view.dart';
import '../widgets/product_status_badge.dart';
import 'product_form_screen.dart';

/// Halaman detail informasi lengkap satu produk thrift beserta aksi Edit & Hapus.
/// Informasi harga modal dan keuntungan dibatasi hanya untuk [UserRole.owner].
class ProductDetailScreen extends StatefulWidget {
  final AuthUser currentUser;
  final Product product;
  final ProductService productService;
  final Future<String?> Function()? onPickGalleryImage;

  const ProductDetailScreen({
    super.key,
    required this.currentUser,
    required this.product,
    required this.productService,
    this.onPickGalleryImage,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  late Product _product;
  bool _hasChanges = false;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _product = widget.product;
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

  Future<void> _handleEdit() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final updated = await Navigator.of(context).push<Product>(
      MaterialPageRoute<Product>(
        builder: (_) => ProductFormScreen(
          currentUser: widget.currentUser,
          productService: widget.productService,
          existingProduct: _product,
          onPickGalleryImage: widget.onPickGalleryImage,
        ),
      ),
    );

    if (updated != null && mounted) {
      setState(() {
        _product = updated;
        _hasChanges = true;
      });
      _showSnackBar('Produk "${updated.productName}" berhasil diperbarui.');
    }
  }

  Future<void> _handleDelete() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.offWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Hapus Produk?', style: AppStyles.titleLarge),
          content: Text(
            'Apakah Anda yakin ingin menghapus "${_product.productName}" '
            '(${_product.productCode}) dari daftar produk lokal?',
            style: AppStyles.bodyMedium,
          ),
          actions: [
            TextButton(
              key: const Key('confirm_delete_cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Batal',
                style: TextStyle(color: AppColors.brownMuted),
              ),
            ),
            ElevatedButton(
              key: const Key('confirm_delete_accept'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: AppStyles.primaryButtonStyle(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              child: const Text('Hapus'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isDeleting = true;
    });

    try {
      await widget.productService.deleteProduct(_product.id);
      if (!mounted) return;
      _showSnackBar('Produk "${_product.productName}" berhasil dihapus.');
      Navigator.of(context).pop(true);
    } on ProductException catch (e) {
      if (!mounted) return;
      _showSnackBar(e.message);
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Gagal menghapus produk.');
    } finally {
      if (mounted) {
        setState(() {
          _isDeleting = false;
        });
      }
    }
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/$year • $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.of(context).pop(_hasChanges);
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Detail Produk'),
          leading: IconButton(
            tooltip: 'Kembali',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).pop(_hasChanges),
          ),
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
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding,
                      vertical: 16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildHeroCard(),
                        const SizedBox(height: 16),
                        _buildSpecificationCard(),
                        const SizedBox(height: 16),
                        _buildDescriptionCard(),
                        const SizedBox(height: 20),
                        _buildActionButtons(),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeroCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.highlightCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProductImageView(
            imagePath: _product.imagePath,
            categoryLabel: _product.category,
            width: double.infinity,
            height: 190,
            borderRadius: 16,
            placeholderIconSize: 46,
            showPlaceholderLabel: true,
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Text(
                  _product.productCode,
                  style: AppStyles.labelBadge.copyWith(
                    color: AppColors.coralRedDark,
                    fontSize: 12,
                  ),
                ),
              ),
              ProductStatusBadge(status: _product.status),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _product.productName,
            style: AppStyles.headlineLarge.copyWith(fontSize: 22),
          ),
          const SizedBox(height: 8),
          Text(
            CurrencyFormatter.formatRupiah(_product.sellingPrice),
            style: AppStyles.titleLarge.copyWith(
              fontSize: 22,
              color: AppColors.coralRedDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpecificationCard() {
    final canViewPurchasePrice = widget.currentUser.role.canViewPurchasePrice;
    final canViewProfit = widget.currentUser.role.canViewProfit;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Informasi Produk', style: AppStyles.titleLarge),
          const SizedBox(height: 12),
          _buildInfoRow('Brand', _product.brand),
          _buildInfoRow('Kategori', _product.category),
          _buildInfoRow('Ukuran', _product.size),
          _buildInfoRow('Warna', _product.color),
          _buildInfoRow('Kondisi', _product.condition),
          if (canViewPurchasePrice)
            _buildInfoRow(
              'Harga Modal',
              CurrencyFormatter.formatRupiah(_product.purchasePrice),
            ),
          _buildInfoRow(
            'Harga Jual',
            CurrencyFormatter.formatRupiah(_product.sellingPrice),
          ),
          if (canViewProfit)
            _buildInfoRow(
              'Estimasi Keuntungan',
              CurrencyFormatter.formatRupiah(_product.profitMargin),
              valueColor: _product.profitMargin >= 0
                  ? AppColors.statusAvailable
                  : AppColors.coralRedDark,
            ),
          _buildInfoRow('Tanggal Input', _formatDate(_product.createdAt)),
          _buildInfoRow(
            'Penyimpanan',
            widget.productService.isLocalStorage
                ? 'Lokal Sementara'
                : 'Server',
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(
    String label,
    String value, {
    bool isLast = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 132,
            child: Text(label, style: AppStyles.bodySmall),
          ),
          Expanded(
            child: Text(
              value,
              style: AppStyles.bodyMedium.copyWith(
                fontWeight: FontWeight.w600,
                color: valueColor ?? AppColors.darkBrown,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDescriptionCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Deskripsi Produk', style: AppStyles.titleLarge),
          const SizedBox(height: 8),
          Text(_product.description, style: AppStyles.bodyMedium),
        ],
      ),
    );
  }

  Widget _buildActionButtons() {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('detail_delete_button'),
            onPressed: _isDeleting ? null : _handleDelete,
            icon: _isDeleting
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.coralRedDark,
                    ),
                  )
                : const Icon(
                    Icons.delete_outline_rounded,
                    color: AppColors.coralRedDark,
                  ),
            label: const Text('Hapus'),
            style: AppStyles.secondaryButtonStyle().copyWith(
              foregroundColor: const WidgetStatePropertyAll(
                AppColors.coralRedDark,
              ),
              side: const WidgetStatePropertyAll(
                BorderSide(color: AppColors.coralRed, width: 1.2),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton.icon(
            key: const Key('detail_edit_button'),
            onPressed: _isDeleting ? null : _handleEdit,
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Edit'),
            style: AppStyles.primaryButtonStyle(),
          ),
        ),
      ],
    );
  }
}
