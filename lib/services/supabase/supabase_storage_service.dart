import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../utils/product_image_helper.dart';
import '../product_service.dart';

/// Integrasi Supabase Storage untuk foto produk dan aset toko.
///
/// Yang disimpan ke database adalah object key (path di dalam bucket),
/// bukan path lokal perangkat. Pemanggil membaca bytes gambar (mis. dari
/// `XFile.readAsBytes()` milik image_picker) lalu mengunggahnya di sini.
class SupabaseStorageService {
  SupabaseStorageService(this._client);

  final sb.SupabaseClient _client;

  static const String productBucket = ProductImageHelper.productImagesBucket;
  static const String storeBucket = 'store-assets';

  Future<String> uploadProductImage({
    required String productId,
    required Uint8List bytes,
    String? fileName,
    String? contentType,
  }) async {
    if (bytes.isEmpty) {
      throw const ProductException('File foto produk kosong atau gagal dibaca.');
    }

    if (bytes.lengthInBytes > ProductImageHelper.maxImageBytes) {
      throw const ProductException('Ukuran foto produk maksimal 5 MB.');
    }

    final resolvedMime = (contentType?.trim().toLowerCase().isNotEmpty ?? false)
        ? contentType!.trim().toLowerCase()
        : (ProductImageHelper.detectContentType(fileName) ?? 'image/jpeg');

    if (!ProductImageHelper.allowedContentTypes.contains(resolvedMime)) {
      throw const ProductException(
        'Format foto produk harus JPG, PNG, atau WebP.',
      );
    }

    final objectKey = ProductImageHelper.buildProductImageObjectKey(
      productId: productId,
      contentType: resolvedMime,
    );

    try {
      await _client.storage
          .from(productBucket)
          .uploadBinary(
            objectKey,
            bytes,
            fileOptions: sb.FileOptions(
              contentType: resolvedMime,
              upsert: false,
            ),
          );
      return objectKey;
    } on sb.StorageException catch (e) {
      final code = e.statusCode?.toString();
      if (code == '401' || code == '403') {
        throw const ProductException(
          'Anda tidak memiliki izin untuk mengunggah foto produk.',
        );
      }
      throw ProductException('Gagal mengunggah foto produk: ${e.message}');
    } on sb.PostgrestException catch (e) {
      if (e.code == '42501') {
        throw const ProductException(
          'Anda tidak memiliki izin untuk mengunggah foto produk.',
        );
      }
      throw ProductException('Gagal mengunggah foto produk: ${e.message}');
    } catch (e) {
      if (e is ProductException) rethrow;
      throw ProductException('Gagal mengunggah foto produk: $e');
    }
  }

  String? productImageUrl(String? objectKey) =>
      ProductImageHelper.resolveProductImageUrl(objectKey, client: _client);

  Future<void> deleteProductImage(String objectKey) async {
    if (!ProductImageHelper.isStorageObjectKey(objectKey)) return;
    final cleanKey = ProductImageHelper.normalizeObjectKey(objectKey);
    if (cleanKey.isEmpty) return;
    await _client.storage.from(productBucket).remove([cleanKey]);
  }

  Future<String> uploadStoreAsset({
    required Uint8List bytes,
    required String fileName,
    String contentType = 'image/png',
  }) async {
    await _client.storage
        .from(storeBucket)
        .uploadBinary(
          fileName,
          bytes,
          fileOptions: sb.FileOptions(contentType: contentType, upsert: true),
        );
    return fileName;
  }

  String storeAssetUrl(String objectKey) =>
      _client.storage.from(storeBucket).getPublicUrl(objectKey);
}
