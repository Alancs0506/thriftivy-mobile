import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thriftivy_mobile/main.dart';
import 'package:thriftivy_mobile/models/booking.dart';
import 'package:thriftivy_mobile/models/product.dart';
import 'package:thriftivy_mobile/routes/app_routes.dart';
import 'package:thriftivy_mobile/services/auth_service.dart';
import 'package:thriftivy_mobile/services/booking_service.dart';
import 'package:thriftivy_mobile/services/order_service.dart';
import 'package:thriftivy_mobile/services/product_service.dart';
import 'package:thriftivy_mobile/theme/app_colors.dart';
import 'package:thriftivy_mobile/widgets/booking_status_badge.dart';
import 'package:thriftivy_mobile/widgets/product_image_view.dart';

class _ErrorBookingService extends LocalBookingService {
  _ErrorBookingService({required super.productService})
    : super(simulatedDelay: Duration.zero);

  bool shouldThrow = true;

  @override
  Future<List<Booking>> getBookings() async {
    if (shouldThrow) {
      throw const BookingException('Simulasi gagal memuat data booking.');
    }
    return super.getBookings();
  }
}

class _DelayedBookingService extends LocalBookingService {
  _DelayedBookingService({
    required super.productService,
    required this.completer,
  }) : super(simulatedDelay: Duration.zero);

  final Completer<List<Booking>> completer;

  @override
  Future<List<Booking>> getBookings() => completer.future;
}

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
}

Future<void> _pullToRefresh(WidgetTester tester) async {
  final content = find.byKey(const Key('bookings_content'));
  // Fling pertama memastikan daftar berada di posisi paling atas,
  // fling kedua memicu RefreshIndicator.
  await tester.fling(content, const Offset(0, 800), 1500);
  await tester.pumpAndSettle();
  await tester.fling(content, const Offset(0, 400), 1000);
  await tester.pumpAndSettle();
}

Future<void> _loginAndOpenBookings(
  WidgetTester tester, {
  required String chipKey,
}) async {
  await _scrollAndTap(tester, find.byKey(Key(chipKey)));
  await tester.enterText(
    find.byKey(const Key('login_password_field')),
    'simulasi123',
  );
  await _scrollAndTap(tester, find.byKey(const Key('login_submit_button')));
  await tester.pumpAndSettle();

  await _scrollAndTap(tester, find.byKey(const Key('dashboard_menu_button')));
  await tester.pumpAndSettle();
  await _scrollAndTap(tester, find.byKey(const Key('drawer_menu_bookings')));
  await tester.pumpAndSettle();
}

void main() {
  group('Halaman Booking List, Search, Filter, dan Navigasi', () {
    late LocalProductService productService;
    late LocalBookingService bookingService;

    setUp(() {
      productService = LocalProductService(
        simulatedDelay: Duration.zero,
        initialProducts: [
          Product(
            id: 'prod-a',
            productCode: 'TF-BJ-101',
            productName: 'Kemeja Flanel Uniqlo',
            brand: 'Uniqlo',
            category: 'Baju',
            size: 'L',
            color: 'Marun',
            condition: '9/10',
            description: 'Mulus',
            purchasePrice: 55000,
            sellingPrice: 120000,
            status: ProductStatus.booked,
            createdAt: DateTime(2026, 12, 10),
          ),
          Product(
            id: 'prod-b',
            productCode: 'TF-CL-102',
            productName: 'Work Pants Dickies',
            brand: 'Dickies',
            category: 'Celana',
            size: '32',
            color: 'Khaki',
            condition: '9/10',
            description: 'Bagus',
            purchasePrice: 90000,
            sellingPrice: 185000,
            status: ProductStatus.available,
            createdAt: DateTime(2026, 12, 11),
          ),
          Product(
            id: 'prod-c',
            productCode: 'TF-BJ-103',
            productName: 'Polo Shirt Fred Perry',
            brand: 'Fred Perry',
            category: 'Baju',
            size: 'M',
            color: 'Navy',
            condition: '9/10',
            description: 'Rapi',
            purchasePrice: 80000,
            sellingPrice: 165000,
            status: ProductStatus.sold,
            createdAt: DateTime(2026, 12, 12),
          ),
        ],
      );

      final storage = LocalBookingStorage(
        initialBookings: [
          Booking(
            id: 'b-1',
            bookingCode: 'BK-20261210-001',
            productId: 'prod-a',
            customerName: 'Siti Aisyah',
            customerPhone: '080000000101',
            source: BookingSource.tiktokLive,
            bookingDate: DateTime(2026, 12, 10, 19, 0),
            status: BookingStatus.active,
          ),
          Booking(
            id: 'b-2',
            bookingCode: 'BK-20261211-002',
            productId: 'prod-b',
            customerName: 'Budi Santoso',
            customerPhone: '080000000102',
            source: BookingSource.whatsapp,
            bookingDate: DateTime(2026, 12, 11, 14, 0),
            status: BookingStatus.expired,
          ),
          Booking(
            id: 'b-3',
            bookingCode: 'BK-20261211-003',
            productId: 'prod-b',
            customerName: 'Rina Wijaya',
            customerPhone: '080000000103',
            source: BookingSource.tiktokLive,
            bookingDate: DateTime(2026, 12, 11, 16, 0),
            status: BookingStatus.cancelled,
          ),
          Booking(
            id: 'b-4',
            bookingCode: 'BK-20261212-004',
            productId: 'prod-c',
            customerName: 'Andi Pratama',
            customerPhone: '080000000104',
            source: BookingSource.whatsapp,
            bookingDate: DateTime(2026, 12, 12, 10, 0),
            status: BookingStatus.converted,
          ),
          // Produk tidak ditemukan di ProductService (uji fallback aman)
          Booking(
            id: 'b-5',
            bookingCode: 'BK-20261212-005',
            productId: 'prod-missing',
            customerName: 'Dewi Lestari',
            customerPhone: '080000000105',
            source: BookingSource.whatsapp,
            bookingDate: DateTime(2026, 12, 12, 11, 0),
            status: BookingStatus.active,
          ),
        ],
      );

      bookingService = LocalBookingService(
        productService: productService,
        storage: storage,
        simulatedDelay: Duration.zero,
      );
    });

    testWidgets('Route guard menolak akses halaman Booking sebelum login', (
      WidgetTester tester,
    ) async {
      final authService = MockAuthService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(
        MaterialApp(
          initialRoute: AppRoutes.bookings,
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
      expect(find.text('Daftar Booking'), findsNothing);
    });

    testWidgets(
      'Owner dapat membuka Booking List, melihat data, dan fallback produk hilang',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final authService = MockAuthService(simulatedDelay: Duration.zero);
        await tester.pumpWidget(
          ThriftivyApp(
            authService: authService,
            productService: productService,
            bookingService: bookingService,
          ),
        );

        await _loginAndOpenBookings(tester, chipKey: 'chip_fill_owner');

        expect(find.text('Daftar Booking'), findsOneWidget);
        expect(find.text('Menampilkan 5 dari 5 booking'), findsOneWidget);
        expect(find.text('BK-20261212-005'), findsOneWidget);
        expect(find.text('Produk tidak ditemukan'), findsOneWidget);
        expect(find.text('Dewi Lestari'), findsOneWidget);

        // Verifikasi informasi lengkap kartu booking dari ProductService & BookingService
        expect(find.byType(ProductImageView), findsWidgets);
        expect(find.byType(BookingStatusBadge), findsWidgets);
        expect(find.text('BK-20261212-004'), findsOneWidget);
        expect(find.text('Polo Shirt Fred Perry'), findsOneWidget);
        expect(find.text('TF-BJ-103'), findsOneWidget);
        expect(find.text('Andi Pratama'), findsOneWidget);
        expect(find.text('080000000104'), findsOneWidget);
        expect(find.text('12/12/2026 • 10:00 WIB'), findsOneWidget);
        expect(find.text('WhatsApp'), findsWidgets);

        // Scroll ke bawah untuk memastikan item TikTok Live juga tampil rapi
        await tester.scrollUntilVisible(
          find.text('TikTok Live'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('TikTok Live'), findsWidgets);

        // Pastikan harga modal maupun keuntungan tidak tampil pada halaman Booking
        expect(find.textContaining('Modal'), findsNothing);
        expect(find.textContaining('Keuntungan'), findsNothing);
      },
    );

    testWidgets(
      'Admin dapat membuka Booking List, mencari kode/pembeli/produk, dan filter status',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final authService = MockAuthService(simulatedDelay: Duration.zero);
        await tester.pumpWidget(
          ThriftivyApp(
            authService: authService,
            productService: productService,
            bookingService: bookingService,
          ),
        );

        await _loginAndOpenBookings(tester, chipKey: 'chip_fill_admin');

        expect(find.text('Daftar Booking'), findsOneWidget);
        expect(find.textContaining('Modal'), findsNothing);

        // 1. Pencarian berdasarkan kode booking
        await tester.enterText(
          find.byKey(const Key('booking_search_field')),
          'BK-20261210-001',
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 1 dari 5 booking'), findsOneWidget);
        expect(find.text('Siti Aisyah'), findsOneWidget);

        // 2. Pencarian berdasarkan nama pembeli
        await tester.enterText(
          find.byKey(const Key('booking_search_field')),
          'Andi Pratama',
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 1 dari 5 booking'), findsOneWidget);
        expect(find.text('BK-20261212-004'), findsOneWidget);

        // 3. Pencarian berdasarkan nama produk
        await tester.enterText(
          find.byKey(const Key('booking_search_field')),
          'Work Pants Dickies',
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 2 dari 5 booking'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.text('Rina Wijaya'), findsOneWidget);

        // 4. Kombinasikan pencarian nama produk dengan filter status Cancelled
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_filter_cancelled')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 1 dari 5 booking'), findsOneWidget);
        expect(find.text('Rina Wijaya'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsNothing);

        // 5. Pencarian yang tidak cocok memunculkan empty search state
        await tester.enterText(
          find.byKey(const Key('booking_search_field')),
          'TidakAdaMatch999',
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('bookings_empty_state')), findsOneWidget);
        expect(find.text('Booking tidak ditemukan'), findsOneWidget);

        // 6. Reset filter mengembalikan seluruh daftar & filter status Active bekerja
        await _scrollAndTap(
          tester,
          find.byKey(const Key('empty_reset_filter_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 5 dari 5 booking'), findsOneWidget);

        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_filter_active')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 2 dari 5 booking'), findsOneWidget);
        expect(find.text('Siti Aisyah'), findsOneWidget);
        expect(find.text('Dewi Lestari'), findsOneWidget);

        // 7. Pencarian berdasarkan nomor WhatsApp & kode produk
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_filter_all')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('booking_search_field')),
          '080000000102',
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 1 dari 5 booking'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('booking_search_field')),
          'TF-BJ-103',
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 1 dari 5 booking'), findsOneWidget);
        expect(find.text('Andi Pratama'), findsOneWidget);

        // 8. Filter status Expired dan Converted
        await tester.enterText(
          find.byKey(const Key('booking_search_field')),
          '',
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_filter_expired')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 1 dari 5 booking'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsOneWidget);

        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_filter_converted')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 1 dari 5 booking'), findsOneWidget);
        expect(find.text('Andi Pratama'), findsOneWidget);

        // 9. Pull-to-Refresh memuat ulang data tanpa menghilangkan filter aktif
        expect(find.byKey(const Key('bookings_refresh_button')), findsNothing);
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_filter_all')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('booking_search_field')),
          'Andi Pratama',
        );
        await tester.pumpAndSettle();
        await _pullToRefresh(tester);
        expect(find.text('Menampilkan 1 dari 5 booking'), findsOneWidget);
        expect(find.text('BK-20261212-004'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('booking_search_field')),
          '',
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 5 dari 5 booking'), findsOneWidget);

        // 10. Navigasi kembali ke Dashboard dan Sidebar tetap berfungsi
        await tester.tap(
          find.byKey(const Key('bookings_back_dashboard_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Halo, Admin Thriftivy!'), findsOneWidget);

        // 11. Admin membuka Booking List melalui kartu Dashboard Roadmap
        await _scrollAndTap(
          tester,
          find.byKey(const Key('roadmap_card_bookings')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Daftar Booking'), findsOneWidget);
        expect(find.text('Menampilkan 5 dari 5 booking'), findsOneWidget);
      },
    );

    testWidgets(
      'Empty state tampil ketika belum ada data booking sama sekali',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final emptyBookingService = LocalBookingService(
          productService: productService,
          storage: LocalBookingStorage(initialBookings: const []),
          simulatedDelay: Duration.zero,
        );
        final authService = MockAuthService(simulatedDelay: Duration.zero);

        await tester.pumpWidget(
          ThriftivyApp(
            authService: authService,
            productService: productService,
            bookingService: emptyBookingService,
          ),
        );

        await _loginAndOpenBookings(tester, chipKey: 'chip_fill_owner');

        expect(find.byKey(const Key('bookings_empty_state')), findsOneWidget);
        expect(find.text('Belum ada data booking'), findsOneWidget);
      },
    );

    testWidgets('Error state tampil ketika pengambilan data booking gagal', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final errorBookingService = _ErrorBookingService(
        productService: productService,
      );
      final authService = MockAuthService(simulatedDelay: Duration.zero);

      await tester.pumpWidget(
        ThriftivyApp(
          authService: authService,
          productService: productService,
          bookingService: errorBookingService,
        ),
      );

      await _loginAndOpenBookings(tester, chipKey: 'chip_fill_owner');

      expect(find.byKey(const Key('bookings_error')), findsOneWidget);
      expect(
        find.textContaining('Simulasi gagal memuat data booking'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('bookings_retry_button')), findsOneWidget);

      // Uji tombol Muat Ulang berhasil memulihkan daftar saat service normal
      errorBookingService.shouldThrow = false;
      await _scrollAndTap(
        tester,
        find.byKey(const Key('bookings_retry_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bookings_error')), findsNothing);
      expect(find.text('Menampilkan 2 dari 2 booking'), findsOneWidget);
    });

    testWidgets(
      'Loading state tampil saat mengambil data booking dan badge warna konsisten',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final completer = Completer<List<Booking>>();
        final delayedBookingService = _DelayedBookingService(
  productService: productService,
  completer: completer,
);

final testOrderService = LocalOrderService(
  bookingService: delayedBookingService,
  productService: productService,
  simulatedDelay: Duration.zero,
);

final authService = MockAuthService(simulatedDelay: Duration.zero);
        await tester.pumpWidget(
          ThriftivyApp(
            authService: authService,
            productService: productService,
            bookingService: delayedBookingService,
            orderService: testOrderService,
          ),
        );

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

        await _scrollAndTap(
          tester,
          find.byKey(const Key('roadmap_card_bookings')),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));

        expect(find.byKey(const ValueKey('bookings_loading')), findsOneWidget);
        expect(find.text('Memuat daftar booking lokal...'), findsOneWidget);

        completer.complete(await bookingService.getBookings());
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('bookings_loading')), findsNothing);
        expect(find.text('Menampilkan 5 dari 5 booking'), findsOneWidget);

        // Verifikasi warna status badge sesuai tema:
        // Active (hijau), Expired (abu-abu), Cancelled (merah), Converted (coral)
        expect(BookingStatus.active.textColor, AppColors.statusAvailable);
        expect(BookingStatus.expired.textColor, const Color(0xFF5F5A58));
        expect(BookingStatus.cancelled.textColor, const Color(0xFFC62828));
        expect(BookingStatus.converted.textColor, AppColors.coralRedDark);
      },
    );
  });
}
