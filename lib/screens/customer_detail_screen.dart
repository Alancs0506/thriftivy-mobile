import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/customer.dart';
import '../models/order.dart';
import '../models/user_role.dart';
import '../services/auth_service.dart';
import '../services/customer_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/currency_formatter.dart';

/// Halaman detail satu pelanggan: info kontak, riwayat booking, dan riwayat pesanan.
class CustomerDetailScreen extends StatefulWidget {
  final AuthUser currentUser;
  final AuthService authService;
  final Customer customer;
  final CustomerService customerService;

  const CustomerDetailScreen({
    super.key,
    required this.currentUser,
    required this.authService,
    required this.customer,
    required this.customerService,
  });

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  List<Booking> _bookings = [];
  List<Order> _orders = [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await Future.wait([
        widget.customerService.getBookingsForCustomer(widget.customer),
        widget.customerService.getOrdersForCustomer(widget.customer),
      ]);
      if (!mounted) return;
      setState(() {
        _bookings = results[0] as List<Booking>;
        _orders = results[1] as List<Order>;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat riwayat pelanggan: $e';
        _isLoading = false;
      });
    }
  }

  String _formatDateTime(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/$year • $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final customer = widget.customer;

    return Scaffold(
      backgroundColor: AppColors.offWhite,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 920),
            child: Column(
              children: [
                _buildHeader(),
                Expanded(child: _buildBody(customer)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppColors.pureWhite,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.warmBorder),
            ),
            child: IconButton(
              key: const Key('customer_detail_back_button'),
              tooltip: 'Kembali',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: AppColors.darkBrown,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Text('Detail Pelanggan', style: AppStyles.headlineLarge),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(Customer customer) {
    if (_isLoading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.coralRed),
            SizedBox(height: 12),
            Text('Memuat riwayat...', style: AppStyles.bodySmall),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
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
                onPressed: _loadHistory,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Muat Ulang'),
              ),
            ],
          ),
        ),
      );
    }

    final paidOrders = _orders
        .where(
          (o) =>
              o.paymentStatus == PaymentStatus.paid &&
              o.status == OrderStatus.completed,
        )
        .toList();
    var totalSpent = 0;
    for (final order in paidOrders) {
      totalSpent += order.totalAmount;
    }

    return RefreshIndicator(
      color: AppColors.coralRed,
      onRefresh: _loadHistory,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 48),
        children: [
          _buildInfoCard(customer),
          const SizedBox(height: 14),
          _buildStatsRow(
            bookingCount: _bookings.length,
            orderCount: _orders.length,
            paidCount: paidOrders.length,
            totalSpent: totalSpent,
          ),
          const SizedBox(height: 20),
          _buildSectionTitle('Riwayat Booking (${_bookings.length})'),
          const SizedBox(height: 8),
          if (_bookings.isEmpty)
            _buildEmptyHistory('Belum ada booking untuk pelanggan ini.')
          else
            ..._bookings.map(_buildBookingTile),
          const SizedBox(height: 20),
          _buildSectionTitle('Riwayat Pesanan (${_orders.length})'),
          const SizedBox(height: 8),
          if (_orders.isEmpty)
            _buildEmptyHistory('Belum ada pesanan untuk pelanggan ini.')
          else
            ..._orders.map(_buildOrderTile),
        ],
      ),
    );
  }

  Widget _buildInfoCard(Customer customer) {
    final initial = customer.name.trim().isNotEmpty
        ? customer.name.trim()[0].toUpperCase()
        : '?';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppStyles.highlightCardDecoration(),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: AppColors.coralRed,
            child: Text(
              initial,
              style: AppStyles.titleLarge.copyWith(color: AppColors.pureWhite),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(customer.name, style: AppStyles.titleLarge),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.chat_outlined,
                      size: 15,
                      color: AppColors.coralRedDark,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        customer.whatsappNumber,
                        style: AppStyles.bodyMedium,
                      ),
                    ),
                  ],
                ),
                if ((customer.tiktokUsername ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.live_tv_rounded,
                        size: 15,
                        color: AppColors.coralRedDark,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '@${customer.tiktokUsername}',
                          style: AppStyles.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
                if ((customer.addressNote ?? '').isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 15,
                        color: AppColors.coralRedDark,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          customer.addressNote!,
                          style: AppStyles.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow({
    required int bookingCount,
    required int orderCount,
    required int paidCount,
    required int totalSpent,
  }) {
    final items = [
      _StatData(
        'Booking',
        '$bookingCount',
        AppColors.cream,
        AppColors.darkBrown,
      ),
      _StatData(
        'Pesanan',
        '$orderCount',
        AppColors.peachLight,
        AppColors.coralRedDark,
      ),
      _StatData(
        'Lunas',
        '$paidCount',
        AppColors.statusAvailableBg,
        AppColors.statusAvailable,
      ),
      _StatData(
        'Total Belanja',
        CurrencyFormatter.formatRupiah(totalSpent),
        AppColors.statusBookedBg,
        AppColors.statusBooked,
      ),
    ];

    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: items
          .map(
            (item) => Container(
              width: (MediaQuery.of(context).size.width - 32 - 30) / 2,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: item.bgColor,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.warmBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.label,
                    style: AppStyles.bodySmall.copyWith(
                      color: item.textColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppStyles.titleMedium.copyWith(
                      fontSize: 16,
                      color: item.textColor,
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList(),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(title, style: AppStyles.titleMedium.copyWith(fontSize: 15));
  }

  Widget _buildEmptyHistory(String message) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Row(
        children: [
          const Icon(Icons.inbox_outlined, color: AppColors.brownMuted),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: AppStyles.bodySmall)),
        ],
      ),
    );
  }

  Widget _buildBookingTile(Booking booking) {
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
                  booking.bookingCode,
                  style: AppStyles.titleMedium.copyWith(fontSize: 14),
                ),
              ),
              _statusChip(
                booking.status.label,
                booking.status.textColor,
                booking.status.backgroundColor,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${booking.source.label} • ${_formatDateTime(booking.bookingDate)}',
            style: AppStyles.bodySmall,
          ),
          if ((booking.notes ?? '').isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(booking.notes!, style: AppStyles.bodySmall),
          ],
        ],
      ),
    );
  }

  Widget _buildOrderTile(Order order) {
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
                  style: AppStyles.titleMedium.copyWith(fontSize: 14),
                ),
              ),
              _statusChip(
                order.status.label,
                order.status.textColor,
                order.status.backgroundColor,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '${_formatDateTime(order.orderDate)} • ${CurrencyFormatter.formatRupiah(order.totalAmount)}',
            style: AppStyles.bodyMedium.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              _statusChip(
                order.paymentStatus.label,
                order.paymentStatus.textColor,
                order.paymentStatus.backgroundColor,
              ),
              if (order.paymentMethod != null) ...[
                const SizedBox(width: 8),
                Text(order.paymentMethod!.label, style: AppStyles.bodySmall),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _statusChip(String label, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
      ),
      child: Text(
        label,
        style: AppStyles.labelBadge.copyWith(fontSize: 10.5, color: textColor),
      ),
    );
  }
}

class _StatData {
  final String label;
  final String value;
  final Color bgColor;
  final Color textColor;

  const _StatData(this.label, this.value, this.bgColor, this.textColor);
}
