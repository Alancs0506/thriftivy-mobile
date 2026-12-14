import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../models/admin_account.dart';
import '../../models/user_role.dart';
import '../admin_service.dart';
import 'supabase_mappers.dart';

/// Implementasi [AdminService] memakai tabel `profiles`.
///
/// RLS `profiles_select`/`profiles_update_owner` memastikan hanya Owner yang
/// membaca seluruh profil dan mengubah status. Pembaruan hanya berisi
/// `is_active`; role tidak pernah dikirim atau diubah dari aplikasi.
class SupabaseAdminService implements AdminService {
  SupabaseAdminService(this._client);

  final sb.SupabaseClient _client;

  static const String _table = 'profiles';

  @override
  bool get isLocalStorage => false;

  void _ensureOwner(UserRole actorRole) {
    if (actorRole != UserRole.owner) {
      throw const AdminException(
        'Akses ditolak: manajemen akun Admin hanya tersedia untuk Owner.',
      );
    }
  }

  @override
  Future<List<AdminAccount>> getAdmins({required UserRole actorRole}) async {
    _ensureOwner(actorRole);
    try {
      final rows = await _client
          .from(_table)
          .select()
          .eq('role', 'admin')
          .order('created_at', ascending: false);

      return (rows as List)
          .map(
            (raw) => AdminAccount.fromJson(
              rowToCamel(Map<String, dynamic>.from(raw as Map)),
            ),
          )
          .toList();
    } on sb.PostgrestException catch (e) {
      throw AdminException(_friendlyError(e));
    }
  }

  @override
  Future<AdminAccount> setAdminActive({
    required String adminId,
    required bool isActive,
    required UserRole actorRole,
  }) async {
    _ensureOwner(actorRole);
    try {
      // `.eq('role','admin')` memastikan metode ini tidak pernah menyentuh
      // baris Owner; payload hanya mengubah status aktif.
      final updated = await _client
          .from(_table)
          .update({'is_active': isActive})
          .eq('id', adminId)
          .eq('role', 'admin')
          .select()
          .single();

      return AdminAccount.fromJson(
        rowToCamel(Map<String, dynamic>.from(updated as Map)),
      );
    } on sb.PostgrestException catch (e) {
      throw AdminException(_friendlyError(e));
    }
  }

  String _friendlyError(sb.PostgrestException e) {
    switch (e.code) {
      case '42501':
        return 'Anda tidak memiliki izin untuk mengelola akun Admin.';
      case 'PGRST116':
        return 'Akun admin tidak ditemukan.';
      default:
        return e.message;
    }
  }
}
