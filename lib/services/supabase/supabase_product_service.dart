import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../models/product.dart';
import '../../models/user_role.dart';
import '../../utils/product_image_helper.dart';
import '../product_service.dart';
import 'supabase_mappers.dart';
import 'supabase_storage_service.dart';

/// Implementasi [ProductService] memakai PostgREST (`/rest/v1/products`) untuk
/// operasi baca/tulis katalog, [SupabaseStorageService] untuk unggah/resolusi
/// foto produk di bucket `product-images`, serta RPC tervalidasi untuk hapus
/// permanen, arsipkan, dan aktifkan kembali produk.
///
/// Harga modal tidak ada di tabel `products`; ia diambil/ditulis melalui
/// `product_costs` yang RLS-nya Owner-only. Untuk Admin, pengambilan biaya
/// dikembalikan kosong oleh RLS sehingga `purchasePrice` bernilai 0.
class SupabaseProductService implements ProductService {
  SupabaseProductService(
    this._client, {
    SupabaseStorageService? storageService,
  }) : _storageService = storageService ?? SupabaseStorageService(_client);

  final sb.SupabaseClient _client;
  final SupabaseStorageService _storageService;

  static const String _table = 'products';
  static const String _costTable = 'product_costs';

  @override
  bool get isLocalStorage => false;

  @override
  Future<List<Product>> getProducts() async {
    final rows = await _client
        .from(_table)
        .select()
        .order('created_at', ascending: false);

    final costByProduct = await _fetchCosts();

    return (rows as List).map((raw) {
      final row = Map<String, dynamic>.from(raw as Map);
      final camel = rowToCamel(row);
      final productId = camel['id']?.toString();
      if (productId != null && costByProduct.containsKey(productId)) {
        camel['purchasePrice'] = costByProduct[productId];
      }
      return Product.fromJson(camel);
    }).toList();
  }

  Future<Map<String, int>> _fetchCosts() async {
    final result = <String, int>{};
    try {
      final rows = await _client.from(_costTable).select();
      for (final raw in rows as List) {
        final m = Map<String, dynamic>.from(raw as Map);
        final pid = m['product_id']?.toString();
        final price = (m['purchase_price'] as num?)?.toInt() ?? 0;
        if (pid != null) result[pid] = price;
      }
    } on sb.PostgrestException {
      // Admin ditolak RLS pada product_costs: kembalikan peta kosong.
      return {};
    }
    return result;
  }

  @override
  Future<Product> addProduct(Product product, {UserRole? actorRole}) async {
    final isOwner = actorRole?.canEditPurchasePrice ?? false;
    try {
      final inserted = await _client
          .from(_table)
          .insert(_productPayload(product))
          .select()
          .single();

      final row = Map<String, dynamic>.from(inserted as Map);
      final productId = row['id'].toString();

      if (isOwner) {
        await _upsertCost(productId, product.purchasePrice);
      }

      final camel = rowToCamel(row);
      if (isOwner) camel['purchasePrice'] = product.purchasePrice;
      return Product.fromJson(camel);
    } on sb.PostgrestException catch (e) {
      throw ProductException(_friendlyError(e));
    }
  }

  @override
  Future<Product> updateProduct(Product product, {UserRole? actorRole}) async {
    final isOwner = actorRole?.canEditPurchasePrice ?? false;
    try {
      String? previousImagePath;
      try {
        final existingRow = await _client
            .from(_table)
            .select('image_path')
            .eq('id', product.id)
            .maybeSingle();
        if (existingRow != null) {
          previousImagePath =
              Map<String, dynamic>.from(existingRow as Map)['image_path']
                  ?.toString();
        }
      } on sb.PostgrestException {
        previousImagePath = null;
      }

      final updated = await _client
          .from(_table)
          .update(_productPayload(product))
          .eq('id', product.id)
          .select()
          .single();

      final row = Map<String, dynamic>.from(updated as Map);

      if (isOwner) {
        await _upsertCost(product.id, product.purchasePrice);
      }

      // Hapus objek lama hanya SETELAH database berhasil diperbarui, dan hanya
      // jika berupa object key Storage yang tidak dipakai produk lain.
      final newImagePath = row['image_path']?.toString();
      await _cleanupUnusedImage(
        previousImagePath: previousImagePath,
        newImagePath: newImagePath,
        excludeProductId: product.id,
      );

      final camel = rowToCamel(row);
      if (isOwner) camel['purchasePrice'] = product.purchasePrice;
      return Product.fromJson(camel);
    } on sb.PostgrestException catch (e) {
      throw ProductException(_friendlyError(e));
    }
  }

  Future<void> _cleanupUnusedImage({
    required String? previousImagePath,
    required String? newImagePath,
    required String excludeProductId,
  }) async {
    final oldKey = previousImagePath?.trim();
    final newKey = newImagePath?.trim();
    if (oldKey == null ||
        oldKey.isEmpty ||
        oldKey == newKey ||
        !ProductImageHelper.isStorageObjectKey(oldKey)) {
      return;
    }

    try {
      final stillUsed = await _client
          .from(_table)
          .select('id')
          .eq('image_path', oldKey)
          .neq('id', excludeProductId)
          .limit(1);
      if ((stillUsed as List).isEmpty) {
        await _storageService.deleteProductImage(oldKey);
      }
    } catch (_) {
      // Cleanup bersifat best-effort agar kegagalan hapus file lama tidak
      // menggagalkan pembaruan database yang sudah berhasil.
    }
  }

  @override
  Future<ProductLifecycleInfo> getProductLifecycleInfo(
    String productId, {
    UserRole? actorRole,
  }) async {
    try {
      final result = await _client.rpc(
        'get_product_lifecycle_info',
        params: {'p_product_id': productId},
      );
      return ProductLifecycleInfo.fromRpc(
        Map<String, dynamic>.from(result as Map),
      );
    } on sb.PostgrestException catch (e) {
      throw ProductException(_friendlyError(e));
    }
  }

  @override
  Future<void> deleteProduct(String productId, {UserRole? actorRole}) async {
    // Penegakan berlapis: validasi UI/service dan RPC tervalidasi di database.
    if (actorRole != null && !actorRole.canDeleteProduct) {
      throw const ProductException(
        'Akses ditolak: hanya Owner atau Admin aktif yang dapat menghapus produk.',
      );
    }
    try {
      await _client.rpc(
        'delete_product',
        params: {'p_product_id': productId},
      );
    } on sb.PostgrestException catch (e) {
      throw ProductException(_friendlyError(e));
    }
  }

  @override
  Future<Product> archiveProduct(
    String productId, {
    UserRole? actorRole,
  }) async {
    try {
      final result = await _client.rpc(
        'archive_product',
        params: {'p_product_id': productId},
      );
      final camel = rowToCamel(Map<String, dynamic>.from(result as Map));
      if (actorRole?.canViewPurchasePrice ?? false) {
        final cost = await _fetchCostForProduct(productId);
        if (cost != null) camel['purchasePrice'] = cost;
      }
      return Product.fromJson(camel);
    } on sb.PostgrestException catch (e) {
      throw ProductException(_friendlyError(e));
    }
  }

  @override
  Future<Product> restoreProduct(
    String productId, {
    UserRole? actorRole,
  }) async {
    if (actorRole != null && !actorRole.canRestoreProduct) {
      throw const ProductException(
        'Akses ditolak: hanya Owner atau Admin aktif yang dapat mengaktifkan kembali produk arsip.',
      );
    }
    try {
      final result = await _client.rpc(
        'restore_product',
        params: {'p_product_id': productId},
      );
      final camel = rowToCamel(Map<String, dynamic>.from(result as Map));
      if (actorRole?.canViewPurchasePrice ?? false) {
        final cost = await _fetchCostForProduct(productId);
        if (cost != null) camel['purchasePrice'] = cost;
      }
      return Product.fromJson(camel);
    } on sb.PostgrestException catch (e) {
      throw ProductException(_friendlyError(e));
    }
  }

  Future<int?> _fetchCostForProduct(String productId) async {
    try {
      final row = await _client
          .from(_costTable)
          .select('purchase_price')
          .eq('product_id', productId)
          .maybeSingle();
      if (row == null) return null;
      return (Map<String, dynamic>.from(row as Map)['purchase_price'] as num?)
          ?.toInt();
    } on sb.PostgrestException {
      return null;
    }
  }

  Future<void> _upsertCost(String productId, int purchasePrice) async {
    await _client.from(_costTable).upsert({
      'product_id': productId,
      'purchase_price': purchasePrice,
      'updated_by': _client.auth.currentUser?.id,
    }, onConflict: 'product_id');
  }

  /// Payload edit/tambah katalog. Sengaja TIDAK menyertakan `is_archived`,
  /// `archived_at`, atau `archived_by` karena kolom tersebut dijaga trigger DB
  /// dan hanya diubah melalui RPC `archive_product` / `restore_product`.
  ///
  /// Menolak penyimpanan `blob:`, `file:`, `content:`, maupun path lokal
  /// perangkat ke `public.products.image_path`.
  Map<String, dynamic> _productPayload(Product product) {
    final rawImagePath = product.imagePath?.trim();
    if (rawImagePath != null &&
        rawImagePath.isNotEmpty &&
        ProductImageHelper.isNonPersistentImagePath(rawImagePath)) {
      throw const ProductException(
        'Foto produk masih berupa URL sementara (blob:) atau path lokal perangkat dan belum diunggah ke Supabase Storage. Silakan pilih ulang foto dari galeri.',
      );
    }

    final normalizedImagePath = (rawImagePath == null || rawImagePath.isEmpty)
        ? null
        : (ProductImageHelper.isStorageObjectKey(rawImagePath)
              ? ProductImageHelper.normalizeObjectKey(rawImagePath)
              : rawImagePath);

    return {
      'product_code': product.productCode.trim(),
      'product_name': product.productName,
      'brand': product.brand,
      'category': product.category,
      'size': product.size,
      'color': product.color,
      'condition': product.condition,
      'description': product.description,
      'selling_price': product.sellingPrice,
      'image_path': normalizedImagePath,
      'status': product.status.name,
    };
  }

  String _friendlyError(sb.PostgrestException e) {
    final msg = e.message.trim();
    switch (e.code) {
      case '23505':
        return 'Kode produk sudah digunakan atau terjadi data ganda.';
      case '23503':
        if (msg.toLowerCase().contains('arsip') ||
            msg.toLowerCase().contains('riwayat')) {
          return msg;
        }
        return 'Produk sudah memiliki riwayat booking atau transaksi sehingga tidak dapat dihapus permanen. Gunakan fitur Arsipkan Produk.';
      case '42501':
        final lower = msg.toLowerCase();
        if (lower.contains('akses ditolak') ||
            lower.contains('hanya owner') ||
            lower.contains('admin tidak dapat') ||
            lower.contains('archive_product') ||
            lower.contains('restore_product') ||
            lower.contains('delete_product')) {
          return msg;
        }
        return 'Anda tidak memiliki izin untuk operasi ini.';
      default:
        return msg;
    }
  }

  // --- Filter & hitungan dilakukan di klien (sama seperti layanan lokal). ---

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

  /// Pada backend Supabase, keunikan kode ditegakkan oleh constraint UNIQUE dan
  /// error 23505 ditangkap saat simpan. Pengecekan sinkron pra-simpan tidak dapat
  /// melakukan query async, sehingga mengembalikan false; duplikat tetap ditolak DB.
  @override
  bool isProductCodeTaken(String productCode, {String? excludeProductId}) {
    return false;
  }

  @override
  Future<String> uploadProductImage({
    required String productId,
    required Uint8List bytes,
    required String fileName,
    String? contentType,
  }) {
    return _storageService.uploadProductImage(
      productId: productId,
      bytes: bytes,
      fileName: fileName,
      contentType: contentType,
    );
  }

  @override
  Future<void> deleteProductImage(String objectKey) {
    return _storageService.deleteProductImage(objectKey);
  }

  @override
  String? resolveProductImageUrl(String? imagePath) {
    return _storageService.productImageUrl(imagePath);
  }
}
