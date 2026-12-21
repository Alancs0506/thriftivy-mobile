import 'dart:typed_data';

import '../models/product.dart';
import '../models/user_role.dart';
import '../utils/product_image_helper.dart';

/// Exception khusus untuk operasi pengelolaan produk.
class ProductException implements Exception {
  final String message;

  const ProductException(this.message);

  @override
  String toString() => message;
}

/// Ringkasan jumlah produk berdasarkan status.
class ProductSummaryCounts {
  final int total;
  final int available;
  final int booked;
  final int sold;

  const ProductSummaryCounts({
    required this.total,
    required this.available,
    required this.booked,
    required this.sold,
  });
}

/// Ringkasan relasi transaksi untuk validasi hapus, arsip, dan aktifkan kembali produk.
class ProductTransactionRelations {
  final bool hasBookings;
  final bool hasActiveBooking;
  final bool hasOrders;
  final bool hasPendingOrder;
  final bool hasPaidOrder;
  final bool hasPayments;

  const ProductTransactionRelations({
    this.hasBookings = false,
    this.hasActiveBooking = false,
    this.hasOrders = false,
    this.hasPendingOrder = false,
    this.hasPaidOrder = false,
    this.hasPayments = false,
  });

  bool get hasAnyRelation => hasBookings || hasOrders || hasPayments;
}

/// Informasi kelayakan aksi hapus permanen, arsip, dan aktifkan kembali suatu produk.
/// Nilai dari backend Supabase berasal dari RPC `get_product_lifecycle_info`.
class ProductLifecycleInfo {
  final String productId;
  final bool isArchived;
  final ProductStatus status;
  final bool hasBookings;
  final bool hasActiveBooking;
  final bool hasOrders;
  final bool hasPendingOrder;
  final bool hasPaidOrder;
  final bool hasPayments;
  final bool hasTransactionRelation;
  final bool canDelete;
  final bool canArchive;
  final bool canRestore;
  final String? deleteBlockReason;
  final String? archiveBlockReason;
  final String? restoreBlockReason;

  const ProductLifecycleInfo({
    required this.productId,
    required this.isArchived,
    required this.status,
    required this.hasBookings,
    required this.hasActiveBooking,
    required this.hasOrders,
    required this.hasPendingOrder,
    required this.hasPaidOrder,
    required this.hasPayments,
    required this.hasTransactionRelation,
    required this.canDelete,
    required this.canArchive,
    required this.canRestore,
    this.deleteBlockReason,
    this.archiveBlockReason,
    this.restoreBlockReason,
  });

  factory ProductLifecycleInfo.fromRpc(Map<String, dynamic> map) {
    return ProductLifecycleInfo(
      productId: (map['product_id'] ?? '').toString(),
      isArchived: map['is_archived'] == true,
      status: ProductStatusX.fromString(map['status']?.toString()),
      hasBookings: map['has_bookings'] == true,
      hasActiveBooking: map['has_active_booking'] == true,
      hasOrders: map['has_orders'] == true,
      hasPendingOrder: map['has_pending_order'] == true,
      hasPaidOrder: map['has_paid_order'] == true,
      hasPayments: map['has_payments'] == true,
      hasTransactionRelation: map['has_transaction_relation'] == true,
      canDelete: map['can_delete'] == true,
      canArchive: map['can_archive'] == true,
      canRestore: map['can_restore'] == true,
      deleteBlockReason: map['delete_block_reason']?.toString(),
      archiveBlockReason: map['archive_block_reason']?.toString(),
      restoreBlockReason: map['restore_block_reason']?.toString(),
    );
  }
}

/// Kontrak layanan pengelolaan produk agar UI terpisah dari penyimpanan data.
/// Implementasi tersedia dalam bentuk penyimpanan lokal sementara ([LocalProductService])
/// maupun backend Supabase ([SupabaseProductService]).
abstract class ProductService {
  bool get isLocalStorage;

  Future<List<Product>> getProducts();

  Future<Product> addProduct(Product product, {UserRole? actorRole});

  Future<Product> updateProduct(Product product, {UserRole? actorRole});

  Future<ProductLifecycleInfo> getProductLifecycleInfo(
    String productId, {
    UserRole? actorRole,
  });

  Future<void> deleteProduct(String productId, {UserRole? actorRole});

  Future<Product> archiveProduct(String productId, {UserRole? actorRole});

  Future<Product> restoreProduct(String productId, {UserRole? actorRole});

  /// Mengunggah foto produk ke storage dan mengembalikan object key.
  Future<String> uploadProductImage({
    required String productId,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  });

  /// Menghapus foto produk dari storage (best-effort cleanup).
  Future<void> deleteProductImage(String objectKey);

  /// Mengubah object key storage menjadi URL yang dapat dimuat lintas perangkat.
  String? resolveProductImageUrl(String? imagePath);

  List<Product> filterProducts({
    required List<Product> products,
    String query = '',
    String? category,
    String? brand,
    ProductStatus? status,
    bool? isArchived,
  });

  ProductSummaryCounts calculateCounts(List<Product> products);

  bool isProductCodeTaken(String productCode, {String? excludeProductId});
}

/// Callback async untuk memeriksa relasi booking/order/pembayaran pada mode lokal.
typedef ProductRelationChecker = Future<ProductTransactionRelations> Function(
  String productId,
);

/// Penyimpanan lokal sementara di memori untuk pengelolaan produk Thriftivy.
/// Catatan: Belum terhubung ke REST API maupun database PostgreSQL.
class LocalProductService implements ProductService {
  LocalProductService({
    this.simulatedDelay = const Duration(milliseconds: 250),
    List<Product>? initialProducts,
    this._relationChecker,
  }) : _products = List<Product>.from(initialProducts ?? _seedProducts);

  final Duration simulatedDelay;
  final List<Product> _products;
  ProductRelationChecker? _relationChecker;

  /// Menghubungkan pemeriksa relasi lokal (booking/order/payment) tanpa
  /// menciptakan ketergantungan sirkular antar constructor service.
  void attachRelationChecker(ProductRelationChecker checker) {
    _relationChecker = checker;
  }

  @override
  bool get isLocalStorage => true;

  Future<void> _applyDelay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  Future<ProductTransactionRelations> _checkRelations(String productId) async {
    final checker = _relationChecker;
    if (checker == null) {
      return const ProductTransactionRelations();
    }
    return checker(productId);
  }

  ProductLifecycleInfo _buildLifecycleInfo({
    required Product product,
    required ProductTransactionRelations relations,
    UserRole? actorRole,
  }) {
    final isOwner = actorRole == null || actorRole == UserRole.owner;
    final canDeleteRole = actorRole == null || actorRole.canDeleteProduct;
    final canRestoreRole = actorRole == null || actorRole.canRestoreProduct;
    final hasTxRelation = relations.hasAnyRelation;

    String? deleteReason;
    if (!canDeleteRole) {
      deleteReason =
          'Akses ditolak: hanya Owner atau Admin aktif yang dapat menghapus produk.';
    } else if (product.isArchived) {
      deleteReason =
          'Produk yang sedang diarsipkan tidak dapat dihapus permanen. Aktifkan kembali terlebih dahulu jika tidak memiliki riwayat transaksi.';
    } else if (relations.hasActiveBooking) {
      deleteReason = 'Produk masih memiliki booking aktif. Selesaikan atau batalkan booking terlebih dahulu.';
    } else if (relations.hasPendingOrder) {
      deleteReason = 'Produk masih memiliki pesanan yang menunggu pembayaran.';
    } else if (hasTxRelation) {
      deleteReason = isOwner
          ? 'Produk sudah memiliki riwayat booking atau transaksi sehingga tidak dapat dihapus permanen. Gunakan fitur Arsipkan Produk.'
          : 'Akses ditolak: Admin tidak dapat menghapus produk yang memiliki riwayat booking, order, atau pembayaran. Gunakan fitur Arsipkan Produk agar riwayat tetap tersimpan.';
    } else if (product.status != ProductStatus.available) {
      deleteReason = 'Hanya produk berstatus Available tanpa riwayat transaksi yang dapat dihapus permanen.';
    }

    String? archiveReason;
    if (product.isArchived) {
      archiveReason = 'Produk sudah berada di arsip.';
    } else if (relations.hasActiveBooking) {
      archiveReason = 'Produk masih memiliki booking aktif. Selesaikan atau batalkan booking terlebih dahulu.';
    } else if (relations.hasPendingOrder) {
      archiveReason = 'Produk masih memiliki pesanan yang menunggu pembayaran.';
    } else if (product.status == ProductStatus.booked) {
      archiveReason = 'Produk berstatus Booked tidak dapat diarsipkan sebelum booking diselesaikan atau dibatalkan.';
    }

    String? restoreReason;
    if (!canRestoreRole) {
      restoreReason =
          'Akses ditolak: hanya Owner atau Admin aktif yang dapat mengaktifkan kembali produk arsip.';
    } else if (!product.isArchived) {
      restoreReason = 'Produk tidak sedang diarsipkan.';
    } else if (relations.hasActiveBooking) {
      restoreReason = 'Produk masih memiliki booking aktif.';
    } else if (relations.hasPendingOrder) {
      restoreReason = 'Produk masih memiliki pesanan yang menunggu pembayaran.';
    } else if (relations.hasPaidOrder || product.status == ProductStatus.sold) {
      restoreReason = 'Produk berstatus Sold (stok tunggal sudah terjual) tidak dapat diaktifkan kembali untuk dijual.';
    } else if (product.status != ProductStatus.available) {
      restoreReason = 'Produk hanya dapat diaktifkan kembali jika status stoknya Available.';
    } else if (product.sellingPrice <= 0) {
      restoreReason =
          'Harga jual produk harus lebih dari 0 sebelum diaktifkan kembali.';
    }

    return ProductLifecycleInfo(
      productId: product.id,
      isArchived: product.isArchived,
      status: product.status,
      hasBookings: relations.hasBookings,
      hasActiveBooking: relations.hasActiveBooking,
      hasOrders: relations.hasOrders,
      hasPendingOrder: relations.hasPendingOrder,
      hasPaidOrder: relations.hasPaidOrder,
      hasPayments: relations.hasPayments,
      hasTransactionRelation: hasTxRelation,
      canDelete: deleteReason == null,
      canArchive: archiveReason == null,
      canRestore: restoreReason == null,
      deleteBlockReason: deleteReason,
      archiveBlockReason: archiveReason,
      restoreBlockReason: restoreReason,
    );
  }

  @override
  Future<List<Product>> getProducts() async {
    await _applyDelay();
    final result = List<Product>.from(_products)
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  @override
  Future<Product> addProduct(Product product, {UserRole? actorRole}) async {
    await _applyDelay();
    final normalizedCode = product.productCode.trim();
    if (isProductCodeTaken(normalizedCode)) {
      throw ProductException(
        'Kode produk "$normalizedCode" sudah digunakan. Gunakan kode yang unik.',
      );
    }

    // Penegakan role: Admin tidak dapat mengisi harga modal.
    final safePurchasePrice =
        (actorRole != null && !actorRole.canEditPurchasePrice)
        ? 0
        : product.purchasePrice;

    final newProduct = product.copyWith(
      id: product.id.isEmpty
          ? 'prod-${DateTime.now().microsecondsSinceEpoch}'
          : product.id,
      productCode: normalizedCode,
      purchasePrice: safePurchasePrice,
      isArchived: false,
      clearArchivedMeta: true,
    );
    _products.insert(0, newProduct);
    return newProduct;
  }

  @override
  Future<Product> updateProduct(Product product, {UserRole? actorRole}) async {
    await _applyDelay();
    final index = _products.indexWhere((item) => item.id == product.id);
    if (index == -1) {
      throw const ProductException('Produk tidak ditemukan.');
    }

    final normalizedCode = product.productCode.trim();
    if (isProductCodeTaken(normalizedCode, excludeProductId: product.id)) {
      throw ProductException(
        'Kode produk "$normalizedCode" sudah digunakan oleh produk lain.',
      );
    }

    // Penegakan role: jika bukan Owner, pertahankan harga modal yang sudah ada.
    // Status arsip juga dipertahankan agar tidak berubah lewat edit biasa.
    final existing = _products[index];
    final safePurchasePrice =
        (actorRole != null && !actorRole.canEditPurchasePrice)
        ? existing.purchasePrice
        : product.purchasePrice;

    final updated = product.copyWith(
      productCode: normalizedCode,
      purchasePrice: safePurchasePrice,
      isArchived: existing.isArchived,
      archivedAt: existing.archivedAt,
      archivedBy: existing.archivedBy,
    );
    _products[index] = updated;
    return updated;
  }

  @override
  Future<ProductLifecycleInfo> getProductLifecycleInfo(
    String productId, {
    UserRole? actorRole,
  }) async {
    await _applyDelay();
    final index = _products.indexWhere((item) => item.id == productId);
    if (index == -1) {
      throw const ProductException('Produk tidak ditemukan.');
    }
    final relations = await _checkRelations(productId);
    return _buildLifecycleInfo(
      product: _products[index],
      relations: relations,
      actorRole: actorRole,
    );
  }

  @override
  Future<void> deleteProduct(String productId, {UserRole? actorRole}) async {
    await _applyDelay();
    if (actorRole != null && !actorRole.canDeleteProduct) {
      throw const ProductException(
        'Akses ditolak: hanya Owner atau Admin aktif yang dapat menghapus produk.',
      );
    }

    final index = _products.indexWhere((item) => item.id == productId);
    if (index == -1) {
      throw const ProductException(
        'Produk gagal dihapus karena tidak ditemukan.',
      );
    }

    final product = _products[index];
    final relations = await _checkRelations(productId);
    final info = _buildLifecycleInfo(
      product: product,
      relations: relations,
      actorRole: actorRole,
    );
    if (!info.canDelete) {
      throw ProductException(
        info.deleteBlockReason ?? 'Produk tidak dapat dihapus permanen.',
      );
    }

    _products.removeAt(index);
  }

  @override
  Future<Product> archiveProduct(
    String productId, {
    UserRole? actorRole,
  }) async {
    await _applyDelay();
    final index = _products.indexWhere((item) => item.id == productId);
    if (index == -1) {
      throw const ProductException('Produk tidak ditemukan.');
    }

    final product = _products[index];
    final relations = await _checkRelations(productId);
    final info = _buildLifecycleInfo(
      product: product,
      relations: relations,
      actorRole: actorRole,
    );
    if (!info.canArchive) {
      throw ProductException(
        info.archiveBlockReason ?? 'Produk tidak dapat diarsipkan.',
      );
    }

    // Status stok (Available/Sold) dan riwayat transaksi tidak diubah.
    final archived = product.copyWith(
      isArchived: true,
      archivedAt: DateTime.now(),
      archivedBy: actorRole?.name,
    );
    _products[index] = archived;
    return archived;
  }

  @override
  Future<Product> restoreProduct(
    String productId, {
    UserRole? actorRole,
  }) async {
    await _applyDelay();
    if (actorRole != null && !actorRole.canRestoreProduct) {
      throw const ProductException(
        'Akses ditolak: hanya Owner atau Admin aktif yang dapat mengaktifkan kembali produk arsip.',
      );
    }

    final index = _products.indexWhere((item) => item.id == productId);
    if (index == -1) {
      throw const ProductException('Produk tidak ditemukan.');
    }

    final product = _products[index];
    final relations = await _checkRelations(productId);
    final info = _buildLifecycleInfo(
      product: product,
      relations: relations,
      actorRole: actorRole,
    );
    if (!info.canRestore) {
      throw ProductException(
        info.restoreBlockReason ?? 'Produk tidak dapat diaktifkan kembali.',
      );
    }

    final restored = product.copyWith(
      isArchived: false,
      clearArchivedMeta: true,
    );
    _products[index] = restored;
    return restored;
  }

  @override
  List<Product> filterProducts({
    required List<Product> products,
    String query = '',
    String? category,
    String? brand,
    ProductStatus? status,
    bool? isArchived,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    return products.where((product) {
      final matchesArchive =
          isArchived == null || product.isArchived == isArchived;
      final matchesQuery =
          normalizedQuery.isEmpty ||
          product.productName.toLowerCase().contains(normalizedQuery) ||
          product.productCode.toLowerCase().contains(normalizedQuery);
      final matchesCategory =
          category == null ||
          category.isEmpty ||
          product.category.toLowerCase() == category.toLowerCase();
      final matchesBrand =
          brand == null ||
          brand.isEmpty ||
          product.brand.toLowerCase() == brand.toLowerCase();
      final matchesStatus = status == null || product.status == status;

      return matchesArchive &&
          matchesQuery &&
          matchesCategory &&
          matchesBrand &&
          matchesStatus;
    }).toList();
  }

  @override
  ProductSummaryCounts calculateCounts(List<Product> products) {
    var available = 0;
    var booked = 0;
    var sold = 0;

    for (final item in products) {
      switch (item.status) {
        case ProductStatus.available:
          available++;
        case ProductStatus.booked:
          booked++;
        case ProductStatus.sold:
          sold++;
      }
    }

    return ProductSummaryCounts(
      total: products.length,
      available: available,
      booked: booked,
      sold: sold,
    );
  }

  @override
  bool isProductCodeTaken(String productCode, {String? excludeProductId}) {
    final target = productCode.trim().toLowerCase();
    if (target.isEmpty) return false;
    return _products.any(
      (item) =>
          item.productCode.trim().toLowerCase() == target &&
          item.id != excludeProductId,
    );
  }

  @override
  Future<String> uploadProductImage({
    required String productId,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  }) async {
    await _applyDelay();
    final mime = contentType ?? ProductImageHelper.detectContentType(fileName) ?? 'image/jpeg';
    return ProductImageHelper.buildProductImageObjectKey(
      productId: productId,
      contentType: mime,
    );
  }

  @override
  Future<void> deleteProductImage(String objectKey) async {
    // Mode lokal tidak menyimpan objek di server.
  }

  @override
  String? resolveProductImageUrl(String? imagePath) {
    return ProductImageHelper.resolveProductImageUrl(imagePath);
  }

  static final List<Product> _seedProducts = [
    Product(
      id: 'prod-001',
      productCode: 'TF-BJ-001',
      productName: 'Kemeja Flanel Kotak Uniqlo',
      brand: 'Uniqlo',
      category: 'Baju',
      size: 'L',
      color: 'Merah Marun / Hitam',
      condition: '9/10 - Mulus',
      description: 'Kemeja flanel bahan katun lembut, warna masih pekat, kancing lengkap tanpa sobek.',
      purchasePrice: 55000,
      sellingPrice: 115000,
      status: ProductStatus.available,
      createdAt: DateTime(2026, 12, 10, 9, 30),
    ),
    Product(
      id: 'prod-002',
      productCode: 'TF-CL-002',
      productName: 'Work Pants 874 Dickies',
      brand: 'Dickies',
      category: 'Celana',
      size: '32',
      color: 'Khaki',
      condition: '9/10 - Bagus',
      description: 'Celana kerja Dickies 874 potongan straight, resleting lancar, cocok untuk casual.',
      purchasePrice: 95000,
      sellingPrice: 185000,
      status: ProductStatus.booked,
      createdAt: DateTime(2026, 12, 10, 14, 15),
    ),
    Product(
      id: 'prod-003',
      productCode: 'TF-BJ-003',
      productName: 'Polo Shirt Pique Fred Perry',
      brand: 'Fred Perry',
      category: 'Baju',
      size: 'M',
      color: 'Navy',
      condition: '8.5/10 - Terawat',
      description: 'Polo shirt klasik dengan bordir laurel wreath rapi di dada kiri, kerah masih kaku.',
      purchasePrice: 80000,
      sellingPrice: 165000,
      status: ProductStatus.available,
      createdAt: DateTime(2026, 12, 11, 10, 0),
    ),
    Product(
      id: 'prod-004',
      productCode: 'TF-CL-004',
      productName: 'Double Knee Carpenter Carhartt',
      brand: 'Carhartt',
      category: 'Celana',
      size: '34',
      color: 'Cokelat Tua',
      condition: '8/10 - Vintage Fading',
      description: 'Celana carpenter kanvas tebal khas Carhartt dengan fading natural yang rapi.',
      purchasePrice: 130000,
      sellingPrice: 245000,
      status: ProductStatus.sold,
      createdAt: DateTime(2026, 12, 11, 13, 45),
    ),
    Product(
      id: 'prod-005',
      productCode: 'TF-BJ-005',
      productName: 'Cardigan Rajut Lacoste',
      brand: 'Lacoste',
      category: 'Baju',
      size: 'L',
      color: 'Cream',
      condition: '9/10 - Mulus',
      description:
          'Cardigan rajut ringan warna cream hangat, nyaman dipakai harian.',
      purchasePrice: 90000,
      sellingPrice: 175000,
      status: ProductStatus.available,
      createdAt: DateTime(2026, 12, 11, 16, 20),
    ),
    Product(
      id: 'prod-006',
      productCode: 'TF-CL-006',
      productName: 'Pleated Trouser Zara',
      brand: 'Zara',
      category: 'Celana',
      size: '30',
      color: 'Hitam',
      condition: '9.5/10 - Like New',
      description: 'Celana bahan lipit rapi gaya smart casual, jahitan utuh dan tidak berbulu.',
      purchasePrice: 75000,
      sellingPrice: 150000,
      status: ProductStatus.available,
      createdAt: DateTime(2026, 12, 12, 8, 0),
    ),
  ];
}
