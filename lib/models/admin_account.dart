import 'user_role.dart';

/// Model akun internal (Owner/Admin) yang dikelola pada halaman Manajemen Admin.
///
/// Dipetakan dari tabel `profiles`. Model ini tidak pernah memuat password:
/// kredensial autentikasi dikelola oleh Supabase Auth, bukan tabel aplikasi.
class AdminAccount {
  final String id;
  final String name;
  final String email;
  final UserRole role;
  final bool isActive;
  final DateTime? createdAt;

  const AdminAccount({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.isActive,
    this.createdAt,
  });

  factory AdminAccount.fromJson(Map<String, dynamic> json) {
    final roleValue = (json['role'] ?? 'admin').toString().toLowerCase();
    final rawDate = json['createdAt']?.toString();
    return AdminAccount(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: roleValue == 'owner' ? UserRole.owner : UserRole.admin,
      isActive: json['isActive'] == null ? true : json['isActive'] == true,
      createdAt: rawDate == null || rawDate.isEmpty
          ? null
          : DateTime.tryParse(rawDate),
    );
  }

  AdminAccount copyWith({
    String? id,
    String? name,
    String? email,
    UserRole? role,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return AdminAccount(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
