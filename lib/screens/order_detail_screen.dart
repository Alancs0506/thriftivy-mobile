import 'package:flutter/material.dart';

import '../models/order.dart';
import '../models/product.dart';
import '../models/user_role.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../utils/currency_formatter.dart';
import '../widgets/order_status_badge.dart';
import '../widgets/payment_status_badge.dart';
import '../widgets/product_image_view.dart';
import '../widgets/product_status_badge.dart';

/// Halaman detail satu data Order beserta informasi pelanggan, produk, dan pembayaran.
/// Konfirmasi pembayaran dan pembatalan Order mengikuti aturan [OrderService].
class OrderDetailScreen extends StatefulWidget {
  final AuthUser currentUser;
  final Order order;
  final OrderService orderService;
  final ProductService productService;

  const OrderDetailScreen({
    super.key,
    required this.currentUser,
    required this.order,
    required this.orderService,
    required this.productService,
  });

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Order? _order;
  Product? _product;
  OrderFinancials? _financials;

  bool _isLoading = true;
  bool _hasChanges = false;
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final order = await widget.orderService.getOrderById(widget.order.id);
      if (!mounted) return;

      if (order == null) {
        setState(() {
          _order = null;
          _product = null;
          _financials = null;
          _errorMessage = 'Data order tidak ditemukan.';
          _isLoading = false;
        });
        return;
      }

      final products = await widget.productService.getProducts();
      if (!mounted) return;

      Product? product;
      for (final item in products) {
        if (item.id == order.productId) {
          product = item;
          break;
        }
      }

      OrderFinancials? financials;
      if (widget.currentUser.role.canViewPurchasePrice &&
          widget.currentUser.role.canViewProfit) {
        try {
          financials = await widget.orderService.getOrderFinancials(
            orderId: order.id,
            actorRole: widget.currentUser.role,
          );
        } on OrderException {
          financials = null;
        }
      }

      if (!mounted) return;
      setState(() {
        _order = order;
        _product = product;
        _financials = financials;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat detail order: $e';
        _isLoading = false;
      });
    }
  }

  bool get _canConfirmPayment {
    final order = _order;
    if (order == null) return false;
    return order.paymentStatus == PaymentStatus.unpaid &&
        order.status != OrderStatus.cancelled;
  }

  bool get _canCancelOrder {
    final order = _order;
    if (order == null) return false;
    return order.status == OrderStatus.pending &&
        order.paymentStatus == PaymentStatus.unpaid;
  }

  String get _paymentBlockedMessage {
    final order = _order;
    if (order == null) return '';
    if (order.paymentStatus == PaymentStatus.paid) {
      return 'Pembayaran order ini sudah dikonfirmasi dan tidak dapat dikonfirmasi ulang.';
    }
    if (order.status == OrderStatus.cancelled) {
      return 'Order yang sudah dibatalkan tidak dapat dibayar.';
    }
    return '';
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

  Future<PaymentMethod?> _showPaymentMethodDialog() {
    PaymentMethod? selectedMethod;
    String? errorText;

    return showDialog<PaymentMethod>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              key: const Key('payment_method_dialog'),
              backgroundColor: AppColors.offWhite,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              title: const Text(
                'Pilih Metode Pembayaran',
                style: AppStyles.titleLarge,
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Metode pembayaran wajib dipilih sebelum konfirmasi.',
                    style: AppStyles.bodySmall,
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: PaymentMethod.values.map((method) {
                      final isSelected = selectedMethod == method;
                      return ChoiceChip(
                        key: Key('payment_method_${method.name}'),
                        selected: isSelected,
                        showCheckmark: false,
                        selectedColor: AppColors.coralRed,
                        backgroundColor: AppColors.pureWhite,
                        side: BorderSide(
                          color: isSelected
                              ? AppColors.coralRed
                              : AppColors.warmBorder,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppStyles.badgeRadius,
                          ),
                        ),
                        label: Text(
                          method.label,
                          style: AppStyles.labelBadge.copyWith(
                            fontSize: 12,
                            color: isSelected
                                ? AppColors.pureWhite
                                : AppColors.darkBrown,
                          ),
                        ),
                        onSelected: (_) {
                          setDialogState(() {
                            selectedMethod = method;
                            errorText = null;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorText!,
                      key: const Key('payment_method_error'),
                      style: AppStyles.bodySmall.copyWith(
                        color: AppColors.coralRedDark,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  key: const Key('payment_method_cancel'),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                  child: const Text(
                    'Batal',
                    style: TextStyle(color: AppColors.brownMuted),
                  ),
                ),
                ElevatedButton(
                  key: const Key('payment_method_next'),
                  onPressed: () {
                    if (selectedMethod == null) {
                      setDialogState(() {
                        errorText = 'Metode pembayaran wajib dipilih.';
                      });
                      return;
                    }
                    Navigator.of(dialogContext).pop(selectedMethod);
                  },
                  style: AppStyles.primaryButtonStyle(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                  ),
                  child: const Text('Lanjut'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<bool> _showConfirmPaymentDialog(PaymentMethod method) async {
    final order = _order;
    if (order == null) return false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('confirm_payment_dialog'),
          backgroundColor: AppColors.offWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text(
            'Konfirmasi Pembayaran?',
            style: AppStyles.titleLarge,
          ),
          content: Text(
            'Pembayaran order ${order.orderCode} sebesar '
            '${CurrencyFormatter.formatRupiah(order.totalAmount)} '
            'dengan metode ${method.label} akan dicatat sebagai Paid '
            'dan produk terkait menjadi Sold.',
            style: AppStyles.bodyMedium,
          ),
          actions: [
            TextButton(
              key: const Key('confirm_payment_cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Batal',
                style: TextStyle(color: AppColors.brownMuted),
              ),
            ),
            ElevatedButton(
              key: const Key('confirm_payment_accept'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: AppStyles.primaryButtonStyle(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
              ),
              child: const Text('Ya, Konfirmasi'),
            ),
          ],
        );
      },
    );

    return confirmed == true;
  }

  Future<void> _handleConfirmPayment() async {
    final order = _order;
    if (order == null) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    final method = await _showPaymentMethodDialog();
    if (method == null || !mounted) return;

    final confirmed = await _showConfirmPaymentDialog(method);
    if (!confirmed || !mounted) return;

    setState(() {
      _isProcessing = true;
    });

    try {
      final updated = await widget.orderService.confirmPayment(
        orderId: order.id,
        paymentMethod: method,
      );
      if (!mounted) return;
      setState(() {
        _hasChanges = true;
      });
      await _loadDetail();
      if (!mounted) return;
      _showSnackBar(
        'Pembayaran order ${updated.orderCode} berhasil dikonfirmasi.',
      );
    } on OrderException catch (e) {
      if (!mounted) return;
      _showSnackBar(e.message);
      await _loadDetail();
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Gagal mengonfirmasi pembayaran order.');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _handleCancelOrder() async {
    final order = _order;
    if (order == null) return;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          key: const Key('cancel_order_dialog'),
          backgroundColor: AppColors.offWhite,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          title: const Text('Batalkan Order?', style: AppStyles.titleLarge),
          content: Text(
            'Order ${order.orderCode} akan diubah menjadi Cancelled '
            'dan tidak dapat diproses lebih lanjut.',
            style: AppStyles.bodyMedium,
          ),
          actions: [
            TextButton(
              key: const Key('cancel_order_cancel'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text(
                'Batal',
                style: TextStyle(color: AppColors.brownMuted),
              ),
            ),
            ElevatedButton(
              key: const Key('cancel_order_accept'),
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
      _isProcessing = true;
    });

    try {
      final updated = await widget.orderService.cancelOrder(order.id);
      if (!mounted) return;
      setState(() {
        _hasChanges = true;
      });
      await _loadDetail();
      if (!mounted) return;
      _showSnackBar('Order ${updated.orderCode} berhasil dibatalkan.');
    } on OrderException catch (e) {
      if (!mounted) return;
      _showSnackBar(e.message);
      await _loadDetail();
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Gagal membatalkan order.');
    } finally {
      if (mounted) {
        setState(() {
          _isProcessing = false;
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
          title: const Text('Detail Order'),
          leading: IconButton(
            key: const Key('order_detail_back_button'),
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
                  child: _buildBody(horizontalPadding),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildBody(double horizontalPadding) {
    if (_isLoading) {
      return const Center(
        key: ValueKey('order_detail_loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.coralRed),
            SizedBox(height: 12),
            Text('Memuat detail order...', style: AppStyles.bodySmall),
          ],
        ),
      );
    }

    final order = _order;
    if (order == null || _errorMessage != null) {
      return Center(
        key: const ValueKey('order_detail_error'),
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
                  _errorMessage ?? 'Data order tidak ditemukan.',
                  textAlign: TextAlign.center,
                  style: AppStyles.bodyMedium,
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  key: const Key('order_detail_error_back_button'),
                  onPressed: () => Navigator.of(context).pop(_hasChanges),
                  icon: const Icon(Icons.arrow_back_rounded),
                  label: const Text('Kembali ke Daftar Order'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      key: const ValueKey('order_detail_content'),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildHeroCard(order),
          const SizedBox(height: 16),
          _buildOrderInfoCard(order),
          const SizedBox(height: 16),
          _buildCustomerCard(order),
          const SizedBox(height: 16),
          _buildProductCard(order),
          const SizedBox(height: 16),
          _buildPaymentCard(order),
          if (_financials != null) ...[
            const SizedBox(height: 16),
            _buildFinancialCard(_financials!),
          ],
          const SizedBox(height: 20),
          _buildActionSection(order),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildHeroCard(Order order) {
    final product = _product;
    final productName = product?.productName ?? 'Produk tidak ditemukan';
    final productCode = product?.productCode ?? 'ID produk: ${order.productId}';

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
                  order.orderCode,
                  style: AppStyles.labelBadge.copyWith(
                    color: AppColors.coralRedDark,
                    fontSize: 12,
                  ),
                ),
              ),
              OrderStatusBadge(status: order.status),
              const SizedBox(width: 6),
              PaymentStatusBadge(status: order.paymentStatus),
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
          const SizedBox(height: 10),
          Text(
            CurrencyFormatter.formatRupiah(order.totalAmount),
            style: AppStyles.titleLarge.copyWith(
              fontSize: 22,
              color: AppColors.coralRedDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderInfoCard(Order order) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Informasi Order', style: AppStyles.titleLarge),
          const SizedBox(height: 12),
          _buildInfoRow('Kode Order', order.orderCode),
          _buildInfoRow('Tanggal Order', _formatDate(order.orderDate)),
          _buildInfoRow('Status Order', order.status.label),
          _buildInfoRow(
            'Status Pembayaran',
            order.paymentStatus.label,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerCard(Order order) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Informasi Customer', style: AppStyles.titleLarge),
          const SizedBox(height: 12),
          _buildInfoRow('Nama Customer', order.customerName),
          _buildInfoRow('Nomor WhatsApp', order.customerPhone, isLast: true),
        ],
      ),
    );
  }

  Widget _buildProductCard(Order order) {
    final product = _product;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Informasi Produk', style: AppStyles.titleLarge),
          const SizedBox(height: 12),
          _buildInfoRow(
            'Nama Produk',
            product?.productName ?? 'Produk tidak ditemukan',
          ),
          _buildInfoRow(
            'Kode Produk',
            product?.productCode ?? 'ID produk: ${order.productId}',
          ),
          _buildInfoRow(
            'Harga Jual',
            CurrencyFormatter.formatRupiah(order.totalAmount),
          ),
          if (product != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  SizedBox(
                    width: 132,
                    child: Text('Status Produk', style: AppStyles.bodySmall),
                  ),
                  ProductStatusBadge(status: product.status),
                ],
              ),
            ),
          _buildInfoRow('Catatan', order.notes ?? '-', isLast: true),
        ],
      ),
    );
  }

  Widget _buildPaymentCard(Order order) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Informasi Pembayaran', style: AppStyles.titleLarge),
          const SizedBox(height: 12),
          _buildInfoRow(
            'Total Harga',
            CurrencyFormatter.formatRupiah(order.totalAmount),
          ),
          _buildInfoRow(
            'Metode Pembayaran',
            order.paymentMethod?.label ?? 'Belum ditentukan',
          ),
          _buildInfoRow(
            'Status Pembayaran',
            order.paymentStatus.label,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildFinancialCard(OrderFinancials financials) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Informasi Keuangan Owner', style: AppStyles.titleLarge),
          const SizedBox(height: 12),
          _buildInfoRow(
            'Harga Modal',
            CurrencyFormatter.formatRupiah(financials.purchasePrice),
          ),
          _buildInfoRow(
            'Keuntungan',
            CurrencyFormatter.formatRupiah(financials.profit),
            valueColor: financials.profit >= 0
                ? AppColors.statusAvailable
                : AppColors.coralRedDark,
            isLast: true,
          ),
        ],
      ),
    );
  }

  Widget _buildActionSection(Order order) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_canConfirmPayment)
          ElevatedButton.icon(
            key: const Key('order_detail_confirm_payment_button'),
            onPressed: _isProcessing ? null : _handleConfirmPayment,
            icon: _isProcessing
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.pureWhite,
                    ),
                  )
                : const Icon(Icons.payments_outlined),
            label: const Text('Konfirmasi Pembayaran'),
            style: AppStyles.primaryButtonStyle(),
          )
        else
          Container(
            key: const Key('order_detail_payment_blocked'),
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
                    _paymentBlockedMessage,
                    style: AppStyles.bodySmall.copyWith(
                      color: AppColors.darkBrown,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_canCancelOrder) ...[
          const SizedBox(height: 12),
          OutlinedButton.icon(
            key: const Key('order_detail_cancel_order_button'),
            onPressed: _isProcessing ? null : _handleCancelOrder,
            icon: const Icon(
              Icons.cancel_outlined,
              color: AppColors.coralRedDark,
            ),
            label: const Text('Batalkan Order'),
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
      ],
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
}
