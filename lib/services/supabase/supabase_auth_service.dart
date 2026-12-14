import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../models/user_role.dart';
import '../auth_service.dart';

/// Implementasi [AuthService] memakai Supabase Auth + tabel `profiles`.
///
/// Role dan status aktif dibaca dari `profiles` (bukan dari klaim yang dikirim
/// klien). Akun dengan `is_active = false` ditolak dan sesinya diakhiri.
class SupabaseAuthService implements AuthService {
  SupabaseAuthService(this._client);

  final sb.SupabaseClient _client;
  AuthUser? _currentUser;

  @override
  bool get isSimulationMode => false;

  @override
  AuthUser? get currentUser => _currentUser;

  void setCurrentUser(AuthUser? user) => _currentUser = user;

  /// Memulihkan profil dari sesi yang masih tersimpan (dipanggil saat start).
  Future<AuthUser?> loadCurrentUser() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      _currentUser = null;
      return null;
    }

    final profile = await _fetchProfile(user.id);
    if (profile == null || profile['is_active'] == false) {
      await _safeSignOut();
      _currentUser = null;
      return null;
    }

    _currentUser = _mapProfile(user, profile);
    return _currentUser;
  }

  @override
  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('Login gagal: pengguna tidak ditemukan.');
      }

      final profile = await _fetchProfile(user.id);
      if (profile == null) {
        await _safeSignOut();
        throw const AuthException(
          'Profil pengguna tidak ditemukan. Hubungi Owner.',
        );
      }

      if (profile['is_active'] == false) {
        await _safeSignOut();
        throw const AuthException(
          'Akun ini nonaktif. Hubungi Owner untuk mengaktifkan kembali.',
        );
      }

      _currentUser = _mapProfile(user, profile);
      return _currentUser!;
    } on AuthException {
      rethrow;
    } on sb.AuthException catch (e) {
      throw AuthException(e.message);
    } catch (_) {
      if (_currentUser == null) {
        throw const AuthException(
          'Tidak dapat terhubung ke layanan autentikasi. Periksa konfigurasi dan jaringan.',
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> logout() async {
    await _safeSignOut();
    _currentUser = null;
  }

  Future<Map<String, dynamic>?> _fetchProfile(String uid) async {
    final data = await _client
        .from('profiles')
        .select()
        .eq('id', uid)
        .maybeSingle();
    if (data == null) return null;
    return Map<String, dynamic>.from(data as Map);
  }

  AuthUser _mapProfile(sb.User user, Map<String, dynamic> profile) {
    final roleValue = (profile['role'] ?? 'admin').toString().toLowerCase();
    final role = roleValue == 'owner' ? UserRole.owner : UserRole.admin;
    final name = (profile['name'] ?? user.email ?? 'Pengguna Thriftivy')
        .toString();
    final email = (profile['email'] ?? user.email ?? '').toString();
    final initials = profile['avatar_initials']?.toString();

    return AuthUser(
      id: user.id,
      name: name,
      email: email,
      role: role,
      avatarInitials: (initials == null || initials.isEmpty) ? null : initials,
    );
  }

  Future<void> _safeSignOut() async {
    try {
      await _client.auth.signOut();
    } catch (_) {
      // Abaikan error signOut agar pesan error utama tetap jelas.
    }
  }
}
