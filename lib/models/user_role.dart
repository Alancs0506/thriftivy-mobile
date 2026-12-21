import 'package:flutter/material.dart';

/// Peran pengguna internal pada aplikasi Thriftivy.
/// Pelanggan tidak login ke aplikasi.
enum UserRole { owner, admin }

/// Identifier menu aplikasi untuk kontrol hak akses berbasis role.
enum AppMenuId {
  dashboard,
  products,
  bookings,
  orders,
  customers,
  salesReports,
  adminManagement,
  storeSettings,
}

/// Ekstensi aturan bisnis dan label tampilan untuk [UserRole].
extension UserRoleX on UserRole {
  String get displayName {
    switch (this) {
      case UserRole.owner:
        return 'Owner';
      case UserRole.admin:
        return 'Admin';
    }
  }

  String get roleDescription {
    switch (this) {
      case UserRole.owner:
        return 'Akses penuh manajemen toko & laporan keuntungan';
      case UserRole.admin:
        return 'Akses operasional produk, booking, pesanan, dan profil toko';
    }
  }

  /// Pembatasan hak akses harga modal dan keuntungan khusus Owner.
  bool get canViewPurchasePrice => this == UserRole.owner;
  bool get canEditPurchasePrice => this == UserRole.owner;
  bool get canViewProfit => this == UserRole.owner;

  /// Pembatasan hak akses pengelolaan siklus hidup produk:
  /// - Arsipkan, lihat arsip, dan aktifkan kembali arsip: Owner dan Admin aktif
  ///   (seluruh aturan transaksi tetap divalidasi backend).
  /// - Hapus permanen: Owner dan Admin aktif hanya untuk produk Available yang
  ///   belum diarsipkan dan belum memiliki riwayat transaksi (divalidasi
  ///   service + RPC database).
  bool get canDeleteProduct => true;
  bool get canArchiveProduct => true;
  bool get canViewArchivedProducts => true;
  bool get canRestoreProduct => true;

  /// Hanya Owner yang boleh mengubah data Profil Toko. Admin boleh melihat
  /// profil (read-only), tetapi penulisan ditolak di service dan RLS.
  bool get canManageStoreProfile => this == UserRole.owner;

  /// Pembatasan hak akses menu berdasarkan role (bukan sekadar UI).
  bool canAccess(AppMenuId menuId) {
    switch (menuId) {
      case AppMenuId.dashboard:
      case AppMenuId.products:
      case AppMenuId.bookings:
      case AppMenuId.orders:
      case AppMenuId.customers:
        return true;
      case AppMenuId.storeSettings:
        // Profil Toko dapat dilihat Owner & Admin. Pembatasan ubah data
        // (write) ditegakkan terpisah oleh canManageStoreProfile + RLS.
        return true;
      case AppMenuId.salesReports:
      case AppMenuId.adminManagement:
        return this == UserRole.owner;
    }
  }
}

/// Model pengguna internal yang sedang login.
class AuthUser {
  final String id;
  final String name;
  final String email;
  final UserRole role;
  final String? avatarInitials;

  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarInitials,
  });

  String get initials {
    if (avatarInitials != null && avatarInitials!.isNotEmpty) {
      return avatarInitials!;
    }
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) {
      return 'TF';
    }
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}

/// Model item menu navigasi pada Sidebar/Drawer.
class AppMenuItem {
  final AppMenuId id;
  final String title;
  final String subtitle;
  final IconData icon;
  final bool ownerOnly;
  final bool isImplemented;

  const AppMenuItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.ownerOnly = false,
    this.isImplemented = false,
  });
}

/// Daftar menu resmi aplikasi dan filter hak akses berdasarkan [UserRole].
class AppMenuConfig {
  AppMenuConfig._();

  static const List<AppMenuItem> _allMenus = [
    AppMenuItem(
      id: AppMenuId.dashboard,
      title: 'Dashboard',
      subtitle: 'Ringkasan operasional toko',
      icon: Icons.dashboard_rounded,
      isImplemented: true,
    ),
    AppMenuItem(
      id: AppMenuId.products,
      title: 'Produk & Stok',
      subtitle: 'Barang thrift unik (Available/Booked/Sold)',
      icon: Icons.checkroom_rounded,
      isImplemented: true,
    ),
    AppMenuItem(
      id: AppMenuId.bookings,
      title: 'Booking',
      subtitle: 'Pencatatan TikTok Live & WhatsApp',
      icon: Icons.bookmark_added_rounded,
      isImplemented: true,
    ),
    AppMenuItem(
      id: AppMenuId.orders,
      title: 'Pesanan',
      subtitle: 'Daftar order & konfirmasi bayar',
      icon: Icons.receipt_long_rounded,
      isImplemented: true,
    ),
    AppMenuItem(
      id: AppMenuId.customers,
      title: 'Pelanggan',
      subtitle: 'Data pelanggan operasional',
      icon: Icons.people_outline_rounded,
      isImplemented: true,
    ),
    AppMenuItem(
      id: AppMenuId.salesReports,
      title: 'Laporan Penjualan & Keuntungan',
      subtitle: 'Rekap omset, brand, dan kategori',
      icon: Icons.bar_chart_rounded,
      ownerOnly: true,
      isImplemented: true,
    ),
    AppMenuItem(
      id: AppMenuId.adminManagement,
      title: 'Manajemen Akun Admin',
      subtitle: 'Kelola akun Admin internal',
      icon: Icons.manage_accounts_rounded,
      ownerOnly: true,
      isImplemented: true,
    ),
    AppMenuItem(
      id: AppMenuId.storeSettings,
      title: 'Profil Toko & Pengaturan',
      subtitle: 'Identitas dan kontak toko Thriftivy',
      icon: Icons.storefront_rounded,
      // Dapat dilihat Admin (read-only); ubah data tetap Owner (RLS + service).
      ownerOnly: false,
      isImplemented: true,
    ),
  ];

  /// Mengembalikan daftar menu yang diizinkan untuk [role] tertentu.
  static List<AppMenuItem> menusForRole(UserRole role) {
    return _allMenus.where((menu) => role.canAccess(menu.id)).map((menu) {
      if (menu.id == AppMenuId.dashboard && role == UserRole.admin) {
        return const AppMenuItem(
          id: AppMenuId.dashboard,
          title: 'Dashboard Operasional',
          subtitle: 'Ringkasan harian operasional',
          icon: Icons.dashboard_rounded,
          isImplemented: true,
        );
      }
      if (menu.id == AppMenuId.customers && role == UserRole.admin) {
        return const AppMenuItem(
          id: AppMenuId.customers,
          title: 'Pelanggan Operasional',
          subtitle: 'Kontak pelanggan untuk booking & order',
          icon: Icons.people_outline_rounded,
          isImplemented: true,
        );
      }
      if (menu.id == AppMenuId.storeSettings && role == UserRole.admin) {
        return const AppMenuItem(
          id: AppMenuId.storeSettings,
          title: 'Profil Toko',
          subtitle: 'Lihat informasi identitas toko',
          icon: Icons.storefront_rounded,
          isImplemented: true,
        );
      }
      return menu;
    }).toList();
  }
}
