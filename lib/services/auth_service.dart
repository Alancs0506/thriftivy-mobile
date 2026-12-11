import '../models/user_role.dart';

/// Exception khusus untuk kesalahan proses autentikasi.
class AuthException implements Exception {
  final String message;

  const AuthException(this.message);

  @override
  String toString() => message;
}

/// Kontrak layanan autentikasi agar UI terpisah dari sumber data.
/// Implementasi saat ini berupa simulasi lokal ([MockAuthService]) dan
/// dapat diganti dengan integrasi REST API pada tahap berikutnya.
abstract class AuthService {
  bool get isSimulationMode;
  AuthUser? get currentUser;

  Future<AuthUser> login({
    required String email,
    required String password,
  });

  Future<void> logout();
}

/// Simulasi autentikasi lokal untuk pengujian alur login dan pembatasan role.
/// Catatan keamanan:
/// - Bukan sistem keamanan produksi.
/// - Tidak menyimpan password asli maupun credential rahasia di source code.
class MockAuthService implements AuthService {
  MockAuthService({
    this.simulatedDelay = const Duration(milliseconds: 500),
  });

  final Duration simulatedDelay;
  AuthUser? _currentUser;

  /// Daftar akun simulasi non-produksi (tanpa penyimpanan password).
  static const Map<String, AuthUser> simulationAccounts = {
    'owner@thriftivy.local': AuthUser(
      id: 'sim-owner-01',
      name: 'Owner Thriftivy',
      email: 'owner@thriftivy.local',
      role: UserRole.owner,
      avatarInitials: 'OW',
    ),
    'admin@thriftivy.local': AuthUser(
      id: 'sim-admin-01',
      name: 'Admin Thriftivy',
      email: 'admin@thriftivy.local',
      role: UserRole.admin,
      avatarInitials: 'AD',
    ),
  };

  @override
  bool get isSimulationMode => true;

  @override
  AuthUser? get currentUser => _currentUser;

  @override
  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    await Future<void>.delayed(simulatedDelay);

    final normalizedEmail = email.trim().toLowerCase();
    final trimmedPassword = password.trim();

    if (normalizedEmail.isEmpty || trimmedPassword.isEmpty) {
      throw const AuthException('Email dan password wajib diisi.');
    }

    if (trimmedPassword.length < 6) {
      throw const AuthException(
        'Password minimal 6 karakter untuk simulasi login.',
      );
    }

    final matchedUser = simulationAccounts[normalizedEmail];
    if (matchedUser == null) {
      throw const AuthException(
        'Akun tidak ditemukan pada simulasi lokal. Gunakan email Owner atau Admin yang tersedia.',
      );
    }

    _currentUser = matchedUser;
    return matchedUser;
  }

  @override
  Future<void> logout() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    _currentUser = null;
  }
}
