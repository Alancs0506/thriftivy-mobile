import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thriftivy_mobile/main.dart';
import 'package:thriftivy_mobile/models/user_role.dart';
import 'package:thriftivy_mobile/services/auth_service.dart';

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
}

void main() {
  group('Hak akses UserRole', () {
    test('Owner memiliki akses penuh termasuk laporan dan manajemen admin', () {
      for (final menuId in AppMenuId.values) {
        expect(UserRole.owner.canAccess(menuId), isTrue);
      }
      expect(AppMenuConfig.menusForRole(UserRole.owner).length, 8);
    });

    test('Admin dibatasi agar tidak mengakses laporan keuntungan & akun admin', () {
      expect(UserRole.admin.canAccess(AppMenuId.dashboard), isTrue);
      expect(UserRole.admin.canAccess(AppMenuId.products), isTrue);
      expect(UserRole.admin.canAccess(AppMenuId.bookings), isTrue);
      expect(UserRole.admin.canAccess(AppMenuId.orders), isTrue);
      expect(UserRole.admin.canAccess(AppMenuId.customers), isTrue);

      expect(UserRole.admin.canAccess(AppMenuId.salesReports), isFalse);
      expect(UserRole.admin.canAccess(AppMenuId.adminManagement), isFalse);
      expect(UserRole.admin.canAccess(AppMenuId.storeSettings), isFalse);

      expect(AppMenuConfig.menusForRole(UserRole.admin).length, 5);
    });
  });

  group('Halaman Login dan Navigasi Role', () {
    testWidgets('Validasi input kosong, format email, dan error akun salah', (
      WidgetTester tester,
    ) async {
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(ThriftivyApp(authService: authService));

      expect(find.text('Thriftivy'), findsOneWidget);
      expect(find.text('Mitra Usaha Thriftivy'), findsOneWidget);

      // Submit saat form masih kosong
      await _scrollAndTap(
        tester,
        find.byKey(const Key('login_submit_button')),
      );
      await tester.pump();

      expect(find.text('Email tidak boleh kosong.'), findsOneWidget);
      expect(find.text('Password tidak boleh kosong.'), findsOneWidget);

      // Format email tidak valid
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'bukan-email',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        '123456',
      );
      await _scrollAndTap(
        tester,
        find.byKey(const Key('login_submit_button')),
      );
      await tester.pump();

      expect(find.text('Format email tidak valid.'), findsOneWidget);

      // Email valid namun tidak terdaftar di simulasi lokal
      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'pelanggan@example.com',
      );
      await _scrollAndTap(
        tester,
        find.byKey(const Key('login_submit_button')),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login_error_banner')), findsOneWidget);
    });

    testWidgets('Toggle tampil/sembunyikan password berfungsi', (
      WidgetTester tester,
    ) async {
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(ThriftivyApp(authService: authService));

      final passwordFieldFinder = find.descendant(
        of: find.byKey(const Key('login_password_field')),
        matching: find.byType(EditableText),
      );
      expect(
        tester.widget<EditableText>(passwordFieldFinder).obscureText,
        isTrue,
      );

      await _scrollAndTap(
        tester,
        find.byKey(const Key('toggle_password_visibility')),
      );
      await tester.pump();

      expect(
        tester.widget<EditableText>(passwordFieldFinder).obscureText,
        isFalse,
      );
    });

    testWidgets('Login sebagai Owner menampilkan menu lengkap di Sidebar', (
      WidgetTester tester,
    ) async {
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(ThriftivyApp(authService: authService));

      await _scrollAndTap(tester, find.byKey(const Key('chip_fill_owner')));
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'simulasi123',
      );
      await _scrollAndTap(
        tester,
        find.byKey(const Key('login_submit_button')),
      );
      await tester.pumpAndSettle();

      // Pastikan Dashboard tampil dengan desain ringkasan & tanpa badge Owner & Admin di header
      expect(find.text('Halo, Owner Thriftivy!'), findsOneWidget);
      expect(find.text('Mitra Usaha Thriftivy'), findsOneWidget);
      expect(find.text('Owner & Admin'), findsNothing);
      expect(find.text('Total Produk'), findsOneWidget);
      expect(find.text('Data Contoh'), findsWidgets);

      // Buka Sidebar
      await tester.tap(find.byKey(const Key('dashboard_menu_button')));
      await tester.pumpAndSettle();

      expect(find.text('Owner Thriftivy'), findsOneWidget);
      expect(find.text('Owner'), findsOneWidget);

      final drawerScrollable = find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      );

      await tester.scrollUntilVisible(
        find.text('Laporan Penjualan & Keuntungan'),
        150,
        scrollable: drawerScrollable,
      );
      expect(find.text('Laporan Penjualan & Keuntungan'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Manajemen Akun Admin'),
        150,
        scrollable: drawerScrollable,
      );
      expect(find.text('Manajemen Akun Admin'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Profil Toko & Pengaturan'),
        150,
        scrollable: drawerScrollable,
      );
      expect(find.text('Profil Toko & Pengaturan'), findsOneWidget);
    });

    testWidgets('Login sebagai Admin membatasi menu Owner dan mendukung Logout', (
      WidgetTester tester,
    ) async {
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(ThriftivyApp(authService: authService));

      await _scrollAndTap(tester, find.byKey(const Key('chip_fill_admin')));
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'simulasi123',
      );
      await _scrollAndTap(
        tester,
        find.byKey(const Key('login_submit_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Halo, Admin Thriftivy!'), findsOneWidget);

      // Buka Sidebar
      await tester.tap(find.byKey(const Key('dashboard_menu_button')));
      await tester.pumpAndSettle();

      expect(find.text('Admin Thriftivy'), findsOneWidget);
      expect(find.text('Admin'), findsOneWidget);
      expect(find.text('Dashboard Operasional'), findsOneWidget);
      expect(find.text('Produk & Stok'), findsOneWidget);
      expect(find.text('Laporan Penjualan & Keuntungan'), findsNothing);
      expect(find.text('Manajemen Akun Admin'), findsNothing);
      expect(find.text('Profil Toko & Pengaturan'), findsNothing);

      // Uji tombol Logout
      await _scrollAndTap(
        tester,
        find.byKey(const Key('drawer_logout_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akun Internal'), findsOneWidget);
    });
  });
}
