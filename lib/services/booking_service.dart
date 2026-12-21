import '../models/booking.dart';
import '../models/product.dart';
import 'product_service.dart';

/// Exception khusus untuk aturan bisnis dan penyimpanan Booking.
class BookingException implements Exception {
  final String message;

  const BookingException(this.message);

  @override
  String toString() => message;
}

/// Lapisan penyimpanan lokal terpisah untuk data [Booking]
/// agar mudah diganti ke sumber data backend/database di tahap selanjutnya.
abstract class BookingStorage {
  List<Booking> readAll();
  Booking? findById(String id);
  void insert(Booking booking);
  void replace(Booking booking);
  bool existsCode(String bookingCode);
}

/// Penyimpanan sementara di memori untuk tahap sebelum integrasi REST API & PostgreSQL.
class LocalBookingStorage implements BookingStorage {
  LocalBookingStorage({List<Booking>? initialBookings})
    : _items = List<Booking>.from(initialBookings ?? _defaultSeedBookings);

  final List<Booking> _items;

  @override
  List<Booking> readAll() {
    final copy = List<Booking>.from(_items)
      ..sort((a, b) => b.bookingDate.compareTo(a.bookingDate));
    return copy;
  }

  @override
  Booking? findById(String id) {
    final target = id.trim();
    for (final booking in _items) {
      if (booking.id == target) {
        return booking;
      }
    }
    return null;
  }

  @override
  void insert(Booking booking) {
    _items.insert(0, booking);
  }

  @override
  void replace(Booking booking) {
    final index = _items.indexWhere((item) => item.id == booking.id);
    if (index == -1) {
      throw const BookingException(
        'Data booking tidak ditemukan di penyimpanan.',
      );
    }
    _items[index] = booking;
  }

  @override
  bool existsCode(String bookingCode) {
    final target = bookingCode.trim().toUpperCase();
    return _items.any(
      (item) => item.bookingCode.trim().toUpperCase() == target,
    );
  }

  // Data contoh placeholder yang selaras dengan produk seed pada LocalProductService.
  static final List<Booking> _defaultSeedBookings = [
    Booking(
      id: 'book-001',
      bookingCode: 'BK-20261210-001',
      productId: 'prod-002',
      customerName: 'Contoh Pelanggan Live',
      customerPhone: '080000000001',
      source: BookingSource.tiktokLive,
      bookingDate: DateTime(2026, 12, 10, 19, 30),
      status: BookingStatus.active,
      notes: 'Contoh data booking lokal untuk produk Work Pants 874 Dickies.',
    ),
    Booking(
      id: 'book-002',
      bookingCode: 'BK-20261211-001',
      productId: 'prod-004',
      customerName: 'Contoh Pelanggan WA',
      customerPhone: '080000000002',
      source: BookingSource.whatsapp,
      bookingDate: DateTime(2026, 12, 11, 14, 15),
      status: BookingStatus.converted,
      notes: 'Contoh data booking yang sudah berstatus Converted.',
    ),
  ];
}

/// Kontrak layanan pengelolaan Booking agar UI terpisah dari logika bisnis & penyimpanan.
abstract class BookingService {
  bool get isLocalStorage;

  Future<List<Booking>> getBookings();

  Future<Booking?> getBookingById(String id);

  Future<Booking> createBooking({
    required String productId,
    required String customerName,
    required String customerPhone,
    required BookingSource source,
    String? notes,
    DateTime? bookingDate,
  });

  Future<Booking> updateBookingStatus({
    required String bookingId,
    required BookingStatus newStatus,
  });

  Future<Booking> cancelBooking(String bookingId);

  /// Menandai Booking sebagai Converted tanpa mengubah status produk.
  /// Status produk baru menjadi Sold setelah pembayaran dikonfirmasi.
  Future<Booking> markBookingAsConverted(String bookingId);

  Future<bool> hasActiveBookingForProduct(String productId);

  Future<List<Booking>> getBookingsByStatus(BookingStatus status);

  String generateBookingCode({DateTime? date});
}

/// Implementasi lokal [BookingService] yang terintegrasi dengan [ProductService].
/// Catatan: Belum terhubung ke REST API maupun database PostgreSQL.
class LocalBookingService implements BookingService {
  LocalBookingService({
    required this.productService,
    BookingStorage? storage,
    this.simulatedDelay = const Duration(milliseconds: 200),
  }) : _storage = storage ?? LocalBookingStorage();

  final ProductService productService;
  final BookingStorage _storage;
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
  Future<List<Booking>> getBookings() async {
    await _applyDelay();
    return _storage.readAll();
  }

  @override
  Future<Booking?> getBookingById(String id) async {
    await _applyDelay();
    if (id.trim().isEmpty) return null;
    return _storage.findById(id);
  }

  @override
  Future<List<Booking>> getBookingsByStatus(BookingStatus status) async {
    await _applyDelay();
    return _storage
        .readAll()
        .where((booking) => booking.status == status)
        .toList();
  }

  @override
  Future<bool> hasActiveBookingForProduct(String productId) async {
    final targetId = productId.trim();
    if (targetId.isEmpty) return false;
    return _storage.readAll().any(
      (booking) =>
          booking.productId == targetId &&
          booking.status == BookingStatus.active,
    );
  }

  @override
  String generateBookingCode({DateTime? date}) {
    final targetDate = date ?? DateTime.now();
    final year = targetDate.year.toString().padLeft(4, '0');
    final month = targetDate.month.toString().padLeft(2, '0');
    final day = targetDate.day.toString().padLeft(2, '0');
    final prefix = 'BK-$year$month$day-';

    var maxExistingSequence = 0;
    for (final booking in _storage.readAll()) {
      if (booking.bookingCode.startsWith(prefix)) {
        final suffix = booking.bookingCode.substring(prefix.length);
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
  Future<Booking> createBooking({
    required String productId,
    required String customerName,
    required String customerPhone,
    required BookingSource source,
    String? notes,
    DateTime? bookingDate,
  }) async {
    await Future<void>.delayed(simulatedDelay);

    final trimmedProductId = productId.trim();
    final trimmedName = customerName.trim();
    final trimmedPhone = customerPhone.trim();
    final trimmedNotes = notes?.trim();

    _validateBookingInput(
      productId: trimmedProductId,
      customerName: trimmedName,
      customerPhone: trimmedPhone,
    );

    final product = await _findProductById(trimmedProductId);
    if (product == null) {
      throw const BookingException('Produk tidak ditemukan.');
    }

    if (product.isArchived) {
      throw const BookingException(
        'Produk sudah diarsipkan dan tidak dapat dibooking.',
      );
    }

    if (product.status == ProductStatus.booked) {
      throw const BookingException(
        'Produk sudah berstatus Booked dan tidak dapat dipesan kembali.',
      );
    }
    if (product.status == ProductStatus.sold) {
      throw const BookingException(
        'Produk sudah berstatus Sold dan tidak dapat dibooking.',
      );
    }

    final alreadyActive = await hasActiveBookingForProduct(trimmedProductId);
    if (alreadyActive) {
      throw const BookingException('Produk ini sudah memiliki booking aktif.');
    }

    final effectiveDate = bookingDate ?? DateTime.now();
    final bookingCode = generateBookingCode(date: effectiveDate);
    final newBooking = Booking(
      id: 'book-${DateTime.now().microsecondsSinceEpoch}-$_sequenceCounter',
      bookingCode: bookingCode,
      productId: trimmedProductId,
      customerName: trimmedName,
      customerPhone: trimmedPhone,
      source: source,
      bookingDate: effectiveDate,
      status: BookingStatus.active,
      notes: (trimmedNotes == null || trimmedNotes.isEmpty)
          ? null
          : trimmedNotes,
    );

    // Perbarui status produk terlebih dahulu agar booking dan produk tetap konsisten.
    try {
      await productService.updateProduct(
        product.copyWith(status: ProductStatus.booked),
      );
    } catch (e) {
      throw BookingException(
        'Gagal memperbarui status produk saat membuat booking: $e',
      );
    }

    try {
      _storage.insert(newBooking);
    } catch (e) {
      // Rollback status produk jika penyimpanan booking gagal.
      await productService.updateProduct(
        product.copyWith(status: ProductStatus.available),
      );
      throw BookingException('Gagal menyimpan booking: $e');
    }

    return newBooking;
  }

  @override
  Future<Booking> updateBookingStatus({
    required String bookingId,
    required BookingStatus newStatus,
  }) async {
    await _applyDelay();

    final existing = _storage.findById(bookingId);
    if (existing == null) {
      throw const BookingException('Data booking tidak ditemukan.');
    }

    if (existing.status == BookingStatus.converted) {
      throw const BookingException(
        'Booking berstatus Converted sudah masuk proses pesanan dan tidak dapat diubah atau dibatalkan.',
      );
    }

    if (!existing.status.canTransitionTo(newStatus)) {
      throw BookingException(
        'Perubahan status dari ${existing.status.label} ke ${newStatus.label} tidak diizinkan.',
      );
    }

    final product = await _findProductById(existing.productId);
    if (product == null) {
      throw const BookingException('Produk terkait booking tidak ditemukan.');
    }

    final targetProductStatus = _resolveTargetProductStatus(newStatus);
    final updatedBooking = existing.copyWith(status: newStatus);

    try {
      await productService.updateProduct(
        product.copyWith(status: targetProductStatus),
      );
    } catch (e) {
      throw BookingException(
        'Gagal memperbarui status produk terkait booking: $e',
      );
    }

    try {
      _storage.replace(updatedBooking);
    } catch (e) {
      await productService.updateProduct(
        product.copyWith(status: product.status),
      );
      throw BookingException('Gagal memperbarui status booking: $e');
    }

    return updatedBooking;
  }

  @override
  Future<Booking> cancelBooking(String bookingId) {
    return updateBookingStatus(
      bookingId: bookingId,
      newStatus: BookingStatus.cancelled,
    );
  }

  @override
  Future<Booking> markBookingAsConverted(String bookingId) async {
    await _applyDelay();

    final existing = _storage.findById(bookingId);
    if (existing == null) {
      throw const BookingException('Data booking tidak ditemukan.');
    }

    if (existing.status == BookingStatus.converted) {
      throw const BookingException('Booking sudah berstatus Converted.');
    }

    if (!existing.status.canTransitionTo(BookingStatus.converted)) {
      throw BookingException(
        'Perubahan status dari ${existing.status.label} ke Converted tidak diizinkan.',
      );
    }

    final product = await _findProductById(existing.productId);
    if (product == null) {
      throw const BookingException('Produk terkait booking tidak ditemukan.');
    }

    // Status produk sengaja tidak diubah agar produk tidak otomatis Sold
    // sebelum pembayaran dikonfirmasi.
    final updatedBooking = existing.copyWith(status: BookingStatus.converted);

    try {
      _storage.replace(updatedBooking);
    } catch (e) {
      throw BookingException('Gagal menandai booking sebagai converted: $e');
    }

    return updatedBooking;
  }

  /// Jalur khusus pembatalan Order: membatalkan booking yang sudah converted
  /// karena Order unpaid dibatalkan. Tidak dipakai oleh aksi booking langsung.
  Future<Booking> adminCancelConvertedBooking(String bookingId) async {
    await _applyDelay();

    final existing = _storage.findById(bookingId);
    if (existing == null) {
      throw const BookingException(
        'Data booking tidak ditemukan di penyimpanan.',
      );
    }
    if (existing.status == BookingStatus.cancelled) {
      return existing;
    }

    final updated = existing.copyWith(status: BookingStatus.cancelled);
    _storage.replace(updated);
    return updated;
  }

  ProductStatus _resolveTargetProductStatus(BookingStatus bookingStatus) {
    switch (bookingStatus) {
      case BookingStatus.cancelled:
      case BookingStatus.expired:
        return ProductStatus.available;
      case BookingStatus.converted:
        return ProductStatus.sold;
      case BookingStatus.active:
        return ProductStatus.booked;
    }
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

  void _validateBookingInput({
    required String productId,
    required String customerName,
    required String customerPhone,
  }) {
    if (productId.isEmpty) {
      throw const BookingException('Produk wajib dipilih.');
    }
    if (customerName.isEmpty) {
      throw const BookingException('Nama pelanggan wajib diisi.');
    }
    final digitsOnly = customerPhone.replaceAll(RegExp(r'\D'), '');
    if (customerPhone.isEmpty || digitsOnly.length < 8) {
      throw const BookingException(
        'Nomor WhatsApp pelanggan tidak valid (minimal 8 digit).',
      );
    }
  }
}
