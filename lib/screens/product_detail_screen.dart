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

/// Halaman detail informasi lengkap satu produk thrift beserta aksi Edit,
/// Arsipkan Produk, Aktifkan Kembali, dan Hapus Permanen sesuai hak akses role.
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
  ProductLifecycleInfo? _lifecycleInfo;
  bool _isLoadingLifecycle = true;
  String? _lifecycleError;
  bool _hasChanges = false;
  bool _isProcessing = false;

  @override
  void initState() {
    super.initState();
    _product = widget.product;
    _loadLifecycleInfo();
  }

  Future<void> _loadLifecycleInfo() async {
    setState(() {
      _isLoadingLifecycle = true;
      _lifecycleError = null;
    });

    try {
      final info = await widget.productService.getProductLifecycleInfo(
        _product.id,
        actorRole: widget.currentUser.role,
      );
      if (!mounted) return;
      setState(() {
        _lifecycleInfo = info;
        _isLoadingLifecycle = false;
      });
    } on ProductException catch (e) {
      if (!mounted) return;
      setState(() {
        _lifecycleError = e.message;
        _isLoadingLifecycle = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _lifecycleError = 'Gagal memeriksa status relasi produk.';
        _isLoadingLifecycle = false;
      });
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

  Future<void> _handleEdit() async {
    if (_product.isArchived) {
      _showSnackBar(
        'Produk arsip tidak dapat diedit. Pulihkan produk terlebih dahulu.',
      );
      return;
    }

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
      await _loadLifecycleInfo();
      if (!mounted) return;
      _showSnackBar('Produk "${updated.productName}" berhasil diperbarui.');
    }
  }

  Future<void> _handleDelete() async {
    if (!widget.currentUser.role.canDeleteProduct) {
      _showSnackBar(
        'Akses ditolak: hanya Owner atau Admin aktif yang dapat menghapus produk.',
      );
      return;
    }

    final info = _lifecycleInfo;
    if (info != null && !info.canDelete) {
      if (info.canArchive) {
        await _showDeleteBlockedSuggestArchiveDialog(info);
      } else {
        _showSnackBar(
          info.deleteBlockReason ?? 'Produk tidak dapat dihapus permanen.',
        );
      }
      return;
    }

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
            "Apakah Anda yakin ingin menghapus produk '${_product.productName}' "
            '(${_product.productCode})?',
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
              child: const Text('Hapus Permanen'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      await widget.productService.deleteProduct(
        _product.id,
        actorRole: widget.currentUser.role,
      );
      if (!mounted) return;
      _showSnackBar('Produk "${_product.productName}" berhasil dihapus.');
      Navigator.of(context).pop(true);
    } on ProductException catch (e) {
      if (!mounted) return;
      await _loadLifecycleInfo();
      if (!mounted) return;
      _showSnackBar(e.message);
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Gagal menghapus produk.');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _showDeleteBlockedSuggestArchiveDialog(
    ProductLifecycleInfo info,
  ) async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final shouldArchive = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.offWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Tidak Dapat Dihapus Permanen',
            style: AppStyles.titleLarge,
          ),
          content: Text(
            info.deleteBlockReason ??
                'Produk sudah memiliki riwayat booking atau transaksi sehingga '
                    'tidak dapat dihapus permanen. Anda dapat mengarsipkan produk '
                    'tanpa menghapus riwayat transaksinya.',
            style: AppStyles.bodyMedium,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Batal',
                style: TextStyle(color: AppColors.brownMuted),
              ),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: AppStyles.primaryButtonStyle(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              child: const Text('Arsipkan Produk'),
            ),
          ],
        );
      },
    );

    if (shouldArchive == true && mounted) {
      await _handleArchive();
    }
  }

  Future<void> _handleArchive() async {
    final info = _lifecycleInfo;
    if (info != null && !info.canArchive) {
      _showSnackBar(
        info.archiveBlockReason ?? 'Produk tidak dapat diarsipkan.',
      );
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.offWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Arsipkan Produk?', style: AppStyles.titleLarge),
          content: Text(
            "Apakah Anda yakin ingin mengarsipkan produk '${_product.productName}' "
            '(${_product.productCode})? Produk tidak akan ditampilkan dalam daftar '
            'produk aktif, tetapi riwayat transaksinya tetap tersimpan.',
            style: AppStyles.bodyMedium,
          ),
          actions: [
            TextButton(
              key: const Key('confirm_archive_cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Batal',
                style: TextStyle(color: AppColors.brownMuted),
              ),
            ),
            ElevatedButton(
              key: const Key('confirm_archive_accept'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: AppStyles.primaryButtonStyle(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              child: const Text('Arsipkan Produk'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      final archived = await widget.productService.archiveProduct(
        _product.id,
        actorRole: widget.currentUser.role,
      );
      if (!mounted) return;
      _hasChanges = true;
      _showSnackBar('Produk "${archived.productName}" berhasil diarsipkan.');
      // Admin tidak melihat daftar arsip, sehingga kembali ke daftar aktif.
      if (!widget.currentUser.role.canViewArchivedProducts) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        _product = archived;
      });
      await _loadLifecycleInfo();
    } on ProductException catch (e) {
      if (!mounted) return;
      await _loadLifecycleInfo();
      if (!mounted) return;
      _showSnackBar(e.message);
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Gagal mengarsipkan produk.');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _handleRestore() async {
    if (!widget.currentUser.role.canRestoreProduct) {
      _showSnackBar(
        'Akses ditolak: hanya Owner atau Admin aktif yang dapat mengaktifkan kembali produk arsip.',
      );
      return;
    }

    final info = _lifecycleInfo;
    if (info != null && !info.canRestore) {
      _showSnackBar(
        info.restoreBlockReason ?? 'Produk tidak dapat diaktifkan kembali.',
      );
      return;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.offWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Aktifkan Kembali Produk?',
            style: AppStyles.titleLarge,
          ),
          content: Text(
            "Apakah Anda yakin ingin mengaktifkan kembali produk '${_product.productName}' "
            '(${_product.productCode})? Produk akan kembali ditampilkan dalam daftar '
            'produk aktif sesuai status stoknya (${_product.status.label}).',
            style: AppStyles.bodyMedium,
          ),
          actions: [
            TextButton(
              key: const Key('confirm_restore_cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Batal',
                style: TextStyle(color: AppColors.brownMuted),
              ),
            ),
            ElevatedButton(
              key: const Key('confirm_restore_accept'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: AppStyles.primaryButtonStyle(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              child: const Text('Aktifkan Kembali'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      final restored = await widget.productService.restoreProduct(
        _product.id,
        actorRole: widget.currentUser.role,
      );
      if (!mounted) return;
      setState(() {
        _product = restored;
        _hasChanges = true;
      });
      await _loadLifecycleInfo();
      if (!mounted) return;
      _showSnackBar(
        'Produk "${restored.productName}" berhasil diaktifkan kembali.',
      );
    } on ProductException catch (e) {
      if (!mounted) return;
      await _loadLifecycleInfo();
      if (!mounted) return;
      _showSnackBar(e.message);
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Gagal mengaktifkan kembali produk.');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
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
                        if (_product.isArchived) ...[
                          const SizedBox(height: 12),
                          _buildNoticeBanner(
                            key: const Key('detail_archived_banner'),
                            icon: Icons.archive_outlined,
                            title: 'Produk Diarsipkan',
                            message: _product.archivedAt != null
                                ? 'Diarsipkan pada ${_formatDate(_product.archivedAt!)}. '
                                      'Produk tidak tampil di katalog aktif dan tidak dapat '
                                      'dibooking, tetapi riwayat transaksi tetap tersimpan.'
                                : 'Produk tidak tampil di katalog aktif dan tidak dapat '
                                      'dibooking, tetapi riwayat transaksi tetap tersimpan.',
                          ),
                        ],
                        const SizedBox(height: 16),
                        _buildSpecificationCard(),
                        const SizedBox(height: 16),
                        _buildDescriptionCard(),
                        if (_lifecycleNoticeWidget() != null) ...[
                          const SizedBox(height: 16),
                          _lifecycleNoticeWidget()!,
                        ],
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
              if (_product.isArchived) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.offWhite,
                    borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
                    border: Border.all(color: AppColors.warmBorder),
                  ),
                  child: Text(
                    'Diarsipkan',
                    style: AppStyles.labelBadge.copyWith(
                      color: AppColors.brownMuted,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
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
          _buildInfoRow(
            'Tanggal Input',
            _formatDate(_product.createdAt),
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
          SizedBox(width: 132, child: Text(label, style: AppStyles.bodySmall)),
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

  Widget _buildNoticeBanner({
    Key? key,
    required IconData icon,
    required String title,
    required String message,
  }) {
    return Container(
      key: key,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.peach),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.coralRedDark),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppStyles.titleMedium.copyWith(fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(message, style: AppStyles.bodySmall),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget? _lifecycleNoticeWidget() {
    if (_isLoadingLifecycle) return null;
    if (_lifecycleError != null) {
      return _buildNoticeBanner(
        key: const Key('detail_lifecycle_error_banner'),
        icon: Icons.info_outline_rounded,
        title: 'Status Relasi Belum Terverifikasi',
        message: _lifecycleError!,
      );
    }

    final info = _lifecycleInfo;
    if (info == null) return null;

    final role = widget.currentUser.role;
    if (_product.isArchived) {
      if (role.canRestoreProduct &&
          !info.canRestore &&
          info.restoreBlockReason != null) {
        return _buildNoticeBanner(
          key: const Key('detail_restore_blocked_banner'),
          icon: Icons.lock_outline_rounded,
          title: 'Tidak Dapat Diaktifkan Kembali',
          message: info.restoreBlockReason!,
        );
      }
      return null;
    }

    if (!info.canArchive && info.archiveBlockReason != null) {
      return _buildNoticeBanner(
        key: const Key('detail_archive_blocked_banner'),
        icon: Icons.bookmark_added_outlined,
        title: 'Produk Sedang Terikat Transaksi Aktif',
        message: info.archiveBlockReason!,
      );
    }

    if (role.canDeleteProduct &&
        !info.canDelete &&
        info.deleteBlockReason != null) {
      return _buildNoticeBanner(
        key: const Key('detail_delete_blocked_banner'),
        icon: Icons.history_rounded,
        title: 'Hapus Permanen Dinonaktifkan',
        message: info.deleteBlockReason!,
      );
    }

    return null;
  }

  Widget _buildActionButtons() {
    final role = widget.currentUser.role;
    final info = _lifecycleInfo;
    final canDelete =
        role.canDeleteProduct && (info == null ? false : info.canDelete);
    final canArchive =
        role.canArchiveProduct &&
        !_product.isArchived &&
        (info == null ? false : info.canArchive);
    final canRestore =
        role.canRestoreProduct &&
        _product.isArchived &&
        (info == null ? false : info.canRestore);

    final editButton = Expanded(
      child: ElevatedButton.icon(
        key: const Key('detail_edit_button'),
        onPressed: (_isProcessing || _product.isArchived) ? null : _handleEdit,
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Edit'),
        style: AppStyles.primaryButtonStyle(),
      ),
    );

    final busyIcon = const SizedBox(
      width: 16,
      height: 16,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        color: AppColors.coralRedDark,
      ),
    );

    final dangerStyle = AppStyles.secondaryButtonStyle().copyWith(
      foregroundColor: const WidgetStatePropertyAll(AppColors.coralRedDark),
      side: const WidgetStatePropertyAll(
        BorderSide(color: AppColors.coralRed, width: 1.2),
      ),
    );

    if (_product.isArchived) {
      final buttons = <Widget>[];
      if (role.canRestoreProduct) {
        buttons.add(
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('detail_restore_button'),
              onPressed: (_isProcessing || !canRestore) ? null : _handleRestore,
              icon: _isProcessing
                  ? busyIcon
                  : const Icon(Icons.unarchive_outlined),
              label: const Text('Aktifkan Kembali'),
              style: AppStyles.secondaryButtonStyle(),
            ),
          ),
        );
        buttons.add(const SizedBox(width: 12));
      }
      buttons.add(editButton);

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: buttons),
          if (canDelete) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('detail_delete_button'),
              onPressed: _isProcessing ? null : _handleDelete,
              icon: _isProcessing
                  ? busyIcon
                  : const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.coralRedDark,
                    ),
              label: const Text('Hapus Permanen'),
              style: dangerStyle,
            ),
          ],
        ],
      );
    }

    // Produk aktif (belum diarsipkan)
    if (role.canDeleteProduct && canDelete) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('detail_delete_button'),
                  onPressed: _isProcessing ? null : _handleDelete,
                  icon: _isProcessing
                      ? busyIcon
                      : const Icon(
                          Icons.delete_outline_rounded,
                          color: AppColors.coralRedDark,
                        ),
                  label: const Text('Hapus Permanen'),
                  style: dangerStyle,
                ),
              ),
              const SizedBox(width: 12),
              editButton,
            ],
          ),
          if (canArchive) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('detail_archive_button'),
              onPressed: _isProcessing ? null : _handleArchive,
              icon: const Icon(Icons.archive_outlined),
              label: const Text('Arsipkan Produk'),
              style: AppStyles.secondaryButtonStyle(),
            ),
          ],
        ],
      );
    }

    if (canArchive) {
      return Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('detail_archive_button'),
              onPressed: _isProcessing ? null : _handleArchive,
              icon: _isProcessing
                  ? busyIcon
                  : const Icon(Icons.archive_outlined),
              label: const Text('Arsipkan Produk'),
              style: AppStyles.secondaryButtonStyle(),
            ),
          ),
          const SizedBox(width: 12),
          editButton,
        ],
      );
    }

    return Row(children: [editButton]);
  }
}
