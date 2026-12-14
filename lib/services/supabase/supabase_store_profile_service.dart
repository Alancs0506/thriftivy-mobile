import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../models/store_profile.dart';
import '../../models/user_role.dart';
import '../store_profile_service.dart';
import 'supabase_mappers.dart';

/// Implementasi [StoreProfileService] memakai tabel `store_profile` (satu baris,
/// id = 1) dan bucket Storage `store-assets`.
///
/// RLS: semua internal aktif boleh membaca (`store_profile_select`), hanya
/// Owner yang menulis (`store_profile_modify_owner`) dan mengunggah ke
/// `store-assets` (`store-assets owner write`). Pemeriksaan peran di klien adalah
/// lapisan tambahan; sumber kebenaran keamanan tetap RLS/Storage policy.
class SupabaseStoreProfileService implements StoreProfileService {
  SupabaseStoreProfileService(this._client);

  final sb.SupabaseClient _client;

  static const String _table = 'store_profile';
  static const String _bucket = 'store-assets';

  @override
  bool get isLocalStorage => false;

  void _ensureOwner(UserRole actorRole) {
    if (!actorRole.canManageStoreProfile) {
      throw const StoreProfileException(
        'Akses ditolak: perubahan profil toko hanya tersedia untuk Owner.',
      );
    }
  }

  @override
  Future<StoreProfile> getProfile() async {
    try {
      final row = await _client.from(_table).select().eq('id', 1).maybeSingle();

      if (row == null) return StoreProfile.defaults();
      return StoreProfile.fromJson(
        rowToCamel(Map<String, dynamic>.from(row as Map)),
      );
    } on sb.PostgrestException catch (e) {
      throw StoreProfileException(e.message);
    }
  }

  @override
  Future<StoreProfile> updateProfile(
    StoreProfile profile, {
    required UserRole actorRole,
  }) async {
    _ensureOwner(actorRole);

    final payload = <String, dynamic>{
      'id': 1,
      'store_name': profile.storeName.trim(),
      'tagline': _nullIfEmpty(profile.tagline),
      'description': _nullIfEmpty(profile.description),
      'address': _nullIfEmpty(profile.address),
      'whatsapp_number': _nullIfEmpty(profile.whatsappNumber),
      'instagram_username': _nullIfEmpty(profile.instagramUsername),
      'tiktok_username': _nullIfEmpty(profile.tiktokUsername),
      'logo_path': _nullIfEmpty(profile.logoPath),
      'updated_by': _client.auth.currentUser?.id,
    };

    try {
      final result = await _client
          .from(_table)
          .upsert(payload, onConflict: 'id')
          .select()
          .single();

      return StoreProfile.fromJson(
        rowToCamel(Map<String, dynamic>.from(result as Map)),
      );
    } on sb.PostgrestException catch (e) {
      if (e.code == '42501') {
        throw const StoreProfileException(
          'Anda tidak memiliki izin untuk mengubah profil toko.',
        );
      }
      throw StoreProfileException(e.message);
    }
  }

  @override
  Future<String> uploadLogo({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    required UserRole actorRole,
  }) async {
    _ensureOwner(actorRole);

    const maxBytes = 5 * 1024 * 1024; // 5 MB
    if (bytes.lengthInBytes > maxBytes) {
      throw const StoreProfileException('Ukuran logo maksimal 5 MB.');
    }

    final mime = contentType.toLowerCase();
    const allowedTypes = ['image/jpeg', 'image/png', 'image/webp'];
    if (!allowedTypes.contains(mime)) {
      throw const StoreProfileException(
        'Format logo harus JPG, PNG, atau WebP.',
      );
    }

    final ext = mime == 'image/png'
        ? 'png'
        : (mime == 'image/webp' ? 'webp' : 'jpg');
    // Nama objek unik: logo lama TIDAK dihapus sebelum unggahan baru berhasil,
    // dan upsert dimatikan agar tidak menimpa objek yang sudah ada.
    final objectKey = 'logo-${DateTime.now().millisecondsSinceEpoch}.$ext';

    try {
      await _client.storage
          .from(_bucket)
          .uploadBinary(
            objectKey,
            bytes,
            fileOptions: sb.FileOptions(contentType: mime, upsert: false),
          );
      return objectKey;
    } on sb.StorageException catch (e) {
      final code = e.statusCode?.toString();
      if (code == '401' || code == '403') {
        throw const StoreProfileException(
          'Anda tidak memiliki izin mengunggah logo (khusus Owner).',
        );
      }
      throw StoreProfileException('Gagal mengunggah logo: ${e.message}');
    } on sb.PostgrestException catch (e) {
      if (e.code == '42501') {
        throw const StoreProfileException(
          'Anda tidak memiliki izin mengunggah logo (khusus Owner).',
        );
      }
      throw StoreProfileException('Gagal mengunggah logo: ${e.message}');
    } catch (e) {
      if (e is StoreProfileException) rethrow;
      throw StoreProfileException('Gagal mengunggah logo: $e');
    }
  }

  @override
  String? resolveLogoUrl(String? logoPath) {
    final ref = logoPath?.trim();
    if (ref == null || ref.isEmpty) return null;
    if (ref.startsWith('http://') ||
        ref.startsWith('https://') ||
        ref.startsWith('blob:')) {
      return ref;
    }
    return _client.storage.from(_bucket).getPublicUrl(ref);
  }

  String? _nullIfEmpty(String? value) {
    final text = value?.trim();
    return (text == null || text.isEmpty) ? null : text;
  }
}
