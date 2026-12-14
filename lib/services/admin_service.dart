import '../models/admin_account.dart';
import '../models/user_role.dart';
import 'auth_service.dart';

/// Exception khusus untuk manajemen akun admin.
class AdminException implements Exception {
  final String message;

  const AdminException(this.message);

  @override
  String toString() => message;
}

/// Kontrak layanan Manajemen Admin. Seluruh operasi hanya untuk Owner.
abstract class AdminService {
  bool get isLocalStorage;

  Future<List<AdminAccount>> getAdmins({required UserRole actorRole});

  /// Mengaktifkan/menonaktifkan akun admin. Tidak pernah mengubah role dan
  /// tidak pernah menyimpan password.
  Future<AdminAccount> setAdminActive({
    required String adminId,
    required bool isActive,
    required UserRole actorRole,
  });
}

/// Implementasi simulasi lokal [AdminService].
///
/// Akun yang dikelola adalah akun Admin simulasi pada [MockAuthService].
/// Perubahan status hanya berlaku selama sesi lokal (selaras dengan seluruh
/// layanan lokal in-memory). Pada backend Supabase, status tersimpan di
/// `profiles.is_active` dan akun nonaktif ditolak saat login.
class LocalAdminService implements AdminService {
  LocalAdminService({this.simulatedDelay = const Duration(milliseconds: 150)});

  final Duration simulatedDelay;
  final Map<String, bool> _activeOverrides = {};

  @override
  bool get isLocalStorage => true;

  Future<void> _applyDelay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  void _ensureOwner(UserRole actorRole) {
    if (actorRole != UserRole.owner) {
      throw const AdminException(
        'Akses ditolak: manajemen akun Admin hanya tersedia untuk Owner.',
      );
    }
  }

  List<AdminAccount> _seedAdmins() {
    return MockAuthService.simulationAccounts.values
        .where((user) => user.role == UserRole.admin)
        .map(
          (user) => AdminAccount(
            id: user.id,
            name: user.name,
            email: user.email,
            role: UserRole.admin,
            isActive: _activeOverrides[user.id] ?? true,
          ),
        )
        .toList();
  }

  @override
  Future<List<AdminAccount>> getAdmins({required UserRole actorRole}) async {
    _ensureOwner(actorRole);
    await _applyDelay();
    return _seedAdmins();
  }

  @override
  Future<AdminAccount> setAdminActive({
    required String adminId,
    required bool isActive,
    required UserRole actorRole,
  }) async {
    _ensureOwner(actorRole);
    await _applyDelay();

    AdminAccount? target;
    for (final admin in _seedAdmins()) {
      if (admin.id == adminId) {
        target = admin;
        break;
      }
    }

    if (target == null) {
      throw const AdminException('Akun admin tidak ditemukan.');
    }

    // Hanya status aktif yang diubah; role tidak pernah dikirim/diubah.
    _activeOverrides[adminId] = isActive;
    return target.copyWith(isActive: isActive);
  }
}
