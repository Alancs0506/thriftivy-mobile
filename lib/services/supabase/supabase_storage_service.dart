import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Integrasi Supabase Storage untuk foto produk dan aset toko.
///
/// Yang disimpan ke database adalah object key (path di dalam bucket),
/// bukan path lokal perangkat. Pemanggil membaca bytes gambar (mis. dari
/// `XFile.readAsBytes()` milik image_picker) lalu mengunggahnya di sini.
///
/// Catatan: alur UI form produk belum diubah pada tahap ini agar fitur lokal
/// yang ada tetap berjalan; service ini siap dipakai saat pengunggahan
/// dihubungkan ke form.
class SupabaseStorageService {
  SupabaseStorageService(this._client);

  final sb.SupabaseClient _client;

  static const String productBucket = 'product-images';
  static const String storeBucket = 'store-assets';

  Future<String> uploadProductImage({
    required String productId,
    required Uint8List bytes,
    String? fileName,
    String contentType = 'image/jpeg',
  }) async {
    final objectKey =
        fileName ?? '$productId/${DateTime.now().millisecondsSinceEpoch}.jpg';

    await _client.storage
        .from(productBucket)
        .uploadBinary(
          objectKey,
          bytes,
          fileOptions: sb.FileOptions(contentType: contentType, upsert: true),
        );

    return objectKey;
  }

  String productImageUrl(String objectKey) =>
      _client.storage.from(productBucket).getPublicUrl(objectKey);

  Future<void> deleteProductImage(String objectKey) async {
    await _client.storage.from(productBucket).remove([objectKey]);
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
