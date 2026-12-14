import 'dart:typed_data';

import '../models/store_profile.dart';
import '../models/user_role.dart';

/// Exception khusus untuk pengelolaan profil toko.
class StoreProfileException implements Exception {
  final String message;

  const StoreProfileException(this.message);

  @override
  String toString() => message;
}

/// Kontrak layanan Profil Toko.
///
/// Pembacaan diizinkan untuk Owner dan Admin (internal aktif). Penulisan dan
/// unggah logo hanya Owner; penolakan juga ditegakkan oleh RLS
/// (`store_profile_modify_owner` dan kebijakan tulis Storage `store-assets`).
abstract class StoreProfileService {
  bool get isLocalStorage;

  Future<StoreProfile> getProfile();

  Future<StoreProfile> updateProfile(
    StoreProfile profile, {
    required UserRole actorRole,
  });

  /// Mengunggah logo ke penyimpanan dan mengembalikan object key/URL yang
  /// tersimpan di `store_profile.logo_path`. Khusus Owner.
  Future<String> uploadLogo({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    required UserRole actorRole,
  });

  /// Mengubah referensi logo (object key/path) menjadi URL yang dapat ditampilkan.
  String? resolveLogoUrl(String? logoPath);
}

/// Implementasi simulasi lokal [StoreProfileService] (satu profil di memori).
class LocalStoreProfileService implements StoreProfileService {
  LocalStoreProfileService({
    StoreProfile? initialProfile,
    this.simulatedDelay = const Duration(milliseconds: 150),
  }) : _profile = initialProfile ?? StoreProfile.defaults();

  StoreProfile _profile;
  final Duration simulatedDelay;

  @override
  bool get isLocalStorage => true;

  Future<void> _applyDelay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  /// Penulisan profil toko hanya Owner. Admin boleh membaca (read-only).
  void _ensureOwner(UserRole actorRole) {
    if (!actorRole.canManageStoreProfile) {
      throw const StoreProfileException(
        'Akses ditolak: perubahan profil toko hanya tersedia untuk Owner.',
      );
    }
  }

  @override
  Future<StoreProfile> getProfile() async {
    await _applyDelay();
    return _profile;
  }

  @override
  Future<StoreProfile> updateProfile(
    StoreProfile profile, {
    required UserRole actorRole,
  }) async {
    _ensureOwner(actorRole);
    await _applyDelay();

    // Satu-satunya baris profil toko selalu id = 1.
    _profile = profile.copyWith(id: 1, updatedAt: DateTime.now());
    return _profile;
  }

  @override
  Future<String> uploadLogo({
    required Uint8List bytes,
    required String fileName,
    required String contentType,
    required UserRole actorRole,
  }) async {
    _ensureOwner(actorRole);
    // Mode simulasi tidak memiliki bucket Storage jarak jauh. Alur UI lokal
    // menyimpan path file yang dipilih, sehingga metode ini tidak dipanggil.
    throw const StoreProfileException(
      'Unggah logo ke Storage hanya tersedia saat terhubung ke Supabase.',
    );
  }

  @override
  String? resolveLogoUrl(String? logoPath) {
    final ref = logoPath?.trim();
    return (ref == null || ref.isEmpty) ? null : ref;
  }
}
