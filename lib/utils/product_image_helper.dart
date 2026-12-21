import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

/// Helper terpusat untuk mengelola lokasi, validasi, dan resolusi URL foto produk
/// pada bucket publik Supabase Storage (`product-images`).
class ProductImageHelper {
  const ProductImageHelper._();

  static const String productImagesBucket = 'product-images';
  static const int maxImageBytes = 5 * 1024 * 1024; // 5 MB
  static const List<String> allowedContentTypes = <String>[
    'image/jpeg',
    'image/png',
    'image/webp',
  ];

  static final Random _random = Random();

  static final RegExp _windowsDrivePath = RegExp(r'^[a-zA-Z]:[\\/]');
  static final RegExp _windowsUncPath = RegExp(r'^\\\\');
  static final RegExp _localUnixPrefix = RegExp(
    r'^/(data|storage|sdcard|mnt|var|private|Users|home|tmp)/',
  );

  /// Mengembalikan `true` jika [path] merupakan Blob URL sementara browser
  /// (`blob:...`) yang TIDAK boleh disimpan ke database.
  static bool isBlobUrl(String? path) {
    final value = path?.trim();
    if (value == null || value.isEmpty) return false;
    return value.toLowerCase().startsWith('blob:');
  }

  /// Mengembalikan `true` jika [path] merupakan URL jaringan permanen (`http`/`https`).
  /// Blob URL sengaja TIDAK dianggap remote URL karena hanya sementara di browser.
  static bool isRemoteUrl(String? path) {
    final value = path?.trim();
    if (value == null || value.isEmpty) return false;
    final lower = value.toLowerCase();
    return lower.startsWith('http://') || lower.startsWith('https://');
  }

  /// Mengembalikan `true` jika [path] adalah path asset bawaan Flutter (`assets/...`).
  static bool isAssetPath(String? path) {
    final value = path?.trim();
    if (value == null || value.isEmpty) return false;
    return value.startsWith('assets/');
  }

  /// Mengembalikan `true` jika [path] merupakan path file lokal perangkat
  /// (Android, iOS, macOS, Linux, atau Windows) maupun URI `file://`.
  static bool isLocalFilePath(String? path) {
    final value = path?.trim();
    if (value == null || value.isEmpty) return false;
    if (isRemoteUrl(value) || isAssetPath(value)) return false;

    final lower = value.toLowerCase();
    if (lower.startsWith('file://') || lower.startsWith('content://')) {
      return true;
    }
    if (_windowsDrivePath.hasMatch(value) || _windowsUncPath.hasMatch(value)) {
      return true;
    }
    if (_localUnixPrefix.hasMatch(value)) {
      return true;
    }
    return false;
  }

  /// Mengembalikan `true` jika [path] merupakan path/URI non-persisten
  /// (`blob:`, `file:`, `content:`, path lokal Android/Windows/macOS/Linux)
  /// yang TIDAK boleh disimpan ke `public.products.image_path`.
  static bool isNonPersistentImagePath(String? path) {
    return isBlobUrl(path) || isLocalFilePath(path);
  }

  /// Mengembalikan `true` jika [path] layak diperlakukan sebagai object key
  /// di dalam bucket `product-images` Supabase Storage.
  static bool isStorageObjectKey(String? path) {
    final value = path?.trim();
    if (value == null || value.isEmpty) return false;
    if (isRemoteUrl(value) ||
        isAssetPath(value) ||
        isNonPersistentImagePath(value)) {
      return false;
    }
    return true;
  }

  /// Membersihkan object key dari prefix slash berlebih atau nama bucket ganda
  /// agar `getPublicUrl` tidak pernah menghasilkan URL ganda.
  static String normalizeObjectKey(String objectKey) {
    var clean = objectKey.trim().replaceAll('\\', '/');
    while (clean.startsWith('/')) {
      clean = clean.substring(1);
    }
    const bucketPrefix = '$productImagesBucket/';
    if (clean.startsWith(bucketPrefix)) {
      clean = clean.substring(bucketPrefix.length);
    }
    return clean;
  }

  /// Mengubah object key Supabase Storage menjadi public URL.
  ///
  /// - Jika [imagePath] kosong/null, asset, atau path lokal perangkat -> `null`.
  /// - Jika [imagePath] sudah berupa URL `http`/`https`/`blob` -> dikembalikan apa adanya.
  /// - Jika [imagePath] adalah object key -> memanggil `getPublicUrl` pada bucket `product-images`.
  static String? resolveProductImageUrl(
    String? imagePath, {
    sb.SupabaseClient? client,
  }) {
    final value = imagePath?.trim();
    if (value == null || value.isEmpty) return null;

    if (isRemoteUrl(value)) return value;
    if (isAssetPath(value) || isNonPersistentImagePath(value)) return null;

    final normalizedKey = normalizeObjectKey(value);
    if (normalizedKey.isEmpty) return null;

    final resolvedClient = client ?? _tryGetDefaultClient();
    if (resolvedClient == null) return null;

    return resolvedClient.storage
        .from(productImagesBucket)
        .getPublicUrl(normalizedKey);
  }

  static sb.SupabaseClient? _tryGetDefaultClient() {
    try {
      return sb.Supabase.instance.client;
    } catch (_) {
      return null;
    }
  }

  /// Menentukan MIME type dari ekstensi nama file atau path.
  static String? detectContentType(String? fileNameOrPath) {
    final value = fileNameOrPath?.trim().toLowerCase() ?? '';
    if (value.endsWith('.png')) return 'image/png';
    if (value.endsWith('.webp')) return 'image/webp';
    if (value.endsWith('.jpg') || value.endsWith('.jpeg')) return 'image/jpeg';
    return null;
  }

  /// Mengembalikan ekstensi standar untuk MIME type yang didukung.
  static String extensionForContentType(String contentType) {
    switch (contentType.toLowerCase()) {
      case 'image/png':
        return 'png';
      case 'image/webp':
        return 'webp';
      case 'image/jpeg':
      default:
        return 'jpg';
    }
  }

  /// Membangun object key unik dengan format:
  /// `products/{product_id}/{unique_filename}.{ext}`
  static String buildProductImageObjectKey({
    required String productId,
    required String contentType,
  }) {
    final safeProductId = productId
        .trim()
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .replaceAll(RegExp(r'_+'), '_');
    final folder = safeProductId.isEmpty ? 'unassigned' : safeProductId;
    final timestamp = DateTime.now().toUtc().microsecondsSinceEpoch;
    final suffix = _random.nextInt(0x100000).toRadixString(16).padLeft(5, '0');
    final ext = extensionForContentType(contentType);
    return 'products/$folder/${timestamp}_$suffix.$ext';
  }

  /// Mengecek keberadaan file lokal lama secara aman (selalu `false` di Web).
  static bool localFileExists(String? path) {
    if (kIsWeb) return false;
    final value = path?.trim();
    if (value == null || value.isEmpty || !isLocalFilePath(value)) return false;
    try {
      final filePath = value.toLowerCase().startsWith('file://')
          ? Uri.parse(value).toFilePath()
          : value;
      return File(filePath).existsSync();
    } catch (_) {
      return false;
    }
  }

  /// Membaca bytes dari path file lokal secara aman (untuk migrasi foto lama).
  static Future<Uint8List?> readLocalFileBytes(String? path) async {
    if (kIsWeb) return null;
    final value = path?.trim();
    if (value == null || value.isEmpty || !isLocalFilePath(value)) return null;
    try {
      final filePath = value.toLowerCase().startsWith('file://')
          ? Uri.parse(value).toFilePath()
          : value;
      final file = File(filePath);
      if (!await file.exists()) return null;
      return await file.readAsBytes();
    } catch (_) {
      return null;
    }
  }
}
