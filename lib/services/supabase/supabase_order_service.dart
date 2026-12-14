import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../models/booking.dart';
import '../../models/order.dart';
import '../../models/product.dart';
import '../../models/user_role.dart';
import '../order_service.dart';
import 'supabase_mappers.dart';

/// Implementasi [OrderService] memakai REST untuk baca dan RPC untuk seluruh
/// operasi tulis transaksional:
/// - create_order_from_booking
/// - confirm_order_payment
/// - cancel_order
///
/// Seluruh perubahan multi-tabel (order, booking, produk, pembayaran) berjalan
/// atomik di sisi database. Harga modal/laba hanya diakses Owner.
class SupabaseOrderService implements OrderService {
  SupabaseOrderService(this._client);

  final sb.SupabaseClient _client;

  static const String _table = 'orders';
  static const String _bookingsTable = 'bookings';
  static const String _productsTable = 'products';

  @override
  bool get isLocalStorage => false;

  // ------------------------------ Read --------------------------------------

  @override
  Future<List<Order>> getOrders() async {
    final rows = await _client
        .from(_table)
        .select()
        .order('order_date', ascending: false);
    return (rows as List)
        .map(
          (raw) =>
              Order.fromJson(rowToCamel(Map<String, dynamic>.from(raw as Map))),
        )
        .toList();
  }

  @override
  Future<Order?> getOrderById(String id) => _getSingle('id', id);

  @override
  Future<Order?> getOrderByCode(String orderCode) =>
      _getSingle('order_code', orderCode);

  @override
  Future<Order?> getOrderByBookingId(String bookingId) =>
      _getSingle('booking_id', bookingId);

  @override
  Future<List<Order>> getOrdersByCustomerPhone(String customerPhone) async {
    final rows = await _client
        .from(_table)
        .select()
        .eq('customer_phone', customerPhone.trim())
        .order('order_date', ascending: false);
    return (rows as List)
        .map(
          (raw) =>
              Order.fromJson(rowToCamel(Map<String, dynamic>.from(raw as Map))),
        )
        .toList();
  }

  Future<Order?> _getSingle(String column, String value) async {
    final row = await _client
        .from(_table)
        .select()
        .eq(column, value)
        .maybeSingle();
    if (row == null) return null;
    return Order.fromJson(rowToCamel(Map<String, dynamic>.from(row as Map)));
  }

  // --------------------------- Transaksi ------------------------------------

  @override
  Future<Order> createOrderFromBooking({
    required String bookingId,
    PaymentMethod? paymentMethod,
    String? notes,
    DateTime? orderDate,
  }) async {
    try {
      final result = await _client.rpc(
        'create_order_from_booking',
        params: {
          'p_booking_id': bookingId,
          'p_payment_method': _paymentMethodToDb(paymentMethod),
          'p_notes': notes,
          'p_order_date': orderDate?.toUtc().toIso8601String(),
        },
      );
      return _mapOrderResult(result);
    } on sb.PostgrestException catch (e) {
      throw OrderException(e.message);
    }
  }

  @override
  Future<Order> confirmPayment({
    required String orderId,
    required PaymentMethod paymentMethod,
  }) {
    return _rpcOrder(
      rpcName: 'confirm_order_payment',
      params: {
        'p_order_id': orderId,
        'p_payment_method': _paymentMethodToDb(paymentMethod),
      },
    );
  }

  @override
  Future<Order> cancelOrder(String orderId) {
    return _rpcOrder(rpcName: 'cancel_order', params: {'p_order_id': orderId});
  }

  @override
  Future<Order> updateOrderStatus({
    required String orderId,
    required OrderStatus newStatus,
  }) async {
    if (newStatus == OrderStatus.cancelled) {
      return cancelOrder(orderId);
    }
    throw OrderException(
      'Perubahan status order ke ${newStatus.label} tidak didukung melalui jalur ini.',
    );
  }

  @override
  Future<Order> updatePaymentStatus({
    required String orderId,
    required PaymentStatus newStatus,
    PaymentMethod? paymentMethod,
  }) async {
    if (newStatus == PaymentStatus.paid) {
      if (paymentMethod == null) {
        throw const OrderException(
          'Metode pembayaran wajib dipilih untuk konfirmasi pembayaran.',
        );
      }
      return confirmPayment(orderId: orderId, paymentMethod: paymentMethod);
    }
    throw const OrderException('Perubahan status pembayaran tidak valid.');
  }

  Future<Order> _rpcOrder({
    required String rpcName,
    required Map<String, dynamic> params,
  }) async {
    try {
      final result = await _client.rpc(rpcName, params: params);
      return _mapOrderResult(result);
    } on sb.PostgrestException catch (e) {
      throw OrderException(e.message);
    }
  }

  Order _mapOrderResult(dynamic result) {
    return Order.fromJson(rowToCamel(Map<String, dynamic>.from(result as Map)));
  }

  // --------------------------- Validasi baca -------------------------------

  @override
  Future<bool> isBookingConverted(String bookingId) async {
    final order = await getOrderByBookingId(bookingId);
    if (order != null) return true;

    final row = await _client
        .from(_bookingsTable)
        .select('status')
        .eq('id', bookingId)
        .maybeSingle();
    return row != null && row['status'] == BookingStatus.converted.name;
  }

  @override
  Future<bool> canConvertBooking(String bookingId) async {
    try {
      await validateBookingForConversion(bookingId);
      return true;
    } on OrderException {
      return false;
    }
  }

  @override
  Future<void> validateBookingForConversion(String bookingId) async {
    final bookingRow = await _client
        .from(_bookingsTable)
        .select()
        .eq('id', bookingId)
        .maybeSingle();
    if (bookingRow == null) {
      throw const OrderException('Data booking tidak ditemukan.');
    }
    final booking = Booking.fromJson(
      rowToCamel(Map<String, dynamic>.from(bookingRow as Map)),
    );

    final existingOrder = await getOrderByBookingId(bookingId);
    if (existingOrder != null || booking.status == BookingStatus.converted) {
      throw OrderException(
        'Booking ${booking.bookingCode} sudah pernah dikonversi menjadi Order.',
      );
    }
    if (booking.status == BookingStatus.cancelled) {
      throw OrderException(
        'Booking ${booking.bookingCode} berstatus Cancelled dan tidak dapat dikonversi.',
      );
    }
    if (booking.status == BookingStatus.expired) {
      throw OrderException(
        'Booking ${booking.bookingCode} sudah kedaluwarsa dan tidak dapat dikonversi.',
      );
    }
    if (booking.status != BookingStatus.active) {
      throw OrderException(
        'Booking ${booking.bookingCode} tidak lagi valid untuk dikonversi.',
      );
    }

    final productRow = await _client
        .from(_productsTable)
        .select('status')
        .eq('id', booking.productId)
        .maybeSingle();
    if (productRow == null) {
      throw const OrderException('Produk terkait booking tidak ditemukan.');
    }
    final status = ProductStatusX.fromString(
      Map<String, dynamic>.from(productRow as Map)['status']?.toString(),
    );
    if (status == ProductStatus.sold) {
      throw const OrderException('Produk sudah berstatus Sold.');
    }
    if (status != ProductStatus.booked) {
      throw const OrderException(
        'Produk tidak lagi terikat pada booking ini sehingga Order tidak dapat dibuat.',
      );
    }
  }

  // ---------------------------- Keuangan ------------------------------------

  @override
  Future<OrderFinancials> getOrderFinancials({
    required String orderId,
    required UserRole actorRole,
  }) async {
    // Penegakan ganda: klien dan RPC (RLS/SECURITY DEFINER) sama-sama membatasi.
    if (!actorRole.canViewPurchasePrice || !actorRole.canViewProfit) {
      throw const OrderException(
        'Akses ditolak: harga modal dan keuntungan hanya tersedia untuk Owner.',
      );
    }

    try {
      final result = await _client.rpc(
        'get_order_financials',
        params: {'p_order_id': orderId},
      );
      final m = Map<String, dynamic>.from(result as Map);
      return OrderFinancials(
        orderId: m['order_id'].toString(),
        purchasePrice: (m['purchase_price'] as num?)?.toInt() ?? 0,
        sellingPrice: (m['selling_price'] as num?)?.toInt() ?? 0,
        profit: (m['profit'] as num?)?.toInt() ?? 0,
      );
    } on sb.PostgrestException catch (e) {
      throw OrderException(e.message);
    }
  }

  // ------------------------------ Lainnya ----------------------------------

  String? _paymentMethodToDb(PaymentMethod? method) {
    if (method == null) return null;
    switch (method) {
      case PaymentMethod.cash:
        return 'cash';
      case PaymentMethod.bankTransfer:
        return 'bank_transfer';
      case PaymentMethod.eWallet:
        return 'e_wallet';
    }
  }

  @override
  String generateOrderCode({DateTime? date}) {
    // Kode order dibuat oleh database/RPC dengan penomoran yang aman terhadap konkuren.
    throw UnimplementedError(
      'Kode order dibuat oleh database melalui RPC create_order_from_booking.',
    );
  }
}
