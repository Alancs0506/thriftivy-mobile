import '../models/booking.dart';
import '../models/order.dart';
import '../models/product.dart';
import '../models/user_role.dart';
import 'booking_service.dart';
import 'product_service.dart';

/// Exception khusus untuk aturan bisnis dan penyimpanan Order.
class OrderException implements Exception {
  final String message;

  const OrderException(this.message);

  @override
  String toString() => message;
}

/// Informasi keuangan Order yang hanya boleh diakses Owner.
class OrderFinancials {
  final String orderId;
  final int purchasePrice;
  final int sellingPrice;
  final int profit;

  const OrderFinancials({
    required this.orderId,
    required this.purchasePrice,
    required this.sellingPrice,
    required this.profit,
  });
}

/// Lapisan penyimpanan lokal terpisah untuk data [Order]
/// agar mudah diganti ke sumber data backend/database di tahap selanjutnya.
abstract class OrderStorage {
  List<Order> readAll();
  Order? findById(String id);
  Order? findByCode(String orderCode);
  Order? findByBookingId(String bookingId);
  void insert(Order order);
  void replace(Order order);
  void remove(String id);
  bool existsCode(String orderCode);
  bool existsForBooking(String bookingId);
}

/// Penyimpanan sementara di memori untuk tahap sebelum integrasi REST API & PostgreSQL.
class LocalOrderStorage implements OrderStorage {
  LocalOrderStorage({List<Order>? initialOrders})
    : _items = List<Order>.from(initialOrders ?? const []);

  final List<Order> _items;

  @override
  List<Order> readAll() {
    final copy = List<Order>.from(_items)
      ..sort((a, b) => b.orderDate.compareTo(a.orderDate));
    return copy;
  }

  @override
  Order? findById(String id) {
    final target = id.trim();
    for (final order in _items) {
      if (order.id == target) {
        return order;
      }
    }
    return null;
  }

  @override
  Order? findByCode(String orderCode) {
    final target = orderCode.trim().toUpperCase();
    if (target.isEmpty) return null;
    for (final order in _items) {
      if (order.orderCode.trim().toUpperCase() == target) {
        return order;
      }
    }
    return null;
  }

  @override
  void insert(Order order) {
    _items.insert(0, order);
  }

  @override
  void replace(Order order) {
    final index = _items.indexWhere((item) => item.id == order.id);
    if (index == -1) {
      throw const OrderException('Data order tidak ditemukan di penyimpanan.');
    }
    _items[index] = order;
  }

  @override
  void remove(String id) {
    _items.removeWhere((item) => item.id == id);
  }

  @override
  bool existsCode(String orderCode) {
    final target = orderCode.trim().toUpperCase();
    return _items.any((item) => item.orderCode.trim().toUpperCase() == target);
  }

  @override
  bool existsForBooking(String bookingId) {
    final target = bookingId.trim();
    if (target.isEmpty) return false;
    return _items.any((item) => item.bookingId == target);
  }

  @override
  Order? findByBookingId(String bookingId) {
    final target = bookingId.trim();
    if (target.isEmpty) return null;
    for (final order in _items) {
      if (order.bookingId == target) {
        return order;
      }
    }
    return null;
  }
}

/// Kontrak layanan pengelolaan Order agar UI terpisah dari logika bisnis & penyimpanan.
abstract class OrderService {
  bool get isLocalStorage;

  Future<List<Order>> getOrders();

  Future<Order?> getOrderById(String id);

  Future<Order?> getOrderByCode(String orderCode);

  Future<Order?> getOrderByBookingId(String bookingId);

  Future<List<Order>> getOrdersByCustomerPhone(String customerPhone);

  Future<Order> createOrderFromBooking({
    required String bookingId,
    PaymentMethod? paymentMethod,
    String? notes,
    DateTime? orderDate,
  });

  Future<Order> updateOrderStatus({
    required String orderId,
    required OrderStatus newStatus,
  });

  Future<Order> cancelOrder(String orderId);

  Future<Order> updatePaymentStatus({
    required String orderId,
    required PaymentStatus newStatus,
    PaymentMethod? paymentMethod,
  });

  Future<Order> confirmPayment({
    required String orderId,
    required PaymentMethod paymentMethod,
  });

  Future<bool> isBookingConverted(String bookingId);

  Future<bool> canConvertBooking(String bookingId);

  Future<void> validateBookingForConversion(String bookingId);

  Future<OrderFinancials> getOrderFinancials({
    required String orderId,
    required UserRole actorRole,
  });

  String generateOrderCode({DateTime? date});
}

/// Kandidat konversi Booking yang sudah tervalidasi beserta produk sumbernya.
class _ConversionCandidate {
  final Booking booking;
  final Product product;

  const _ConversionCandidate({required this.booking, required this.product});
}

/// Implementasi lokal [OrderService] yang terintegrasi dengan [BookingService]
/// dan [ProductService].
/// Catatan: Belum terhubung ke REST API maupun database PostgreSQL.
class LocalOrderService implements OrderService {
  LocalOrderService({
    required this.bookingService,
    required this.productService,
    OrderStorage? storage,
    this.simulatedDelay = const Duration(milliseconds: 200),
  }) : _storage = storage ?? LocalOrderStorage();

  final BookingService bookingService;
  final ProductService productService;
  final OrderStorage _storage;
  final Duration simulatedDelay;
  int _sequenceCounter = 0;

  @override
  bool get isLocalStorage => true;

  Future<void> _applyDelay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  @override
  Future<List<Order>> getOrders() async {
    await _applyDelay();
    return _storage.readAll();
  }

  @override
  Future<Order?> getOrderById(String id) async {
    await _applyDelay();
    if (id.trim().isEmpty) return null;
    return _storage.findById(id);
  }

  @override
  Future<Order?> getOrderByCode(String orderCode) async {
    await _applyDelay();
    if (orderCode.trim().isEmpty) return null;
    return _storage.findByCode(orderCode);
  }

  @override
  Future<Order?> getOrderByBookingId(String bookingId) async {
    await _applyDelay();
    if (bookingId.trim().isEmpty) return null;
    return _storage.findByBookingId(bookingId);
  }

  @override
  Future<List<Order>> getOrdersByCustomerPhone(String customerPhone) async {
    await _applyDelay();
    final target = customerPhone.trim();
    if (target.isEmpty) return const [];
    return _storage
        .readAll()
        .where((order) => order.customerPhone.trim() == target)
        .toList();
  }

  @override
  String generateOrderCode({DateTime? date}) {
    final targetDate = date ?? DateTime.now();
    final year = targetDate.year.toString().padLeft(4, '0');
    final month = targetDate.month.toString().padLeft(2, '0');
    final day = targetDate.day.toString().padLeft(2, '0');
    final prefix = 'ORD-$year$month$day-';

    var maxExistingSequence = 0;
    for (final order in _storage.readAll()) {
      if (order.orderCode.startsWith(prefix)) {
        final suffix = order.orderCode.substring(prefix.length);
        final parsed = int.tryParse(suffix);
        if (parsed != null && parsed > maxExistingSequence) {
          maxExistingSequence = parsed;
        }
      }
    }

    var nextNumber = maxExistingSequence > _sequenceCounter
        ? maxExistingSequence + 1
        : _sequenceCounter + 1;

    var candidate = '$prefix${nextNumber.toString().padLeft(3, '0')}';
    while (_storage.existsCode(candidate)) {
      nextNumber++;
      candidate = '$prefix${nextNumber.toString().padLeft(3, '0')}';
    }

    _sequenceCounter = nextNumber;
    return candidate;
  }

  @override
  Future<bool> isBookingConverted(String bookingId) async {
    final target = bookingId.trim();
    if (target.isEmpty) return false;

    if (_storage.existsForBooking(target)) {
      return true;
    }

    final booking = await bookingService.getBookingById(target);
    return booking?.status == BookingStatus.converted;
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
    await _resolveConvertibleBooking(bookingId);
  }

  @override
  Future<Order> createOrderFromBooking({
    required String bookingId,
    PaymentMethod? paymentMethod,
    String? notes,
    DateTime? orderDate,
  }) async {
    await _applyDelay();

    final candidate = await _resolveConvertibleBooking(bookingId);
    final booking = candidate.booking;
    final product = candidate.product;

    // Total harga berasal dari harga jual transaksi, bukan harga modal.
    final totalAmount = product.sellingPrice;
    if (totalAmount <= 0) {
      throw const OrderException(
        'Harga jual produk tidak valid sehingga Order tidak dapat dibuat.',
      );
    }

    final effectiveDate = orderDate ?? DateTime.now();
    final orderCode = generateOrderCode(date: effectiveDate);
    final trimmedNotes = notes?.trim();

    final newOrder = Order(
      id: 'order-${DateTime.now().microsecondsSinceEpoch}-$_sequenceCounter',
      orderCode: orderCode,
      bookingId: booking.id,
      productId: product.id,
      customerName: booking.customerName,
      customerPhone: booking.customerPhone,
      orderDate: effectiveDate,
      totalAmount: totalAmount,
      status: OrderStatus.pending,
      paymentStatus: PaymentStatus.unpaid,
      paymentMethod: paymentMethod,
      notes: (trimmedNotes == null || trimmedNotes.isEmpty)
          ? booking.notes
          : trimmedNotes,
    );

    try {
      _storage.insert(newOrder);
    } catch (e) {
      throw OrderException('Gagal menyimpan order: $e');
    }

    try {
      await bookingService.markBookingAsConverted(booking.id);
    } catch (e) {
      // Rollback order agar satu Booking tetap menghasilkan paling banyak satu Order.
      _storage.remove(newOrder.id);
      throw OrderException('Gagal menandai booking sebagai converted: $e');
    }

    return newOrder;
  }

  @override
  Future<Order> updateOrderStatus({
    required String orderId,
    required OrderStatus newStatus,
  }) async {
    await _applyDelay();

    final existing = _storage.findById(orderId);
    if (existing == null) {
      throw const OrderException('Data order tidak ditemukan.');
    }

    if (!existing.status.canTransitionTo(newStatus)) {
      throw OrderException(
        'Perubahan status dari ${existing.status.label} ke ${newStatus.label} tidak diizinkan.',
      );
    }

    if (newStatus == OrderStatus.completed &&
        existing.paymentStatus != PaymentStatus.paid) {
      throw const OrderException(
        'Order belum lunas sehingga tidak dapat diselesaikan.',
      );
    }

    if (newStatus == OrderStatus.cancelled &&
        existing.paymentStatus == PaymentStatus.paid) {
      throw const OrderException(
        'Order yang pembayarannya sudah dikonfirmasi tidak dapat dibatalkan.',
      );
    }

    final updatedOrder = existing.copyWith(status: newStatus);

    try {
      _storage.replace(updatedOrder);
    } catch (e) {
      throw OrderException('Gagal memperbarui status order: $e');
    }

    if (newStatus == OrderStatus.cancelled) {
      await _releaseStockAndCancelBooking(existing);
    }

    return updatedOrder;
  }

  /// Pembatalan Order unpaid melepaskan stok produk dan membatalkan booking
  /// terkait. Pada backend Supabase seluruh langkah ini atomik dalam RPC
  /// cancel_order; implementasi lokal in-memory mengikuti aturan yang sama.
  Future<void> _releaseStockAndCancelBooking(Order order) async {
    final product = await _findProductById(order.productId);
    if (product != null && product.status == ProductStatus.booked) {
      await productService.updateProduct(
        product.copyWith(status: ProductStatus.available),
      );
    }

    final booking = await bookingService.getBookingById(order.bookingId);
    if (booking != null && booking.status != BookingStatus.cancelled) {
      final bookingServiceRef = bookingService;
      if (bookingServiceRef is LocalBookingService) {
        await bookingServiceRef.adminCancelConvertedBooking(order.bookingId);
      }
    }
  }

  @override
  Future<Order> cancelOrder(String orderId) {
    return updateOrderStatus(
      orderId: orderId,
      newStatus: OrderStatus.cancelled,
    );
  }

  @override
  Future<Order> updatePaymentStatus({
    required String orderId,
    required PaymentStatus newStatus,
    PaymentMethod? paymentMethod,
  }) async {
    await _applyDelay();

    final existing = _storage.findById(orderId);
    if (existing == null) {
      throw const OrderException('Data order tidak ditemukan.');
    }

    if (existing.status == OrderStatus.cancelled) {
      throw const OrderException(
        'Order yang sudah dibatalkan tidak dapat diubah status pembayarannya.',
      );
    }

    if (!existing.paymentStatus.canTransitionTo(newStatus)) {
      throw OrderException(
        'Perubahan status pembayaran dari ${existing.paymentStatus.label} ke ${newStatus.label} tidak diizinkan.',
      );
    }

    final resolvedMethod = paymentMethod ?? existing.paymentMethod;
    if (resolvedMethod == null) {
      throw const OrderException(
        'Metode pembayaran wajib dipilih untuk konfirmasi pembayaran.',
      );
    }

    final product = await _findProductById(existing.productId);
    if (product == null) {
      throw const OrderException('Produk terkait order tidak ditemukan.');
    }

    // Pembayaran dicatat terlebih dahulu; status produk baru diubah setelahnya.
    final paidOrder = existing.copyWith(
      paymentStatus: newStatus,
      paymentMethod: resolvedMethod,
    );

    try {
      _storage.replace(paidOrder);
    } catch (e) {
      throw OrderException('Gagal memperbarui status pembayaran: $e');
    }

    if (product.status != ProductStatus.sold) {
      try {
        await productService.updateProduct(
          product.copyWith(status: ProductStatus.sold),
        );
      } catch (e) {
        _rollbackOrder(existing);
        throw OrderException(
          'Konfirmasi pembayaran gagal karena status produk tidak dapat diperbarui: $e',
        );
      }
    }

    // Order yang pembayarannya sudah terkonfirmasi dianggap selesai.
    final completedOrder = paidOrder.copyWith(status: OrderStatus.completed);

    try {
      _storage.replace(completedOrder);
    } catch (e) {
      _rollbackOrder(existing);
      if (product.status != ProductStatus.sold) {
        try {
          await productService.updateProduct(product);
        } catch (_) {
          // Status produk gagal dipulihkan; exception utama tetap dilaporkan.
        }
      }
      throw OrderException('Gagal menyelesaikan order setelah pembayaran: $e');
    }

    return completedOrder;
  }

  void _rollbackOrder(Order previous) {
    try {
      _storage.replace(previous);
    } catch (_) {
      // Penyimpanan gagal dipulihkan; exception utama tetap dilaporkan.
    }
  }

  @override
  Future<Order> confirmPayment({
    required String orderId,
    required PaymentMethod paymentMethod,
  }) {
    return updatePaymentStatus(
      orderId: orderId,
      newStatus: PaymentStatus.paid,
      paymentMethod: paymentMethod,
    );
  }

  @override
  Future<OrderFinancials> getOrderFinancials({
    required String orderId,
    required UserRole actorRole,
  }) async {
    await _applyDelay();

    if (!actorRole.canViewPurchasePrice || !actorRole.canViewProfit) {
      throw const OrderException(
        'Akses ditolak: harga modal dan keuntungan hanya tersedia untuk Owner.',
      );
    }

    final existing = _storage.findById(orderId);
    if (existing == null) {
      throw const OrderException('Data order tidak ditemukan.');
    }

    final product = await _findProductById(existing.productId);
    if (product == null) {
      throw const OrderException('Produk terkait order tidak ditemukan.');
    }

    return OrderFinancials(
      orderId: existing.id,
      purchasePrice: product.purchasePrice,
      sellingPrice: existing.totalAmount,
      profit: existing.totalAmount - product.purchasePrice,
    );
  }

  Future<_ConversionCandidate> _resolveConvertibleBooking(
    String bookingId,
  ) async {
    final trimmedId = bookingId.trim();
    if (trimmedId.isEmpty) {
      throw const OrderException('ID booking wajib diisi.');
    }

    final booking = await bookingService.getBookingById(trimmedId);
    if (booking == null) {
      throw const OrderException('Data booking tidak ditemukan.');
    }

    if (_storage.existsForBooking(booking.id) ||
        booking.status == BookingStatus.converted) {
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

    final product = await _findProductById(booking.productId);
    if (product == null) {
      throw const OrderException('Produk terkait booking tidak ditemukan.');
    }

    if (product.status == ProductStatus.sold) {
      throw const OrderException(
        'Produk sudah berstatus Sold dan tidak dapat digunakan untuk transaksi baru.',
      );
    }

    if (product.status != ProductStatus.booked) {
      throw const OrderException(
        'Produk tidak lagi terikat pada booking ini sehingga Order tidak dapat dibuat.',
      );
    }

    return _ConversionCandidate(booking: booking, product: product);
  }

  Future<Product?> _findProductById(String productId) async {
    final products = await productService.getProducts();
    for (final product in products) {
      if (product.id == productId) {
        return product;
      }
    }
    return null;
  }
}
