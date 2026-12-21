import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thriftivy_mobile/main.dart';
import 'package:thriftivy_mobile/models/booking.dart';
import 'package:thriftivy_mobile/models/order.dart';
import 'package:thriftivy_mobile/models/product.dart';
import 'package:thriftivy_mobile/models/user_role.dart';
import 'package:thriftivy_mobile/services/auth_service.dart';
import 'package:thriftivy_mobile/services/booking_service.dart';
import 'package:thriftivy_mobile/services/order_service.dart';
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

void _attachRelations(
  LocalProductService productService,
  LocalBookingService bookingService,
  LocalOrderService orderService,
) {
  productService.attachRelationChecker((productId) async {
    final bookings = (await bookingService.getBookings()).where(
      (b) => b.productId == productId,
    );
    final orders = (await orderService.getOrders()).where(
      (o) => o.productId == productId,
    );
    final hasPaidOrder = orders.any(
      (o) =>
          o.status == OrderStatus.completed &&
          o.paymentStatus == PaymentStatus.paid,
    );
    return ProductTransactionRelations(
      hasBookings: bookings.isNotEmpty,
      hasActiveBooking: bookings.any((b) => b.status == BookingStatus.active),
      hasOrders: orders.isNotEmpty,
      hasPendingOrder: orders.any(
        (o) =>
            o.status == OrderStatus.pending &&
            o.paymentStatus == PaymentStatus.unpaid,
      ),
      hasPaidOrder: hasPaidOrder,
      hasPayments: hasPaidOrder,
    );
  });
}

void main() {
  group('Model Product arsip & serialisasi', () {
    test('Product.toJson dan fromJson menjaga metadata arsip', () {
      final archivedAt = DateTime(2026, 12, 20, 10, 30);
      final original = Product(
        id: 'prod-arch',
        productCode: 'TF-ARC-001',
        productName: 'Zara Blazer Vintage',
        brand: 'Zara',
        category: 'Baju',
        size: 'M',
        color: 'Cokelat',
        condition: '9/10',
        description: 'Produk contoh arsip.',
        purchasePrice: 80000,
        sellingPrice: 175000,
        status: ProductStatus.available,
        createdAt: DateTime(2026, 12, 10, 9, 0),
        isArchived: true,
        archivedAt: archivedAt,
        archivedBy: 'owner-1',
      );

      final decoded = Product.fromJson(original.toJson());
      expect(decoded.isArchived, isTrue);
      expect(decoded.archivedAt, archivedAt);
      expect(decoded.archivedBy, 'owner-1');
    });

    test(
      'Product.fromJson default isArchived false jika tidak ada di JSON',
      () {
        final json = {
          'id': 'prod-x',
          'productCode': 'TF-X-001',
          'productName': 'Kemeja',
          'brand': 'Uniqlo',
          'category': 'Baju',
          'size': 'L',
          'color': 'Putih',
          'condition': '9/10',
          'description': 'Bagus',
          'purchasePrice': 50000,
          'sellingPrice': 100000,
          'status': 'available',
          'createdAt': DateTime(2026, 12, 10).toIso8601String(),
        };
        final decoded = Product.fromJson(json);
        expect(decoded.isArchived, isFalse);
        expect(decoded.archivedAt, isNull);
        expect(decoded.archivedBy, isNull);
      },
    );
  });

  group('Aturan bisnis hapus & arsip produk (service)', () {
    late LocalProductService productService;
    late LocalBookingService bookingService;
    late LocalOrderService orderService;

    setUp(() {
      productService = LocalProductService(simulatedDelay: Duration.zero);
      bookingService = LocalBookingService(
        productService: productService,
        simulatedDelay: Duration.zero,
      );
      orderService = LocalOrderService(
        bookingService: bookingService,
        productService: productService,
        simulatedDelay: Duration.zero,
      );
      _attachRelations(productService, bookingService, orderService);
    });

    test(
      'Owner dapat menghapus permanen produk tanpa relasi transaksi',
      () async {
        // prod-001 tidak punya booking atau order di seed data
        await productService.deleteProduct(
          'prod-001',
          actorRole: UserRole.owner,
        );
        final products = await productService.getProducts();
        expect(products.any((p) => p.id == 'prod-001'), isFalse);
      },
    );

    test('Produk arsip tidak dapat dihapus permanen sebelum diaktifkan kembali', () async {
      await productService.archiveProduct(
        'prod-005',
        actorRole: UserRole.owner,
      );
      final info = await productService.getProductLifecycleInfo(
        'prod-005',
        actorRole: UserRole.owner,
      );
      expect(info.canDelete, isFalse);
      await expectLater(
        () =>
            productService.deleteProduct('prod-005', actorRole: UserRole.owner),
        throwsA(isA<ProductException>()),
      );

      await productService.restoreProduct(
        'prod-005',
        actorRole: UserRole.owner,
      );
      await productService.deleteProduct('prod-005', actorRole: UserRole.owner);
      final products = await productService.getProducts();
      expect(products.any((p) => p.id == 'prod-005'), isFalse);
    });

    test(
      'Produk arsip tidak dapat dihapus permanen sebelum diaktifkan kembali',
      () async {
        await productService.archiveProduct(
          'prod-005',
          actorRole: UserRole.owner,
        );
        final info = await productService.getProductLifecycleInfo(
          'prod-005',
          actorRole: UserRole.owner,
        );
        expect(info.canDelete, isFalse);
        await expectLater(
          () => productService.deleteProduct(
            'prod-005',
            actorRole: UserRole.owner,
          ),
          throwsA(isA<ProductException>()),
        );

        await productService.restoreProduct(
          'prod-005',
          actorRole: UserRole.owner,
        );
        await productService.deleteProduct(
          'prod-005',
          actorRole: UserRole.owner,
        );
        final products = await productService.getProducts();
        expect(products.any((p) => p.id == 'prod-005'), isFalse);
      },
    );

    test(
      'Admin dapat menghapus permanen produk baru tanpa relasi transaksi dan mengaktifkan kembali arsip',
      () async {
        // prod-001 tidak punya booking atau order di seed data
        await productService.archiveProduct(
          'prod-001',
          actorRole: UserRole.admin,
        );
        final restored = await productService.restoreProduct(
          'prod-001',
          actorRole: UserRole.admin,
        );
        expect(restored.isArchived, isFalse);

        await productService.deleteProduct(
          'prod-001',
          actorRole: UserRole.admin,
        );
        final products = await productService.getProducts();
        expect(products.any((p) => p.id == 'prod-001'), isFalse);

        // Pastikan hak akses harga modal dan keuntungan tetap khusus Owner
        expect(UserRole.admin.canViewPurchasePrice, isFalse);
        expect(UserRole.admin.canEditPurchasePrice, isFalse);
        expect(UserRole.admin.canViewProfit, isFalse);
      },
    );

    test(
      'Admin ditolak menghapus permanen produk yang pernah dibooking (termasuk cancelled)',
      () async {
        final booking = await bookingService.createBooking(
          productId: 'prod-003',
          customerName: 'Siti',
          customerPhone: '081234567892',
          source: BookingSource.whatsapp,
        );
        await bookingService.cancelBooking(booking.id);

        final info = await productService.getProductLifecycleInfo(
          'prod-003',
          actorRole: UserRole.admin,
        );
        expect(info.hasBookings, isTrue);
        expect(info.canDelete, isFalse);
        expect(info.deleteBlockReason, contains('Admin tidak dapat menghapus'));

        await expectLater(
          () => productService.deleteProduct(
            'prod-003',
            actorRole: UserRole.admin,
          ),
          throwsA(isA<ProductException>()),
        );
      },
    );

    test(
      'Admin ditolak menghapus permanen produk yang pernah masuk order (termasuk cancelled)',
      () async {
        final booking = await bookingService.createBooking(
          productId: 'prod-005',
          customerName: 'Dina',
          customerPhone: '081234567893',
          source: BookingSource.tiktokLive,
        );
        final order = await orderService.createOrderFromBooking(
          bookingId: booking.id,
        );
        await orderService.cancelOrder(order.id);

        final info = await productService.getProductLifecycleInfo(
          'prod-005',
          actorRole: UserRole.admin,
        );
        expect(info.hasOrders, isTrue);
        expect(info.canDelete, isFalse);
        expect(info.deleteBlockReason, contains('Admin tidak dapat menghapus'));

        await expectLater(
          () => productService.deleteProduct(
            'prod-005',
            actorRole: UserRole.admin,
          ),
          throwsA(isA<ProductException>()),
        );
      },
    );

    test(
      'Produk dengan booking aktif tidak dapat dihapus atau diarsipkan',
      () async {
        // prod-002 memiliki book-001 (active) di seed data
        final info = await productService.getProductLifecycleInfo(
          'prod-002',
          actorRole: UserRole.owner,
        );
        expect(info.hasActiveBooking, isTrue);
        expect(info.canDelete, isFalse);
        expect(info.canArchive, isFalse);

        await expectLater(
          () => productService.deleteProduct(
            'prod-002',
            actorRole: UserRole.owner,
          ),
          throwsA(isA<ProductException>()),
        );
        await expectLater(
          () => productService.archiveProduct(
            'prod-002',
            actorRole: UserRole.owner,
          ),
          throwsA(isA<ProductException>()),
        );
      },
    );

    test('Produk dengan pesanan pending belum dibayar tidak dapat diarsipkan atau dihapus', () async {
      // Konversi booking aktif prod-002 -> order pending/unpaid (produk tetap Booked)
      final order = await orderService.createOrderFromBooking(
        bookingId: 'book-001',
      );
      expect(order.status, OrderStatus.pending);
      expect(order.paymentStatus, PaymentStatus.unpaid);

      final info = await productService.getProductLifecycleInfo(
        'prod-002',
        actorRole: UserRole.owner,
      );
      expect(info.hasPendingOrder, isTrue);
      expect(info.canDelete, isFalse);
      expect(info.canArchive, isFalse);

      await expectLater(
        () => productService.archiveProduct(
          'prod-002',
          actorRole: UserRole.owner,
        ),
        throwsA(isA<ProductException>()),
      );
      await expectLater(
        () =>
            productService.deleteProduct('prod-002', actorRole: UserRole.owner),
        throwsA(isA<ProductException>()),
      );
    });

    test('Produk dengan riwayat booking cancelled tidak bisa dihapus permanen, bisa diarsipkan, tidak bisa dibooking, dan bisa diaktifkan kembali oleh Owner', () async {
      final booking = await bookingService.createBooking(
        productId: 'prod-003',
        customerName: 'Budi',
        customerPhone: '081234567890',
        source: BookingSource.whatsapp,
      );
      await bookingService.cancelBooking(booking.id);

      // Setelah batal, status produk kembali Available tetapi masih punya riwayat booking
      final info = await productService.getProductLifecycleInfo(
        'prod-003',
        actorRole: UserRole.owner,
      );
      expect(info.hasBookings, isTrue);
      expect(info.hasActiveBooking, isFalse);
      expect(info.canDelete, isFalse);
      expect(info.canArchive, isTrue);

      // Hapus permanen ditolak
      await expectLater(
        () =>
            productService.deleteProduct('prod-003', actorRole: UserRole.owner),
        throwsA(isA<ProductException>()),
      );

      // Arsipkan berhasil, status tetap Available, tidak muncul di filter aktif
      final archived = await productService.archiveProduct(
        'prod-003',
        actorRole: UserRole.owner,
      );
      expect(archived.isArchived, isTrue);
      expect(archived.status, ProductStatus.available);

      final allProducts = await productService.getProducts();
      expect(
        productService
            .filterProducts(products: allProducts, isArchived: false)
            .any((p) => p.id == 'prod-003'),
        isFalse,
      );
      expect(
        productService
            .filterProducts(products: allProducts, isArchived: true)
            .any((p) => p.id == 'prod-003'),
        isTrue,
      );

      // Produk arsip tidak boleh dibooking baru
      await expectLater(
        () => bookingService.createBooking(
          productId: 'prod-003',
          customerName: 'Ani',
          customerPhone: '081234567891',
          source: BookingSource.tiktokLive,
        ),
        throwsA(isA<BookingException>()),
      );

      // Riwayat booking tetap utuh
      final historyBooking = await bookingService.getBookingById(booking.id);
      expect(historyBooking, isNotNull);
      expect(historyBooking!.status, BookingStatus.cancelled);

      // Aktifkan kembali oleh Owner berhasil
      final restored = await productService.restoreProduct(
        'prod-003',
        actorRole: UserRole.owner,
      );
      expect(restored.isArchived, isFalse);
      expect(restored.status, ProductStatus.available);
    });

    test('Produk Sold dapat diarsipkan tanpa mengubah status, namun tidak dapat dihapus atau diaktifkan kembali', () async {
      // prod-004 berstatus Sold dan memiliki book-002 (converted) di seed data
      final infoBefore = await productService.getProductLifecycleInfo(
        'prod-004',
        actorRole: UserRole.owner,
      );
      expect(infoBefore.canDelete, isFalse);
      expect(infoBefore.canArchive, isTrue);

      final archived = await productService.archiveProduct(
        'prod-004',
        actorRole: UserRole.owner,
      );
      expect(archived.isArchived, isTrue);
      expect(archived.status, ProductStatus.sold);

      final infoAfter = await productService.getProductLifecycleInfo(
        'prod-004',
        actorRole: UserRole.owner,
      );
      expect(infoAfter.canRestore, isFalse);

      await expectLater(
        () => productService.restoreProduct(
          'prod-004',
          actorRole: UserRole.owner,
        ),
        throwsA(isA<ProductException>()),
      );

      // Riwayat booking lama tetap tersimpan
      final oldBooking = await bookingService.getBookingById('book-002');
      expect(oldBooking, isNotNull);
      expect(oldBooking!.productId, 'prod-004');
    });
  });

  group('UI Dialog, Detail Produk, dan Tab Arsip', () {
    testWidgets(
      'Owner melihat dialog hapus tanpa teks lokal, tanpa info Penyimpanan, tab Diarsipkan, dan blokir arsip pada booking aktif',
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
        await _scrollAndTap(
          tester,
          find.byKey(const Key('roadmap_card_products')),
        );
        await tester.pumpAndSettle();

        // Owner melihat tab Aktif & Diarsipkan
        expect(find.byKey(const Key('product_tab_active')), findsOneWidget);
        expect(find.byKey(const Key('product_tab_archived')), findsOneWidget);

        // Buka produk dengan booking aktif (prod-002) lewat pencarian
        await tester.enterText(
          find.byKey(const Key('product_search_field')),
          'TF-CL-002',
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(tester, find.text('Work Pants 874 Dickies'));
        await tester.pumpAndSettle();

        expect(find.text('Penyimpanan'), findsNothing);
        expect(find.text('Server'), findsNothing);
        expect(find.text('Lokal Sementara'), findsNothing);
        expect(
          find.byKey(const Key('detail_archive_blocked_banner')),
          findsOneWidget,
        );

        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();

        // Buka produk bersih (prod-006: Pleated Trouser Zara) dan uji dialog hapus permanen
        await tester.enterText(
          find.byKey(const Key('product_search_field')),
          'TF-CL-006',
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(tester, find.text('Pleated Trouser Zara'));
        await tester.pumpAndSettle();

        // Pastikan tombol berlabel 'Hapus Permanen' tampil untuk produk baru/bersih
        expect(find.byKey(const Key('detail_delete_button')), findsOneWidget);
        expect(find.text('Hapus Permanen'), findsOneWidget);

        await _scrollAndTap(
          tester,
          find.byKey(const Key('detail_delete_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.text(
            "Apakah Anda yakin ingin menghapus produk 'Pleated Trouser Zara' (TF-CL-006)?",
          ),
          findsOneWidget,
        );
        expect(find.textContaining('daftar produk lokal'), findsNothing);
        expect(find.text('Hapus Permanen'), findsNWidgets(2));

        await tester.tap(find.byKey(const Key('confirm_delete_accept')));
        await tester.pumpAndSettle();

        await _scrollAndTap(
          tester,
          find.byKey(const Key('reset_filter_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pleated Trouser Zara'), findsNothing);
        expect(find.text('Menampilkan 5 dari 5 produk'), findsOneWidget);

        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        // Arsipkan prod-004 (Sold) lalu verifikasi muncul di tab Diarsipkan dan tidak bisa diaktifkan kembali
        await tester.enterText(
          find.byKey(const Key('product_search_field')),
          'TF-CL-004',
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.text('Double Knee Carpenter Carhartt'),
        );
        await tester.pumpAndSettle();

        await _scrollAndTap(
          tester,
          find.byKey(const Key('detail_archive_button')),
        );
        await tester.pumpAndSettle();
        expect(
          find.textContaining(
            "Apakah Anda yakin ingin mengarsipkan produk 'Double Knee Carpenter Carhartt' (TF-CL-004)?",
          ),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('confirm_archive_accept')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('detail_archived_banner')), findsOneWidget);
        expect(
          find.byKey(const Key('detail_restore_blocked_banner')),
          findsOneWidget,
        );

        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Kembali'));
        await tester.pumpAndSettle();

        // Reset pencarian: hilang dari tab Aktif
        await _scrollAndTap(
          tester,
          find.byKey(const Key('reset_filter_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Double Knee Carpenter Carhartt'), findsNothing);

        // Muncul di tab Diarsipkan
        await _scrollAndTap(
          tester,
          find.byKey(const Key('product_tab_archived')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Double Knee Carpenter Carhartt'), findsOneWidget);
        expect(find.text('Diarsipkan'), findsWidgets);
      },
    );
  });
}
