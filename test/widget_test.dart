import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thriftivy_mobile/main.dart';
import 'package:thriftivy_mobile/models/product.dart';
import 'package:thriftivy_mobile/models/user_role.dart';
import 'package:thriftivy_mobile/routes/app_routes.dart';
import 'package:thriftivy_mobile/services/auth_service.dart';
import 'package:thriftivy_mobile/services/booking_service.dart';
import 'package:thriftivy_mobile/services/product_service.dart';

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
}

Future<void> _loginAs(WidgetTester tester, {required String chipKey}) async {
  await _scrollAndTap(tester, find.byKey(Key(chipKey)));
  await tester.enterText(
    find.byKey(const Key('login_password_field')),
    'simulasi123',
  );
  await _scrollAndTap(tester, find.byKey(const Key('login_submit_button')));
  await tester.pumpAndSettle();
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

      // Profil Toko dapat DILIHAT Admin (read-only); hanya Owner yang mengubah.
      expect(UserRole.admin.canAccess(AppMenuId.storeSettings), isTrue);
      expect(UserRole.admin.canManageStoreProfile, isFalse);
      expect(UserRole.owner.canManageStoreProfile, isTrue);

      // Admin: dashboard, produk, booking, pesanan, pelanggan, profil toko.
      expect(AppMenuConfig.menusForRole(UserRole.admin).length, 6);
    });
  });

  group('Model Product dan LocalProductService', () {
    test('Product mendukung serialisasi toJson dan fromJson', () {
      final original = Product(
        id: 'prod-100',
        productCode: 'TF-BJ-100',
        productName: 'Jaket Harrington Fred Perry',
        brand: 'Fred Perry',
        category: 'Baju',
        size: 'L',
        color: 'Hitam',
        condition: '9/10',
        description: 'Kondisi mulus tanpa cacat.',
        purchasePrice: 100000,
        sellingPrice: 220000,
        status: ProductStatus.available,
        createdAt: DateTime(2026, 12, 12, 9, 0),
      );

      final json = original.toJson();
      final decoded = Product.fromJson(json);

      expect(decoded.id, original.id);
      expect(decoded.productCode, original.productCode);
      expect(decoded.productName, original.productName);
      expect(decoded.brand, original.brand);
      expect(decoded.category, original.category);
      expect(decoded.purchasePrice, original.purchasePrice);
      expect(decoded.sellingPrice, original.sellingPrice);
      expect(decoded.status, ProductStatus.available);
    });

    test('LocalProductService menjaga kode unik, CRUD, dan filter', () async {
      final service = LocalProductService(simulatedDelay: Duration.zero);
      final initialList = await service.getProducts();
      expect(initialList.length, 6);

      // Tambah produk baru dengan kode unik
      final added = await service.addProduct(
        Product(
          id: '',
          productCode: 'TF-BJ-999',
          productName: 'Sweater Crewneck Uniqlo',
          brand: 'Uniqlo',
          category: 'Baju',
          size: 'XL',
          color: 'Abu-abu',
          condition: '9/10',
          description: 'Hangat dan lembut.',
          purchasePrice: 60000,
          sellingPrice: 130000,
          status: ProductStatus.available,
          createdAt: DateTime(2026, 12, 12, 10, 0),
        ),
      );
      expect(added.id, isNotEmpty);

      // Tolak kode produk duplikat (case-insensitive)
      expect(
        () => service.addProduct(
          added.copyWith(id: '', productCode: 'tf-bj-999'),
        ),
        throwsA(isA<ProductException>()),
      );

      // Filter berdasarkan brand & status
      final afterAdd = await service.getProducts();
      final filtered = service.filterProducts(
        products: afterAdd,
        query: 'TF-BJ-999',
        brand: 'Uniqlo',
        status: ProductStatus.available,
      );
      expect(filtered.length, 1);

      // Update produk
      final updated = await service.updateProduct(
        added.copyWith(status: ProductStatus.booked, sellingPrice: 140000),
      );
      expect(updated.status, ProductStatus.booked);
      expect(updated.sellingPrice, 140000);

      // Hapus produk berstatus Booked ditolak oleh aturan penghapusan aman
      await expectLater(
        () => service.deleteProduct(added.id),
        throwsA(isA<ProductException>()),
      );

      // Kembalikan ke Available tanpa riwayat transaksi -> dapat dihapus permanen
      await service.updateProduct(
        updated.copyWith(status: ProductStatus.available),
      );
      await service.deleteProduct(added.id);
      final afterDelete = await service.getProducts();
      expect(afterDelete.length, 6);

      // Penegakan role di ProductService: Admin tidak dapat mengubah/mengisi harga modal
      final adminAdded = await service.addProduct(
        added.copyWith(id: '', productCode: 'TF-ADM-01', purchasePrice: 99999),
        actorRole: UserRole.admin,
      );
      expect(adminAdded.purchasePrice, 0);

      // Admin mengedit produk milik Owner tetap mempertahankan purchasePrice awal (55000)
      final ownerProduct = afterDelete.firstWhere((p) => p.id == 'prod-001');
      final adminEdited = await service.updateProduct(
        ownerProduct.copyWith(sellingPrice: 125000, purchasePrice: 1),
        actorRole: UserRole.admin,
      );
      expect(adminEdited.sellingPrice, 125000);
      expect(adminEdited.purchasePrice, ownerProduct.purchasePrice);
    });
  });

  group('Halaman Login dan Navigasi Role', () {
    testWidgets('Validasi input kosong, format email, dan error akun salah', (
      WidgetTester tester,
    ) async {
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      final productService = LocalProductService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(
        ThriftivyApp(authService: authService, productService: productService),
      );

      expect(find.text('Thriftivy'), findsOneWidget);
      expect(find.text('Mitra Usaha Thriftivy'), findsOneWidget);

      final logoImage = tester.widget<Image>(find.byType(Image).first);
      expect(logoImage.fit, BoxFit.contain);
      expect(
        (logoImage.image as AssetImage).assetName,
        'assets/images/thriftivy_logo.jpg',
      );
      expect(find.text('Logo'), findsNothing);

      await _scrollAndTap(tester, find.byKey(const Key('login_submit_button')));
      await tester.pump();

      expect(find.text('Email tidak boleh kosong.'), findsOneWidget);
      expect(find.text('Password tidak boleh kosong.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'bukan-email',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        '123456',
      );
      await _scrollAndTap(tester, find.byKey(const Key('login_submit_button')));
      await tester.pump();

      expect(find.text('Format email tidak valid.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'pelanggan@example.com',
      );
      await _scrollAndTap(tester, find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login_error_banner')), findsOneWidget);
    });

    testWidgets('Toggle tampil/sembunyikan password berfungsi', (
      WidgetTester tester,
    ) async {
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      final productService = LocalProductService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(
        ThriftivyApp(authService: authService, productService: productService),
      );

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
      final productService = LocalProductService(simulatedDelay: Duration.zero);
      await tester.pumpWidget(
        ThriftivyApp(authService: authService, productService: productService),
      );

      await _loginAs(tester, chipKey: 'chip_fill_owner');

      expect(find.text('Halo, Owner Thriftivy!'), findsOneWidget);
      expect(find.text('Mitra Usaha Thriftivy'), findsOneWidget);
      expect(find.text('Owner & Admin'), findsNothing);
      expect(find.text('Total Produk'), findsOneWidget);
      // Audit dashboard: badge/angka contoh hardcoded dihapus. Pada mode
      // simulasi lokal badge memakai label 'Lokal'/'Data Lokal', bukan 'Data Contoh'.
      expect(find.text('Data Contoh'), findsNothing);

      await tester.tap(find.byKey(const Key('dashboard_menu_button')));
      await tester.pumpAndSettle();

      expect(find.text('Owner Thriftivy'), findsOneWidget);
      expect(find.text('Owner'), findsWidgets);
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

    testWidgets(
      'Login sebagai Admin membatasi menu Owner dan mendukung Logout',
      (WidgetTester tester) async {
        final authService = MockAuthService(simulatedDelay: Duration.zero);
        final productService = LocalProductService(
          simulatedDelay: Duration.zero,
        );
        await tester.pumpWidget(
          ThriftivyApp(
            authService: authService,
            productService: productService,
          ),
        );

        await _loginAs(tester, chipKey: 'chip_fill_admin');
        expect(find.text('Halo, Admin Thriftivy!'), findsOneWidget);

        await tester.tap(find.byKey(const Key('dashboard_menu_button')));
        await tester.pumpAndSettle();

        expect(find.text('Admin Thriftivy'), findsOneWidget);
        expect(find.text('Admin'), findsOneWidget);
        expect(find.text('Dashboard Operasional'), findsOneWidget);
        expect(find.text('Produk & Stok'), findsOneWidget);
        expect(find.text('Laporan Penjualan & Keuntungan'), findsNothing);
        expect(find.text('Manajemen Akun Admin'), findsNothing);
        expect(find.text('Profil Toko & Pengaturan'), findsNothing);

        await _scrollAndTap(
          tester,
          find.byKey(const Key('drawer_logout_button')),
        );
        await tester.pumpAndSettle();

        expect(find.text('Masuk ke Akun Internal'), findsOneWidget);
      },
    );
  });

  group('Pengelolaan Produk Lengkap (CRUD Lokal)', () {
    testWidgets('Route guard mencegah buka halaman produk sebelum login', (
      WidgetTester tester,
    ) async {
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      final productService = LocalProductService(simulatedDelay: Duration.zero);
      final bookingService = LocalBookingService(
        productService: productService,
        simulatedDelay: Duration.zero,
      );

      await tester.pumpWidget(
        MaterialApp(
          initialRoute: AppRoutes.products,
          onGenerateRoute: (settings) => AppRoutes.onGenerateRoute(
            settings,
            authService: authService,
            productService: productService,
            bookingService: bookingService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Masuk ke Akun Internal'), findsOneWidget);
      expect(find.text('Produk & Stok'), findsNothing);
    });

    testWidgets(
      'Admin: pencarian, filter, CRUD tanpa harga modal, dan hapus dengan konfirmasi',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final authService = MockAuthService(simulatedDelay: Duration.zero);
        final productService = LocalProductService(
          simulatedDelay: Duration.zero,
        );

        await tester.pumpWidget(
          ThriftivyApp(
            authService: authService,
            productService: productService,
            onPickGalleryImage: () async => null,
          ),
        );

        // Login sebagai Admin untuk membuktikan Admin tidak melihat harga modal
        await _loginAs(tester, chipKey: 'chip_fill_admin');

        // Buka menu Produk & Stok lewat Sidebar
        await tester.tap(find.byKey(const Key('dashboard_menu_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('drawer_menu_products')));
        await tester.pumpAndSettle();

        expect(find.text('Produk & Stok'), findsOneWidget);
        expect(find.text('Menampilkan 6 dari 6 produk'), findsOneWidget);
        expect(find.textContaining('Modal:'), findsNothing);

        // Uji pencarian berdasarkan kode produk
        await tester.enterText(
          find.byKey(const Key('product_search_field')),
          'TF-CL-002',
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 1 dari 6 produk'), findsOneWidget);
        expect(find.text('Work Pants 874 Dickies'), findsOneWidget);

        // Uji reset filter
        await _scrollAndTap(
          tester,
          find.byKey(const Key('reset_filter_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 6 dari 6 produk'), findsOneWidget);

        // Buka Form Tambah Produk sebagai Admin
        await tester.tap(find.byKey(const Key('add_product_fab')));
        await tester.pumpAndSettle();

        // Harga modal tidak boleh tampil untuk Admin
        expect(find.byKey(const Key('form_purchase_price')), findsNothing);
        expect(find.text('Harga Modal (Rp) *'), findsNothing);

        // Simulasi user membatalkan pemilihan foto dari galeri
        await _scrollAndTap(tester, find.byKey(const Key('pick_image_button')));
        await tester.pumpAndSettle();
        expect(find.text('Pemilihan foto dibatalkan.'), findsOneWidget);
        expect(find.byKey(const Key('pick_image_button')), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Validasi harga jual 0 untuk Admin
        await tester.enterText(
          find.byKey(const Key('form_product_code')),
          'TF-BJ-777',
        );
        await tester.enterText(
          find.byKey(const Key('form_product_name')),
          'Kaos Polos Uniqlo',
        );
        await tester.enterText(find.byKey(const Key('form_product_size')), 'L');
        await tester.enterText(
          find.byKey(const Key('form_product_color')),
          'Putih',
        );
        await tester.enterText(
          find.byKey(const Key('form_product_condition')),
          '9/10',
        );
        await tester.enterText(
          find.byKey(const Key('form_selling_price')),
          '0',
        );
        await tester.enterText(
          find.byKey(const Key('form_product_description')),
          'Bahan katun adem.',
        );
        await _scrollAndTap(tester, find.byKey(const Key('form_save_button')));
        await tester.pump();

        expect(
          find.text('Harga jual harus lebih besar dari nol.'),
          findsOneWidget,
        );

        // Perbaiki harga jual dan simpan (tanpa foto)
        await tester.enterText(
          find.byKey(const Key('form_selling_price')),
          '85000',
        );
        await _scrollAndTap(tester, find.byKey(const Key('form_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Menampilkan 7 dari 7 produk'), findsOneWidget);
        expect(find.text('Kaos Polos Uniqlo'), findsOneWidget);

        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Buka Detail Produk sebagai Admin: harga modal, keuntungan, & info penyimpanan tidak tampil
        await _scrollAndTap(tester, find.text('Kaos Polos Uniqlo'));
        await tester.pumpAndSettle();
        expect(find.text('Detail Produk'), findsOneWidget);
        expect(find.text('Harga Modal'), findsNothing);
        expect(find.text('Estimasi Keuntungan'), findsNothing);
        expect(find.text('Penyimpanan'), findsNothing);
        expect(find.text('Server'), findsNothing);
        expect(find.text('Lokal Sementara'), findsNothing);
        // Admin boleh menghapus permanen produk baru yang belum memiliki riwayat transaksi
        expect(find.byKey(const Key('detail_delete_button')), findsOneWidget);
        expect(find.byKey(const Key('detail_archive_button')), findsOneWidget);

        // Edit Produk (pastikan form menampilkan data sebelumnya & tanpa harga modal)
        await _scrollAndTap(
          tester,
          find.byKey(const Key('detail_edit_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Edit Produk'), findsOneWidget);
        expect(find.text('Kaos Polos Uniqlo'), findsOneWidget);
        expect(find.byKey(const Key('form_purchase_price')), findsNothing);

        await tester.enterText(
          find.byKey(const Key('form_product_name')),
          'Kaos Polos Uniqlo Oversize',
        );
        await _scrollAndTap(tester, find.byKey(const Key('form_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Kaos Polos Uniqlo Oversize'), findsOneWidget);

        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Admin mengarsipkan produk (bukan hapus permanen) dengan dialog konfirmasi
        await _scrollAndTap(
          tester,
          find.byKey(const Key('detail_archive_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Arsipkan Produk?'), findsOneWidget);
        expect(
          find.textContaining(
            "Apakah Anda yakin ingin mengarsipkan produk 'Kaos Polos Uniqlo Oversize' (TF-BJ-777)?",
          ),
          findsOneWidget,
        );
        expect(find.textContaining('daftar produk lokal'), findsNothing);

        await tester.tap(find.byKey(const Key('confirm_archive_accept')));
        await tester.pumpAndSettle();

        // Admin kini melihat banner arsip dan tombol Aktifkan Kembali
        expect(find.byKey(const Key('detail_archived_banner')), findsOneWidget);
        expect(find.byKey(const Key('detail_restore_button')), findsOneWidget);

        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();

        // Produk yang diarsipkan hilang dari daftar aktif dan Admin dapat membuka tab Diarsipkan
        expect(find.text('Menampilkan 6 dari 6 produk'), findsOneWidget);
        expect(find.text('Kaos Polos Uniqlo Oversize'), findsNothing);
        expect(find.byKey(const Key('product_tab_archived')), findsOneWidget);

        await _scrollAndTap(
          tester,
          find.byKey(const Key('product_tab_archived')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Kaos Polos Uniqlo Oversize'), findsOneWidget);
      },
    );

    testWidgets(
      'Owner: kelola harga modal, lihat keuntungan, serta tambah/ganti/hapus foto galeri',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        const firstPhotoPath = 'local/gallery/foto1.png';
        const secondPhotoPath = 'local/gallery/foto2.png';

        var pickStep = 0;
        Future<String?> fakePicker() async {
          pickStep++;
          if (pickStep == 1) {
            throw PlatformException(code: 'photo_access_denied');
          }
          if (pickStep == 2) {
            return firstPhotoPath;
          }
          return secondPhotoPath;
        }

        final authService = MockAuthService(simulatedDelay: Duration.zero);
        final productService = LocalProductService(
          simulatedDelay: Duration.zero,
        );

        await tester.pumpWidget(
          ThriftivyApp(
            authService: authService,
            productService: productService,
            onPickGalleryImage: fakePicker,
          ),
        );

        await _loginAs(tester, chipKey: 'chip_fill_owner');
        await _scrollAndTap(
          tester,
          find.byKey(const Key('roadmap_card_products')),
        );
        await tester.pumpAndSettle();

        // Owner melihat informasi Modal & Laba pada daftar produk
        expect(find.textContaining('Modal:'), findsWidgets);
        expect(find.textContaining('Laba:'), findsWidgets);

        // Tambah produk sebagai Owner dengan foto
        await tester.tap(find.byKey(const Key('add_product_fab')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('form_purchase_price')), findsOneWidget);

        // Simulasi error membaca galeri
        await _scrollAndTap(tester, find.byKey(const Key('pick_image_button')));
        await tester.pumpAndSettle();
        expect(find.textContaining('Gagal mengakses galeri'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Pilih foto pertama dari galeri
        await _scrollAndTap(tester, find.byKey(const Key('pick_image_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('change_image_button')), findsOneWidget);
        expect(find.byKey(const Key('remove_image_button')), findsOneWidget);

        // Validasi harga modal negatif untuk Owner
        await tester.enterText(
          find.byKey(const Key('form_product_code')),
          'TF-OWN-888',
        );
        await tester.enterText(
          find.byKey(const Key('form_product_name')),
          'Jaket Workwear Carhartt',
        );
        await tester.enterText(
          find.byKey(const Key('form_product_size')),
          'XL',
        );
        await tester.enterText(
          find.byKey(const Key('form_product_color')),
          'Cokelat',
        );
        await tester.enterText(
          find.byKey(const Key('form_product_condition')),
          '9/10',
        );
        await tester.enterText(
          find.byKey(const Key('form_purchase_price')),
          '-50',
        );
        await tester.enterText(
          find.byKey(const Key('form_selling_price')),
          '250000',
        );
        await tester.enterText(
          find.byKey(const Key('form_product_description')),
          'Kanvas tebal terawat.',
        );
        await _scrollAndTap(tester, find.byKey(const Key('form_save_button')));
        await tester.pump();
        expect(find.text('Harga modal tidak boleh negatif.'), findsOneWidget);

        // Perbaiki harga modal dan simpan
        await tester.enterText(
          find.byKey(const Key('form_purchase_price')),
          '150000',
        );
        await _scrollAndTap(tester, find.byKey(const Key('form_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Jaket Workwear Carhartt'), findsOneWidget);
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Buka detail produk: pastikan Harga Modal & Estimasi Keuntungan tampil
        await _scrollAndTap(tester, find.text('Jaket Workwear Carhartt'));
        await tester.pumpAndSettle();
        expect(find.text('Harga Modal'), findsOneWidget);
        expect(find.text('Rp 150.000'), findsOneWidget);
        expect(find.text('Estimasi Keuntungan'), findsOneWidget);
        expect(find.text('Rp 100.000'), findsOneWidget);

        // Edit produk: tampil foto lama -> ganti foto -> simpan
        await _scrollAndTap(
          tester,
          find.byKey(const Key('detail_edit_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('change_image_button')), findsOneWidget);

        await _scrollAndTap(
          tester,
          find.byKey(const Key('change_image_button')),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(tester, find.byKey(const Key('form_save_button')));
        await tester.pumpAndSettle();

        final productsAfterReplace = await productService.getProducts();
        final replacedProduct = productsAfterReplace.firstWhere(
          (p) => p.productCode == 'TF-OWN-888',
        );
        expect(replacedProduct.imagePath, secondPhotoPath);

        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Edit lagi: hapus foto produk -> simpan -> imagePath menjadi null
        await _scrollAndTap(
          tester,
          find.byKey(const Key('detail_edit_button')),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('remove_image_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('pick_image_button')), findsOneWidget);

        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        await _scrollAndTap(tester, find.byKey(const Key('form_save_button')));
        await tester.pumpAndSettle();

        final productsAfterRemove = await productService.getProducts();
        final removedPhotoProduct = productsAfterRemove.firstWhere(
          (p) => p.productCode == 'TF-OWN-888',
        );
        expect(removedPhotoProduct.imagePath, isNull);
      },
    );

    testWidgets(
      'Kartu roadmap Produk, Booking, dan Pesanan membuka halaman masing-masing',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final authService = MockAuthService(simulatedDelay: Duration.zero);
        final productService = LocalProductService(
          simulatedDelay: Duration.zero,
        );
        final bookingService = LocalBookingService(
          productService: productService,
          simulatedDelay: Duration.zero,
        );

        await tester.pumpWidget(
          ThriftivyApp(
            authService: authService,
            productService: productService,
            bookingService: bookingService,
          ),
        );

        await _loginAs(tester, chipKey: 'chip_fill_owner');

        // Tap kartu roadmap Booking Live & WhatsApp -> langsung membuka Daftar Booking
        await _scrollAndTap(
          tester,
          find.byKey(const Key('roadmap_card_bookings')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Daftar Booking'), findsOneWidget);

        // Kembali ke Dashboard dari Daftar Booking
        await tester.tap(
          find.byKey(const Key('bookings_back_dashboard_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Halo, Owner Thriftivy!'), findsOneWidget);

        // Tap menu Booking di Sidebar -> membuka Daftar Booking
        await _scrollAndTap(
          tester,
          find.byKey(const Key('dashboard_menu_button')),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('drawer_menu_bookings')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Daftar Booking'), findsOneWidget);

        // Kembali ke Dashboard via tombol Dashboard
        await tester.tap(
          find.byKey(const Key('bookings_back_dashboard_button')),
        );
        await tester.pumpAndSettle();

        // Tap menu Pesanan di Sidebar -> membuka halaman Order Management
        await _scrollAndTap(
          tester,
          find.byKey(const Key('dashboard_menu_button')),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('drawer_menu_orders')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pesanan'), findsOneWidget);
        expect(
          find.textContaining('Menu Pesanan belum dikembangkan'),
          findsNothing,
        );

        // Kembali ke Dashboard dari Order Management
        await tester.tap(find.byKey(const Key('orders_back_dashboard_button')));
        await tester.pumpAndSettle();
        expect(find.text('Halo, Owner Thriftivy!'), findsOneWidget);

        // Tap kartu roadmap Katalog & Stok Produk -> langsung membuka ProductListScreen
        await _scrollAndTap(
          tester,
          find.byKey(const Key('roadmap_card_products')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Produk & Stok'), findsOneWidget);
        expect(find.text('Menampilkan 6 dari 6 produk'), findsOneWidget);
      },
    );
  });
}
