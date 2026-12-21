import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thriftivy_mobile/main.dart';
import 'package:thriftivy_mobile/models/booking.dart';
import 'package:thriftivy_mobile/models/product.dart';
import 'package:thriftivy_mobile/services/auth_service.dart';
import 'package:thriftivy_mobile/services/booking_service.dart';
import 'package:thriftivy_mobile/services/product_service.dart';

Future<void> _scrollAndTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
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

Future<void> _openAddBookingForm(WidgetTester tester) async {
  await _scrollAndTap(tester, find.byKey(const Key('add_booking_fab')));
  await tester.pumpAndSettle();
}

Future<void> _openBookingDetail(WidgetTester tester, String bookingCode) async {
  final codeFinder = find.text(bookingCode);
  await tester.scrollUntilVisible(
    codeFinder,
    200,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
  await tester.ensureVisible(codeFinder);
  await tester.pumpAndSettle();
  await tester.tap(codeFinder);
  await tester.pumpAndSettle();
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

Product _makeProduct({
  required String id,
  required String code,
  required String name,
  required ProductStatus status,
}) {
  return Product(
    id: id,
    productCode: code,
    productName: name,
    brand: 'Uniqlo',
    category: 'Baju',
    size: 'L',
    color: 'Marun',
    condition: '9/10 - Mulus',
    description: 'Produk contoh untuk pengujian alur booking.',
    purchasePrice: 55000,
    sellingPrice: 120000,
    status: status,
    createdAt: DateTime(2026, 12, 10),
  );
}

class _CountingBookingService extends LocalBookingService {
  _CountingBookingService({
    required super.productService,
    required super.storage,
    required super.simulatedDelay,
  });

  int getBookingsCalls = 0;

  @override
  Future<List<Booking>> getBookings() {
    getBookingsCalls++;
    return super.getBookings();
  }
}

void main() {
  group('Step 8: Form Tambah Booking, Detail Booking, dan Pembatalan', () {
    late LocalProductService productService;
    late LocalBookingService bookingService;

    setUp(() {
      productService = LocalProductService(
        simulatedDelay: Duration.zero,
        initialProducts: [
          _makeProduct(
            id: 'prod-avail',
            code: 'TF-BJ-101',
            name: 'Kemeja Flanel Uniqlo',
            status: ProductStatus.available,
          ),
          _makeProduct(
            id: 'prod-booked',
            code: 'TF-BJ-103',
            name: 'Jaket Denim Zara',
            status: ProductStatus.booked,
          ),
          _makeProduct(
            id: 'prod-sold',
            code: 'TF-CL-104',
            name: 'Celana Kargo Carhartt',
            status: ProductStatus.sold,
          ),
          _makeProduct(
            id: 'prod-avail-active',
            code: 'TF-BJ-105',
            name: 'Hoodie Fleece Uniqlo',
            status: ProductStatus.available,
          ),
        ],
      );

      bookingService = LocalBookingService(
        productService: productService,
        storage: LocalBookingStorage(
          initialBookings: [
            Booking(
              id: 'b-active',
              bookingCode: 'BK-20261210-001',
              productId: 'prod-booked',
              customerName: 'Siti Aisyah',
              customerPhone: '081234567801',
              source: BookingSource.tiktokLive,
              bookingDate: DateTime(2026, 12, 10, 19, 0),
              status: BookingStatus.active,
              notes: 'Keep sampai jam 9 malam',
            ),
            Booking(
              id: 'b-converted',
              bookingCode: 'BK-20261211-002',
              productId: 'prod-sold',
              customerName: 'Andi Pratama',
              customerPhone: '081234567802',
              source: BookingSource.whatsapp,
              bookingDate: DateTime(2026, 12, 11, 14, 0),
              status: BookingStatus.converted,
            ),
            Booking(
              id: 'b-cancelled',
              bookingCode: 'BK-20261211-003',
              productId: 'prod-avail',
              customerName: 'Rina Wijaya',
              customerPhone: '081234567803',
              source: BookingSource.whatsapp,
              bookingDate: DateTime(2026, 12, 11, 16, 0),
              status: BookingStatus.cancelled,
            ),
            Booking(
              id: 'b-active-available',
              bookingCode: 'BK-20261212-004',
              productId: 'prod-avail-active',
              customerName: 'Dewi Lestari',
              customerPhone: '081234567804',
              source: BookingSource.tiktokLive,
              bookingDate: DateTime(2026, 12, 12, 11, 0),
              status: BookingStatus.active,
            ),
          ],
        ),
        simulatedDelay: Duration.zero,
      );
    });

    testWidgets(
      'Admin: validasi form, hanya produk Available yang dapat dipilih, dan simpan mengubah status produk menjadi Booked',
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
        await _openAddBookingForm(tester);

        expect(find.text('Tambah Booking'), findsOneWidget);

        // Validasi seluruh field wajib saat form kosong
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_form_save_button')),
        );
        await tester.pump();
        expect(find.text('Produk wajib dipilih.'), findsOneWidget);
        expect(find.text('Nama pelanggan wajib diisi.'), findsOneWidget);
        expect(find.text('Nomor WhatsApp wajib diisi.'), findsOneWidget);
        expect(find.text('Sumber booking wajib dipilih.'), findsOneWidget);

        // Hanya produk Available tanpa booking aktif yang dapat dipilih
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_form_product_dropdown')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('TF-BJ-101'), findsWidgets);
        expect(find.textContaining('TF-BJ-103'), findsNothing);
        expect(find.textContaining('TF-CL-104'), findsNothing);
        expect(find.textContaining('TF-BJ-105'), findsNothing);

        await tester.tap(find.textContaining('TF-BJ-101').last);
        await tester.pumpAndSettle();

        // Kode dan nama produk terisi otomatis
        expect(find.text('TF-BJ-101'), findsOneWidget);
        expect(find.text('Kemeja Flanel Uniqlo'), findsOneWidget);

        // Validasi nomor WhatsApp
        await tester.enterText(
          find.byKey(const Key('booking_form_customer_phone')),
          '123',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_form_save_button')),
        );
        await tester.pump();
        expect(find.text('Nomor WhatsApp minimal 8 digit.'), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('booking_form_customer_phone')),
          '0812abc',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_form_save_button')),
        );
        await tester.pump();
        expect(
          find.text('Nomor WhatsApp hanya boleh berisi angka.'),
          findsOneWidget,
        );

        // Lengkapi data dan simpan
        await tester.enterText(
          find.byKey(const Key('booking_form_customer_name')),
          'Budi Santoso',
        );
        await tester.enterText(
          find.byKey(const Key('booking_form_customer_phone')),
          '081234567899',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_form_source_whatsapp')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('booking_form_notes')),
          'Booking via chat malam',
        );
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_form_save_button')),
        );
        await tester.pumpAndSettle();

        // Kembali ke Booking List dengan data terbaru dan SnackBar berhasil
        expect(find.text('Daftar Booking'), findsOneWidget);
        expect(find.text('Menampilkan 5 dari 5 booking'), findsOneWidget);
        expect(find.text('Budi Santoso'), findsOneWidget);
        expect(find.textContaining('berhasil ditambahkan'), findsOneWidget);

        // Status produk berubah menjadi Booked
        final products = await productService.getProducts();
        final bookedProduct = products.firstWhere((p) => p.id == 'prod-avail');
        expect(bookedProduct.status, ProductStatus.booked);

        // Produk yang baru dibooking tidak lagi dapat dipilih
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        await _openAddBookingForm(tester);
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_form_product_dropdown')),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('TF-BJ-101'), findsNothing);
      },
    );

    testWidgets('Tombol Batal menutup form tanpa menyimpan booking', (
      WidgetTester tester,
    ) async {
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
      await _openAddBookingForm(tester);

      await _scrollAndTap(
        tester,
        find.byKey(const Key('booking_form_cancel_button')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Daftar Booking'), findsOneWidget);
      expect(find.text('Menampilkan 4 dari 4 booking'), findsOneWidget);
    });

    testWidgets(
      'Owner: detail booking informatif dan pembatalan mengembalikan status produk menjadi Available',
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
        await _openBookingDetail(tester, 'BK-20261210-001');

        // Informasi detail booking
        expect(find.text('Detail Booking'), findsOneWidget);
        expect(find.text('BK-20261210-001'), findsOneWidget);
        expect(find.text('Jaket Denim Zara'), findsOneWidget);
        expect(find.text('TF-BJ-103'), findsOneWidget);
        expect(find.text('Siti Aisyah'), findsOneWidget);
        expect(find.text('081234567801'), findsOneWidget);
        expect(find.text('TikTok Live'), findsOneWidget);
        expect(find.text('10/12/2026 • 19:00 WIB'), findsOneWidget);
        expect(find.text('Active'), findsWidgets);
        expect(find.text('Keep sampai jam 9 malam'), findsOneWidget);

        // Detail produk ditampilkan dari model produk
        expect(find.text('Brand'), findsOneWidget);
        expect(find.text('Uniqlo'), findsOneWidget);
        expect(find.text('Kategori'), findsOneWidget);
        expect(find.text('Baju'), findsOneWidget);
        expect(find.text('Ukuran'), findsOneWidget);
        expect(find.text('L'), findsOneWidget);
        expect(find.text('Warna'), findsOneWidget);
        expect(find.text('Marun'), findsOneWidget);
        expect(find.text('Kondisi'), findsOneWidget);
        expect(find.text('9/10 - Mulus'), findsOneWidget);

        // Owner tetap tidak melihat informasi harga modal pada halaman booking
        expect(find.textContaining('Modal'), findsNothing);
        expect(find.textContaining('Keuntungan'), findsNothing);

        // Dialog konfirmasi sebelum pembatalan
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_detail_cancel_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Batalkan Booking?'), findsOneWidget);

        // Batal pada dialog tidak mengubah apa pun
        await tester.tap(
          find.byKey(const Key('confirm_cancel_booking_cancel')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Active'), findsWidgets);

        // Konfirmasi pembatalan
        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_detail_cancel_button')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('confirm_cancel_booking_accept')),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('berhasil dibatalkan'), findsOneWidget);
        expect(
          find.byKey(const Key('booking_detail_cancel_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('booking_detail_cancel_blocked')),
          findsOneWidget,
        );

        final products = await productService.getProducts();
        final releasedProduct = products.firstWhere(
          (p) => p.id == 'prod-booked',
        );
        expect(releasedProduct.status, ProductStatus.available);

        // Kembali ke Booking List: status terbaru langsung terlihat
        await tester.pump(const Duration(seconds: 5));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('booking_detail_back_button')));
        await tester.pumpAndSettle();

        expect(find.text('Daftar Booking'), findsOneWidget);
        // Daftar masih berada di posisi bawah setelah kembali dari detail,
        // sehingga header filter perlu di-scroll kembali ke atas.
        await tester.scrollUntilVisible(
          find.byKey(const Key('booking_filter_cancelled')),
          -250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('booking_filter_cancelled')));
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 2 dari 4 booking'), findsOneWidget);
        expect(find.text('BK-20261210-001'), findsOneWidget);
      },
    );

    testWidgets('Booking Converted dan Cancelled tidak dapat dibatalkan', (
      WidgetTester tester,
    ) async {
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

      // Booking Converted
      await _openBookingDetail(tester, 'BK-20261211-002');
      expect(
        find.byKey(const Key('booking_detail_cancel_button')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('booking_detail_cancel_blocked')),
        findsOneWidget,
      );
      expect(find.textContaining('Converted'), findsWidgets);
      await tester.tap(find.byKey(const Key('booking_detail_back_button')));
      await tester.pumpAndSettle();

      // Booking yang sudah Cancelled
      await _openBookingDetail(tester, 'BK-20261211-003');
      expect(
        find.byKey(const Key('booking_detail_cancel_button')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('booking_detail_cancel_blocked')),
        findsOneWidget,
      );
      expect(
        find.textContaining('tidak dapat dibatalkan kembali'),
        findsOneWidget,
      );
    });

    testWidgets(
      'Pull-to-Refresh memuat ulang data tanpa menghilangkan pencarian dan filter',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(412, 915);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final countingService = _CountingBookingService(
          productService: productService,
          storage: LocalBookingStorage(
            initialBookings: [
              Booking(
                id: 'b-1',
                bookingCode: 'BK-20261210-001',
                productId: 'prod-booked',
                customerName: 'Siti Aisyah',
                customerPhone: '081234567801',
                source: BookingSource.tiktokLive,
                bookingDate: DateTime(2026, 12, 10, 19, 0),
                status: BookingStatus.active,
              ),
              Booking(
                id: 'b-2',
                bookingCode: 'BK-20261211-002',
                productId: 'prod-sold',
                customerName: 'Andi Pratama',
                customerPhone: '081234567802',
                source: BookingSource.whatsapp,
                bookingDate: DateTime(2026, 12, 11, 14, 0),
                status: BookingStatus.converted,
              ),
            ],
          ),
          simulatedDelay: Duration.zero,
        );

        final authService = MockAuthService(simulatedDelay: Duration.zero);
        await tester.pumpWidget(
          ThriftivyApp(
            authService: authService,
            productService: productService,
            bookingService: countingService,
          ),
        );

        await _loginAndOpenBookings(tester, chipKey: 'chip_fill_owner');
        expect(find.text('Menampilkan 2 dari 2 booking'), findsOneWidget);

        await _scrollAndTap(
          tester,
          find.byKey(const Key('booking_filter_active')),
        );
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('booking_search_field')),
          'Siti',
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 1 dari 2 booking'), findsOneWidget);

        final callsBeforeRefresh = countingService.getBookingsCalls;
        await _pullToRefresh(tester);

        expect(
          countingService.getBookingsCalls,
          greaterThan(callsBeforeRefresh),
        );
        expect(find.text('Menampilkan 1 dari 2 booking'), findsOneWidget);
        expect(find.text('BK-20261210-001'), findsOneWidget);
      },
    );
  });
}
