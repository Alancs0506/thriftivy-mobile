import '../models/product.dart';
import '../models/user_role.dart';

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

/// Kontrak layanan pengelolaan produk agar UI terpisah dari penyimpanan data.
/// Implementasi saat ini menggunakan penyimpanan lokal sementara ([LocalProductService])
/// dan dirancang agar mudah diganti dengan REST API pada tahap selanjutnya.
abstract class ProductService {
  bool get isLocalStorage;

  Future<List<Product>> getProducts();

  Future<Product> addProduct(Product product, {UserRole? actorRole});

  Future<Product> updateProduct(Product product, {UserRole? actorRole});

  Future<void> deleteProduct(String productId);

  List<Product> filterProducts({
    required List<Product> products,
    String query = '',
    String? category,
    String? brand,
    ProductStatus? status,
  });

  ProductSummaryCounts calculateCounts(List<Product> products);

  bool isProductCodeTaken(String productCode, {String? excludeProductId});
}

/// Penyimpanan lokal sementara di memori untuk pengelolaan produk Thriftivy.
/// Catatan: Belum terhubung ke REST API maupun database PostgreSQL.
class LocalProductService implements ProductService {
  LocalProductService({
    this.simulatedDelay = const Duration(milliseconds: 250),
    List<Product>? initialProducts,
  }) : _products = List<Product>.from(initialProducts ?? _seedProducts);

  final Duration simulatedDelay;
  final List<Product> _products;

  @override
  bool get isLocalStorage => true;

  Future<void> _applyDelay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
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
    );
    _products.insert(0, newProduct);
    return newProduct;
  }

  @override
  Future<Product> updateProduct(Product product, {UserRole? actorRole}) async {
    await _applyDelay();
    final index = _products.indexWhere((item) => item.id == product.id);
    if (index == -1) {
      throw const ProductException(
        'Produk tidak ditemukan pada penyimpanan lokal.',
      );
    }

    final normalizedCode = product.productCode.trim();
    if (isProductCodeTaken(normalizedCode, excludeProductId: product.id)) {
      throw ProductException(
        'Kode produk "$normalizedCode" sudah digunakan oleh produk lain.',
      );
    }

    // Penegakan role: jika bukan Owner, pertahankan harga modal yang sudah ada.
    final existing = _products[index];
    final safePurchasePrice =
        (actorRole != null && !actorRole.canEditPurchasePrice)
        ? existing.purchasePrice
        : product.purchasePrice;

    final updated = product.copyWith(
      productCode: normalizedCode,
      purchasePrice: safePurchasePrice,
    );
    _products[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteProduct(String productId) async {
    await _applyDelay();
    final initialLength = _products.length;
    _products.removeWhere((item) => item.id == productId);
    if (_products.length == initialLength) {
      throw const ProductException(
        'Produk gagal dihapus karena tidak ditemukan.',
      );
    }
  }

  @override
  List<Product> filterProducts({
    required List<Product> products,
    String query = '',
    String? category,
    String? brand,
    ProductStatus? status,
  }) {
    final normalizedQuery = query.trim().toLowerCase();
    return products.where((product) {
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

      return matchesQuery && matchesCategory && matchesBrand && matchesStatus;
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
