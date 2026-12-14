import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/user_role.dart';
import '../services/booking_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../widgets/booking_status_badge.dart';
import '../widgets/product_image_view.dart';
import 'order_detail_screen.dart';

/// Halaman detail satu data booking beserta informasi produk dan pelanggan.
/// Menyediakan pembatalan booking sesuai aturan status pada [BookingService]
/// serta konversi booking valid menjadi Order melalui [OrderService].
class BookingDetailScreen extends StatefulWidget {
  final AuthUser currentUser;
  final Booking booking;
  final Product? product;
  final BookingService bookingService;
  final ProductService productService;
  final OrderService? orderService;

  const BookingDetailScreen({
    super.key,
    required this.currentUser,
    required this.booking,
    this.product,
    required this.bookingService,
    required this.productService,
    this.orderService,
  });

  @override
  State<BookingDetailScreen> createState() => _BookingDetailScreenState();
}

class _BookingDetailScreenState extends State<BookingDetailScreen> {
  late Booking _booking;
  Order? _relatedOrder;
  bool _hasChanges = false;
  bool _isCancelling = false;
  bool _isConverting = false;

  @override
  void initState() {
    super.initState();
    _booking = widget.booking;
    _loadRelatedOrder();
  }

  Future<void> _loadRelatedOrder() async {
    final orderService = widget.orderService;
    if (orderService == null) return;

    try {
      final order = await orderService.getOrderByBookingId(_booking.id);
      if (!mounted) return;
      setState(() {
        _relatedOrder = order;
      });
    } catch (_) {
      // Data order tambahan tidak wajib untuk menampilkan detail booking.
    }
  }

  Future<void> _refreshBooking() async {
    try {
      final updated = await widget.bookingService.getBookingById(_booking.id);
      if (!mounted || updated == null) return;
      setState(() {
        _booking = updated;
      });
    } catch (_) {
      // Pertahankan data booking terakhir bila penyegaran gagal.
    }
  }

  bool get _canCancel => _booking.status == BookingStatus.active;

  bool get _canConvert =>
      widget.orderService != null &&
      _booking.status == BookingStatus.active &&
      _relatedOrder == null;

  String get _convertBlockedMessage {
    switch (_booking.status) {
      case BookingStatus.converted:
        return 'Booking ini sudah dikonversi menjadi Order dan tidak dapat dikonversi ulang.';
      case BookingStatus.cancelled:
        return 'Booking yang sudah dibatalkan tidak dapat dikonversi menjadi Order.';
      case BookingStatus.expired:
        return 'Booking yang sudah kedaluwarsa tidak dapat dikonversi menjadi Order.';
      case BookingStatus.active:
        return '';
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

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/$year • $hour:$minute';
  }

  String get _cancelBlockedMessage {
    switch (_booking.status) {
      case BookingStatus.converted:
        return 'Booking berstatus Converted sudah masuk proses pesanan dan tidak dapat dibatalkan.';
      case BookingStatus.cancelled:
        return 'Booking ini sudah dibatalkan dan tidak dapat dibatalkan kembali.';
      case BookingStatus.expired:
        return 'Booking sudah berstatus Expired dan tidak dapat dibatalkan.';
      case BookingStatus.active:
        return '';
    }
  }

  Future<void> _handleCancel() async {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: AppColors.offWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Batalkan Booking?', style: AppStyles.titleLarge),
          content: Text(
            'Booking ${_booking.bookingCode} atas nama ${_booking.customerName} '
            'akan diubah menjadi Cancelled dan status produk dikembalikan menjadi Available.',
            style: AppStyles.bodyMedium,
          ),
          actions: [
            TextButton(
              key: const Key('confirm_cancel_booking_cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Batal',
                style: TextStyle(color: AppColors.brownMuted),
              ),
            ),
            ElevatedButton(
              key: const Key('confirm_cancel_booking_accept'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: AppStyles.primaryButtonStyle(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              child: const Text('Ya, Batalkan'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isCancelling = true;
    });

    try {
      final updated = await widget.bookingService.cancelBooking(_booking.id);
      if (!mounted) return;
      setState(() {
        _booking = updated;
        _hasChanges = true;
      });
      _showSnackBar('Booking ${updated.bookingCode} berhasil dibatalkan.');
    } on BookingException catch (e) {
      if (!mounted) return;
      _showSnackBar(e.message);
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Gagal membatalkan booking.');
    } finally {
      if (mounted) {
        setState(() {
          _isCancelling = false;
        });
      }
    }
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
          title: const Text('Detail Booking'),
          leading: IconButton(
            key: const Key('booking_detail_back_button'),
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
                        _buildProductCard(),
                        const SizedBox(height: 16),
                        _buildCustomerCard(),
                        const SizedBox(height: 16),
                        _buildNotesCard(),
                        const SizedBox(height: 20),
                        _buildActionSection(),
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
    final product = widget.product;
    final productName = product?.productName ?? 'Produk tidak ditemukan';
    final productCode =
        product?.productCode ?? 'ID produk: ${_booking.productId}';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.highlightCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _booking.bookingCode,
                  style: AppStyles.labelBadge.copyWith(
                    color: AppColors.coralRedDark,
                    fontSize: 12,
                  ),
                ),
              ),
              BookingStatusBadge(status: _booking.status),
            ],
          ),
          const SizedBox(height: 12),
          ProductImageView(
            imagePath: product?.imagePath,
            categoryLabel: product?.category ?? 'Thrift',
            width: double.infinity,
            height: 190,
            borderRadius: 16,
            placeholderIconSize: 46,
            showPlaceholderLabel: true,
          ),
          const SizedBox(height: 14),
          Text(
            productName,
            style: AppStyles.headlineLarge.copyWith(fontSize: 22),
          ),
          const SizedBox(height: 6),
          Text(
            productCode,
            style: AppStyles.bodyMedium.copyWith(
              fontWeight: FontWeight.w600,
              color: product == null
                  ? AppColors.coralRedDark
                  : AppColors.brownMuted,
            ),
          ),
          if (product == null) ...[
            const SizedBox(height: 6),
            Text(
              'Data produk tidak tersedia di daftar lokal.',
              style: AppStyles.bodySmall.copyWith(
                color: AppColors.coralRedDark,
                fontSize: 11.5,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildProductCard() {
    final product = widget.product;
    final rows = <MapEntry<String, String>>[
      MapEntry('Brand', product?.brand ?? ''),
      MapEntry('Kategori', product?.category ?? ''),
      MapEntry('Ukuran', product?.size ?? ''),
      MapEntry('Warna', product?.color ?? ''),
      MapEntry('Kondisi', product?.condition ?? ''),
    ].where((row) => row.value.trim().isNotEmpty).toList();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Informasi Produk', style: AppStyles.titleLarge),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            Text(
              'Detail brand, kategori, ukuran, warna, dan kondisi tidak tersedia pada model produk.',
              style: AppStyles.bodySmall,
            )
          else
            for (var i = 0; i < rows.length; i++)
              _buildInfoRow(
                rows[i].key,
                rows[i].value,
                isLast: i == rows.length - 1,
              ),
        ],
      ),
    );
  }

  Widget _buildCustomerCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Data Pelanggan & Booking', style: AppStyles.titleLarge),
          const SizedBox(height: 12),
          _buildInfoRow('Nama Pelanggan', _booking.customerName),
          _buildInfoRow('Nomor WhatsApp', _booking.customerPhone),
          _buildInfoRow('Sumber Booking', _booking.source.label),
          _buildInfoRow('Tanggal Booking', _formatDate(_booking.bookingDate)),
          _buildInfoRow('Status Booking', _booking.status.label, isLast: true),
        ],
      ),
    );
  }

  Widget _buildNotesCard() {
    final notes = _booking.notes?.trim();

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Catatan Tambahan', style: AppStyles.titleLarge),
          const SizedBox(height: 8),
          Text(
            notes == null || notes.isEmpty
                ? 'Tidak ada catatan tambahan.'
                : notes,
            style: AppStyles.bodyMedium,
          ),
        ],
      ),
    );
  }

  Future<void> _handleCreateOrder() async {
    final orderService = widget.orderService;
    if (orderService == null) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('create_order_dialog'),
          backgroundColor: AppColors.offWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Buat Order dari Booking?',
            style: AppStyles.titleLarge,
          ),
          content: Text(
            'Booking ${_booking.bookingCode} atas nama ${_booking.customerName} '
            'akan dikonversi menjadi Order dengan status Pending dan Unpaid.',
            style: AppStyles.bodyMedium,
          ),
          actions: [
            TextButton(
              key: const Key('create_order_cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Batal',
                style: TextStyle(color: AppColors.brownMuted),
              ),
            ),
            ElevatedButton(
              key: const Key('create_order_accept'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: AppStyles.primaryButtonStyle(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              child: const Text('Ya, Buat Order'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    setState(() {
      _isConverting = true;
    });

    try {
      final order = await orderService.createOrderFromBooking(
        bookingId: _booking.id,
      );
      if (!mounted) return;
      setState(() {
        _hasChanges = true;
      });
      await _refreshBooking();
      await _loadRelatedOrder();
      if (!mounted) return;
      _showSnackBar(
        'Order ${order.orderCode} berhasil dibuat dari booking ${_booking.bookingCode}.',
      );
    } on OrderException catch (e) {
      if (!mounted) return;
      _showSnackBar(e.message);
      await _refreshBooking();
      await _loadRelatedOrder();
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Gagal membuat order dari booking.');
    } finally {
      if (mounted) {
        setState(() {
          _isConverting = false;
        });
      }
    }
  }

  Future<void> _openOrderDetail() async {
    final orderService = widget.orderService;
    final order = _relatedOrder;
    if (orderService == null || order == null) return;

    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => OrderDetailScreen(
          currentUser: widget.currentUser,
          order: order,
          orderService: orderService,
          productService: widget.productService,
        ),
      ),
    );

    if (changed == true && mounted) {
      _hasChanges = true;
      await _refreshBooking();
      await _loadRelatedOrder();
    }
  }

  Widget _buildActionSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.orderService != null) ...[
          if (_canConvert)
            ElevatedButton.icon(
              key: const Key('booking_detail_create_order_button'),
              onPressed: _isConverting ? null : _handleCreateOrder,
              icon: _isConverting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.pureWhite,
                      ),
                    )
                  : const Icon(Icons.receipt_long_rounded),
              label: const Text('Buat Order dari Booking'),
              style: AppStyles.primaryButtonStyle(),
            )
          else if (_booking.status != BookingStatus.active)
            Container(
              key: const Key('booking_detail_convert_blocked'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.peach),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: AppColors.coralRedDark,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _convertBlockedMessage,
                      style: AppStyles.bodySmall.copyWith(
                        color: AppColors.darkBrown,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (_relatedOrder != null) ...[
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('booking_detail_view_order_button'),
              onPressed: _openOrderDetail,
              icon: const Icon(Icons.receipt_long_outlined),
              label: Text('Lihat Order ${_relatedOrder!.orderCode}'),
              style: AppStyles.secondaryButtonStyle(),
            ),
          ],
          const SizedBox(height: 12),
        ],
        if (!_canCancel)
          Container(
            key: const Key('booking_detail_cancel_blocked'),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.peach),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  color: AppColors.coralRedDark,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _cancelBlockedMessage,
                    style: AppStyles.bodySmall.copyWith(
                      color: AppColors.darkBrown,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          OutlinedButton.icon(
            key: const Key('booking_detail_cancel_button'),
            onPressed: _isCancelling ? null : _handleCancel,
            icon: _isCancelling
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.coralRedDark,
                    ),
                  )
                : const Icon(
                    Icons.cancel_outlined,
                    color: AppColors.coralRedDark,
                  ),
            label: const Text('Batalkan Booking'),
            style: AppStyles.secondaryButtonStyle().copyWith(
              foregroundColor: const WidgetStatePropertyAll(
                AppColors.coralRedDark,
              ),
              side: const WidgetStatePropertyAll(
                BorderSide(color: AppColors.coralRed, width: 1.2),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildInfoRow(String label, String value, {bool isLast = false}) {
    return Padding(
      padding: EdgeInsets.only(bottom: isLast ? 0 : 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 132, child: Text(label, style: AppStyles.bodySmall)),
          Expanded(
            child: Text(
              value,
              style: AppStyles.bodyMedium.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}
