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

Future<void> _selectDropdownFilter(
  WidgetTester tester, {
  required Key dropdownKey,
  required Key itemKey,
}) async {
  await _scrollAndTap(tester, find.byKey(dropdownKey));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(itemKey).last);
  await tester.pumpAndSettle();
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

Future<void> _openOrdersFromDrawer(WidgetTester tester) async {
  await _scrollAndTap(tester, find.byKey(const Key('dashboard_menu_button')));
  await tester.pumpAndSettle();
  await _scrollAndTap(tester, find.byKey(const Key('drawer_menu_orders')));
  await tester.pumpAndSettle();
}

Future<void> _openOrdersFromRoadmap(WidgetTester tester) async {
  await _scrollAndTap(tester, find.byKey(const Key('roadmap_card_orders')));
  await tester.pumpAndSettle();
}

Future<void> _openBookingsFromDrawer(WidgetTester tester) async {
  await _scrollAndTap(tester, find.byKey(const Key('dashboard_menu_button')));
  await tester.pumpAndSettle();
  await _scrollAndTap(tester, find.byKey(const Key('drawer_menu_bookings')));
  await tester.pumpAndSettle();
}

Future<void> _openCardByCode(WidgetTester tester, String code) async {
  final codeFinder = find.text(code);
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

Product _makeProduct({
  required String id,
  required String code,
  required String name,
  required ProductStatus status,
  int purchasePrice = 55000,
  int sellingPrice = 120000,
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
    description: 'Produk contoh untuk pengujian order management.',
    purchasePrice: purchasePrice,
    sellingPrice: sellingPrice,
    status: status,
    createdAt: DateTime(2026, 12, 10),
  );
}

List<Product> _seedProducts() {
  return [
    _makeProduct(
      id: 'prod-booked-1',
      code: 'TF-BJ-101',
      name: 'Kemeja Flanel Uniqlo',
      status: ProductStatus.booked,
      purchasePrice: 55000,
      sellingPrice: 120000,
    ),
    _makeProduct(
      id: 'prod-booked-2',
      code: 'TF-CL-102',
      name: 'Work Pants Dickies',
      status: ProductStatus.booked,
      purchasePrice: 90000,
      sellingPrice: 185000,
    ),
    _makeProduct(
      id: 'prod-booked-3',
      code: 'TF-BJ-103',
      name: 'Hoodie Fleece Uniqlo',
      status: ProductStatus.booked,
      purchasePrice: 70000,
      sellingPrice: 150000,
    ),
    _makeProduct(
      id: 'prod-sold-1',
      code: 'TF-BJ-104',
      name: 'Polo Shirt Fred Perry',
      status: ProductStatus.sold,
      purchasePrice: 80000,
      sellingPrice: 165000,
    ),
    _makeProduct(
      id: 'prod-avail-1',
      code: 'TF-BJ-105',
      name: 'Cardigan Rajut Lacoste',
      status: ProductStatus.available,
      purchasePrice: 60000,
      sellingPrice: 175000,
    ),
    _makeProduct(
      id: 'prod-avail-2',
      code: 'TF-CL-106',
      name: 'Pleated Trouser Zara',
      status: ProductStatus.available,
      purchasePrice: 75000,
      sellingPrice: 150000,
    ),
  ];
}

List<Booking> _seedBookings() {
  return [
    Booking(
      id: 'b-active',
      bookingCode: 'BK-20261212-001',
      productId: 'prod-booked-2',
      customerName: 'Dewi Lestari',
      customerPhone: '081234567804',
      source: BookingSource.tiktokLive,
      bookingDate: DateTime(2026, 12, 12, 11, 0),
      status: BookingStatus.active,
      notes: 'Keep sampai jam 9 malam',
    ),
    Booking(
      id: 'b-converted-1',
      bookingCode: 'BK-20261212-002',
      productId: 'prod-booked-1',
      customerName: 'Siti Aisyah',
      customerPhone: '081234567801',
      source: BookingSource.whatsapp,
      bookingDate: DateTime(2026, 12, 12, 9, 0),
      status: BookingStatus.converted,
    ),
    Booking(
      id: 'b-converted-2',
      bookingCode: 'BK-20261211-001',
      productId: 'prod-sold-1',
      customerName: 'Andi Pratama',
      customerPhone: '081234567802',
      source: BookingSource.whatsapp,
      bookingDate: DateTime(2026, 12, 11, 14, 0),
      status: BookingStatus.converted,
    ),
    Booking(
      id: 'b-converted-3',
      bookingCode: 'BK-20261210-001',
      productId: 'prod-booked-3',
      customerName: 'Rina Wijaya',
      customerPhone: '081234567803',
      source: BookingSource.tiktokLive,
      bookingDate: DateTime(2026, 12, 10, 16, 0),
      status: BookingStatus.converted,
    ),
    Booking(
      id: 'b-cancelled',
      bookingCode: 'BK-20261211-002',
      productId: 'prod-avail-1',
      customerName: 'Budi Santoso',
      customerPhone: '081234567805',
      source: BookingSource.whatsapp,
      bookingDate: DateTime(2026, 12, 11, 16, 0),
      status: BookingStatus.cancelled,
    ),
    Booking(
      id: 'b-expired',
      bookingCode: 'BK-20261211-003',
      productId: 'prod-avail-2',
      customerName: 'Rudi Hartono',
      customerPhone: '081234567806',
      source: BookingSource.whatsapp,
      bookingDate: DateTime(2026, 12, 11, 18, 0),
      status: BookingStatus.expired,
    ),
  ];
}

List<Order> _seedOrders() {
  return [
    Order(
      id: 'order-1',
      orderCode: 'ORD-20261212-001',
      bookingId: 'b-converted-1',
      productId: 'prod-booked-1',
      customerName: 'Siti Aisyah',
      customerPhone: '081234567801',
      orderDate: DateTime(2026, 12, 12, 10, 0),
      totalAmount: 120000,
      status: OrderStatus.pending,
      paymentStatus: PaymentStatus.unpaid,
    ),
    Order(
      id: 'order-2',
      orderCode: 'ORD-20261211-001',
      bookingId: 'b-converted-2',
      productId: 'prod-sold-1',
      customerName: 'Andi Pratama',
      customerPhone: '081234567802',
      orderDate: DateTime(2026, 12, 11, 15, 0),
      totalAmount: 165000,
      status: OrderStatus.completed,
      paymentStatus: PaymentStatus.paid,
      paymentMethod: PaymentMethod.bankTransfer,
    ),
    Order(
      id: 'order-3',
      orderCode: 'ORD-20261210-001',
      bookingId: 'b-converted-3',
      productId: 'prod-booked-3',
      customerName: 'Rina Wijaya',
      customerPhone: '081234567803',
      orderDate: DateTime(2026, 12, 10, 17, 0),
      totalAmount: 150000,
      status: OrderStatus.cancelled,
      paymentStatus: PaymentStatus.unpaid,
    ),
  ];
}

/// ProductService tiruan yang gagal memperbarui produk saat konfirmasi pembayaran.
class _FailingUpdateProductService extends LocalProductService {
  _FailingUpdateProductService({required super.initialProducts})
    : super(simulatedDelay: Duration.zero);

  @override
  Future<Product> updateProduct(Product product, {UserRole? actorRole}) async {
    throw const ProductException('Simulasi gagal memperbarui produk');
  }
}

void main() {
  late LocalProductService productService;
  late LocalBookingService bookingService;
  late LocalOrderService orderService;

  setUp(() {
    productService = LocalProductService(
      simulatedDelay: Duration.zero,
      initialProducts: _seedProducts(),
    );
    bookingService = LocalBookingService(
      productService: productService,
      storage: LocalBookingStorage(initialBookings: _seedBookings()),
      simulatedDelay: Duration.zero,
    );
    orderService = LocalOrderService(
      bookingService: bookingService,
      productService: productService,
      storage: LocalOrderStorage(initialOrders: _seedOrders()),
      simulatedDelay: Duration.zero,
    );
  });

  void setPhoneSize(WidgetTester tester) {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    required AuthService authService,
    ProductService? products,
    BookingService? bookings,
    OrderService? orders,
  }) {
    return tester.pumpWidget(
      ThriftivyApp(
        authService: authService,
        productService: products ?? productService,
        bookingService: bookings ?? bookingService,
        orderService: orders ?? orderService,
      ),
    );
  }

  group('Halaman Order Management', () {
    testWidgets('Owner: daftar order, ringkasan, search, dan filter', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await pumpApp(tester, authService: authService);
      await _loginAs(tester, chipKey: 'chip_fill_owner');
      await _openOrdersFromDrawer(tester);

      expect(find.text('Pesanan'), findsOneWidget);
      expect(find.text('Menampilkan 3 dari 3 order'), findsOneWidget);

      // Ringkasan jumlah order
      expect(find.text('Total Order'), findsOneWidget);
      expect(find.text('Pending'), findsWidgets);
      expect(find.text('Completed'), findsWidgets);
      expect(find.text('Cancelled'), findsWidgets);
      expect(find.text('Belum Dibayar'), findsOneWidget);

      // Informasi kartu order
      expect(find.text('ORD-20261212-001'), findsOneWidget);
      expect(find.text('Siti Aisyah'), findsOneWidget);
      expect(find.text('081234567801'), findsOneWidget);
      expect(find.text('Kemeja Flanel Uniqlo'), findsOneWidget);
      expect(find.text('Rp 120.000'), findsOneWidget);

      // Search berdasarkan kode order
      await tester.enterText(
        find.byKey(const Key('order_search_field')),
        'ORD-20261211-001',
      );
      await tester.pumpAndSettle();
      expect(find.text('Menampilkan 1 dari 3 order'), findsOneWidget);
      expect(find.text('Andi Pratama'), findsOneWidget);

      // Reset filter
      await _scrollAndTap(
        tester,
        find.byKey(const Key('order_reset_filter_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Menampilkan 3 dari 3 order'), findsOneWidget);

      // Search berdasarkan nama customer
      await tester.enterText(
        find.byKey(const Key('order_search_field')),
        'Rina Wijaya',
      );
      await tester.pumpAndSettle();
      expect(find.text('Menampilkan 1 dari 3 order'), findsOneWidget);
      expect(find.text('ORD-20261210-001'), findsOneWidget);
      await _scrollAndTap(
        tester,
        find.byKey(const Key('order_reset_filter_button')),
      );
      await tester.pumpAndSettle();

      // Filter status Order
      await _selectDropdownFilter(
        tester,
        dropdownKey: const Key('order_status_filter_dropdown'),
        itemKey: const Key('order_filter_pending'),
      );
      expect(find.text('Menampilkan 1 dari 3 order'), findsOneWidget);
      expect(find.text('ORD-20261212-001'), findsOneWidget);

      await _selectDropdownFilter(
        tester,
        dropdownKey: const Key('order_status_filter_dropdown'),
        itemKey: const Key('order_filter_completed'),
      );
      expect(find.text('Menampilkan 1 dari 3 order'), findsOneWidget);
      expect(find.text('ORD-20261211-001'), findsOneWidget);

      await _selectDropdownFilter(
        tester,
        dropdownKey: const Key('order_status_filter_dropdown'),
        itemKey: const Key('order_filter_cancelled'),
      );
      expect(find.text('Menampilkan 1 dari 3 order'), findsOneWidget);
      expect(find.text('ORD-20261210-001'), findsOneWidget);

      await _selectDropdownFilter(
        tester,
        dropdownKey: const Key('order_status_filter_dropdown'),
        itemKey: const Key('order_filter_all'),
      );

      // Filter status pembayaran
      await _selectDropdownFilter(
        tester,
        dropdownKey: const Key('order_payment_filter_dropdown'),
        itemKey: const Key('order_payment_filter_unpaid'),
      );
      expect(find.text('Menampilkan 2 dari 3 order'), findsOneWidget);

      await _selectDropdownFilter(
        tester,
        dropdownKey: const Key('order_payment_filter_dropdown'),
        itemKey: const Key('order_payment_filter_paid'),
      );
      expect(find.text('Menampilkan 1 dari 3 order'), findsOneWidget);
      expect(find.text('ORD-20261211-001'), findsOneWidget);

      // Search dan filter digunakan bersamaan
      await _selectDropdownFilter(
        tester,
        dropdownKey: const Key('order_payment_filter_dropdown'),
        itemKey: const Key('order_payment_filter_unpaid'),
      );
      await tester.enterText(
        find.byKey(const Key('order_search_field')),
        'Rina',
      );
      await tester.pumpAndSettle();
      expect(find.text('Menampilkan 1 dari 3 order'), findsOneWidget);
      expect(find.text('ORD-20261210-001'), findsOneWidget);

      // Kombinasi yang tidak menghasilkan data menampilkan empty state
      await tester.enterText(
        find.byKey(const Key('order_search_field')),
        'Andi Pratama',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('orders_empty_state')), findsOneWidget);
      expect(find.text('Order tidak ditemukan'), findsOneWidget);

      await _scrollAndTap(
        tester,
        find.byKey(const Key('empty_reset_filter_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Menampilkan 3 dari 3 order'), findsOneWidget);

      // Data asli tidak berubah oleh filter
      final orders = await orderService.getOrders();
      expect(orders.length, 3);
    });

    testWidgets('Empty state tampil jika belum ada order', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final emptyOrderService = LocalOrderService(
        bookingService: bookingService,
        productService: productService,
        storage: LocalOrderStorage(initialOrders: const []),
        simulatedDelay: Duration.zero,
      );
      final authService = MockAuthService(simulatedDelay: Duration.zero);

      await pumpApp(
        tester,
        authService: authService,
        orders: emptyOrderService,
      );
      await _loginAs(tester, chipKey: 'chip_fill_admin');
      await _openOrdersFromDrawer(tester);

      expect(find.byKey(const Key('orders_empty_state')), findsOneWidget);
      expect(find.text('Belum ada data order'), findsOneWidget);
      expect(find.text('Menampilkan 0 dari 0 order'), findsOneWidget);
    });

    testWidgets('Error state tampil ketika pengambilan data order gagal', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await pumpApp(
        tester,
        authService: authService,
        orders: _ErrorOrderService(
          bookingService: bookingService,
          productService: productService,
        ),
      );
      await _loginAs(tester, chipKey: 'chip_fill_owner');
      await _openOrdersFromDrawer(tester);

      expect(find.byKey(const Key('orders_error')), findsOneWidget);
      expect(find.byKey(const Key('orders_retry_button')), findsOneWidget);
    });

    testWidgets('Pull-to-Refresh memuat ulang daftar order', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await pumpApp(tester, authService: authService);
      await _loginAs(tester, chipKey: 'chip_fill_owner');
      await _openOrdersFromDrawer(tester);

      final content = find.byKey(const Key('orders_content'));
      await tester.fling(content, const Offset(0, 800), 1500);
      await tester.pumpAndSettle();
      await tester.fling(content, const Offset(0, 400), 1000);
      await tester.pumpAndSettle();

      expect(find.text('Menampilkan 3 dari 3 order'), findsOneWidget);
    });
  });

  group('Halaman Detail Order', () {
    testWidgets(
      'Detail order menampilkan data yang benar dan tombol kembali menjaga filter',
      (WidgetTester tester) async {
        setPhoneSize(tester);
        final authService = MockAuthService(simulatedDelay: Duration.zero);
        await pumpApp(tester, authService: authService);
        await _loginAs(tester, chipKey: 'chip_fill_owner');
        await _openOrdersFromDrawer(tester);

        // Filter aktif sebelum membuka detail
        await tester.enterText(
          find.byKey(const Key('order_search_field')),
          'Siti',
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 1 dari 3 order'), findsOneWidget);

        await _openCardByCode(tester, 'ORD-20261212-001');

        expect(find.text('Detail Order'), findsOneWidget);
        expect(find.text('Informasi Order'), findsOneWidget);
        expect(find.text('Informasi Customer'), findsOneWidget);
        expect(find.text('Informasi Produk'), findsOneWidget);
        expect(find.text('Informasi Pembayaran'), findsOneWidget);
        expect(find.text('Siti Aisyah'), findsWidgets);
        expect(find.text('081234567801'), findsWidgets);
        expect(find.text('Kemeja Flanel Uniqlo'), findsWidgets);
        expect(find.text('TF-BJ-101'), findsWidgets);
        expect(find.text('Rp 120.000'), findsWidgets);
        expect(find.text('Belum ditentukan'), findsOneWidget);

        // Tombol kembali mengembalikan daftar dengan filter tetap terjaga
        await _scrollAndTap(
          tester,
          find.byKey(const Key('order_detail_back_button')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Menampilkan 1 dari 3 order'), findsOneWidget);
        expect(find.text('ORD-20261212-001'), findsOneWidget);
      },
    );

    testWidgets('Detail order aman ketika produk sudah tidak tersedia', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      final orderWithMissingProduct = LocalOrderService(
        bookingService: bookingService,
        productService: productService,
        storage: LocalOrderStorage(
          initialOrders: [
            Order(
              id: 'order-missing',
              orderCode: 'ORD-20261213-001',
              bookingId: 'b-converted-1',
              productId: 'prod-tidak-ada',
              customerName: 'Pelanggan Tanpa Produk',
              customerPhone: '081234567899',
              orderDate: DateTime(2026, 12, 13, 10, 0),
              totalAmount: 120000,
              status: OrderStatus.pending,
              paymentStatus: PaymentStatus.unpaid,
            ),
          ],
        ),
        simulatedDelay: Duration.zero,
      );

      await pumpApp(
        tester,
        authService: authService,
        orders: orderWithMissingProduct,
      );
      await _loginAs(tester, chipKey: 'chip_fill_owner');
      await _openOrdersFromDrawer(tester);
      await _openCardByCode(tester, 'ORD-20261213-001');

      expect(find.text('Produk tidak ditemukan'), findsWidgets);
      expect(
        find.text('Data produk tidak tersedia di daftar lokal.'),
        findsOneWidget,
      );
    });
  });

  group('Konversi Booking menjadi Order', () {
    testWidgets('Booking valid berhasil dikonversi menjadi Order', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await pumpApp(tester, authService: authService);
      await _loginAs(tester, chipKey: 'chip_fill_owner');
      await _openBookingsFromDrawer(tester);
      await _openCardByCode(tester, 'BK-20261212-001');

      expect(
        find.byKey(const Key('booking_detail_create_order_button')),
        findsOneWidget,
      );

      await _scrollAndTap(
        tester,
        find.byKey(const Key('booking_detail_create_order_button')),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('create_order_dialog')), findsOneWidget);

      await _scrollAndTap(tester, find.byKey(const Key('create_order_accept')));
      await tester.pumpAndSettle();

      // Notifikasi keberhasilan menampilkan kode Order baru
      expect(
        find.textContaining('berhasil dibuat dari booking'),
        findsOneWidget,
      );

      final orders = await orderService.getOrders();
      final created = orders.firstWhere(
        (order) => order.bookingId == 'b-active',
      );
      expect(created.status, OrderStatus.pending);
      expect(created.paymentStatus, PaymentStatus.unpaid);
      expect(created.customerName, 'Dewi Lestari');
      expect(created.customerPhone, '081234567804');
      expect(created.productId, 'prod-booked-2');
      expect(created.totalAmount, 185000);

      // Booking menjadi Converted dan tombol konversi tidak tersedia lagi
      final booking = await bookingService.getBookingById('b-active');
      expect(booking!.status, BookingStatus.converted);
      expect(
        find.byKey(const Key('booking_detail_create_order_button')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('booking_detail_view_order_button')),
        findsOneWidget,
      );

      // Produk tetap Booked selama Order belum dibayar
      final products = await productService.getProducts();
      expect(
        products.firstWhere((p) => p.id == 'prod-booked-2').status,
        ProductStatus.booked,
      );

      // Pengguna dapat membuka Detail Order dari Booking
      await _scrollAndTap(
        tester,
        find.byKey(const Key('booking_detail_view_order_button')),
      );
      await tester.pumpAndSettle();
      expect(find.text('Detail Order'), findsOneWidget);
      expect(find.text(created.orderCode), findsWidgets);
    });

    testWidgets(
      'Booking yang sudah dikonversi tidak dapat dibuatkan Order lagi',
      (WidgetTester tester) async {
        setPhoneSize(tester);
        final authService = MockAuthService(simulatedDelay: Duration.zero);
        await pumpApp(tester, authService: authService);
        await _loginAs(tester, chipKey: 'chip_fill_owner');
        await _openBookingsFromDrawer(tester);
        await _openCardByCode(tester, 'BK-20261212-002');

        expect(
          find.byKey(const Key('booking_detail_create_order_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('booking_detail_convert_blocked')),
          findsOneWidget,
        );
        expect(find.textContaining('sudah dikonversi'), findsWidgets);

        final ordersBefore = await orderService.getOrders();
        expect(ordersBefore.length, 3);
      },
    );

    testWidgets('Booking Cancelled dan Expired tidak dapat dikonversi', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await pumpApp(tester, authService: authService);
      await _loginAs(tester, chipKey: 'chip_fill_admin');
      await _openBookingsFromDrawer(tester);

      await _openCardByCode(tester, 'BK-20261211-002');
      expect(
        find.byKey(const Key('booking_detail_create_order_button')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('booking_detail_convert_blocked')),
        findsOneWidget,
      );
      expect(
        find.textContaining('sudah dibatalkan tidak dapat dikonversi'),
        findsOneWidget,
      );

      await _scrollAndTap(
        tester,
        find.byKey(const Key('booking_detail_back_button')),
      );
      await tester.pumpAndSettle();

      // Daftar berada di posisi bawah setelah kembali dari detail,
      // sehingga header filter perlu di-scroll kembali ke atas.
      await tester.scrollUntilVisible(
        find.byKey(const Key('booking_filter_expired')),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await _scrollAndTap(
        tester,
        find.byKey(const Key('booking_filter_expired')),
      );
      await tester.pumpAndSettle();

      await _openCardByCode(tester, 'BK-20261211-003');
      expect(
        find.byKey(const Key('booking_detail_create_order_button')),
        findsNothing,
      );
      expect(
        find.textContaining('sudah kedaluwarsa tidak dapat dikonversi'),
        findsOneWidget,
      );

      final orders = await orderService.getOrders();
      expect(orders.length, 3);
    });
  });

  group('Konfirmasi Pembayaran', () {
    testWidgets(
      'Metode wajib dipilih, pembayaran berhasil, dan produk menjadi Sold',
      (WidgetTester tester) async {
        setPhoneSize(tester);
        final authService = MockAuthService(simulatedDelay: Duration.zero);
        await pumpApp(tester, authService: authService);
        await _loginAs(tester, chipKey: 'chip_fill_owner');
        await _openOrdersFromDrawer(tester);
        await _openCardByCode(tester, 'ORD-20261212-001');

        // Produk belum Sold selama Order masih Unpaid
        var products = await productService.getProducts();
        expect(
          products.firstWhere((p) => p.id == 'prod-booked-1').status,
          ProductStatus.booked,
        );

        expect(
          find.byKey(const Key('order_detail_confirm_payment_button')),
          findsOneWidget,
        );

        await _scrollAndTap(
          tester,
          find.byKey(const Key('order_detail_confirm_payment_button')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('payment_method_dialog')), findsOneWidget);

        // Metode pembayaran wajib dipilih
        await _scrollAndTap(
          tester,
          find.byKey(const Key('payment_method_next')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('payment_method_error')), findsOneWidget);
        expect(find.text('Metode pembayaran wajib dipilih.'), findsOneWidget);

        await _scrollAndTap(
          tester,
          find.byKey(const Key('payment_method_bankTransfer')),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('payment_method_next')),
        );
        await tester.pumpAndSettle();

        // Dialog konfirmasi
        expect(find.byKey(const Key('confirm_payment_dialog')), findsOneWidget);
        await _scrollAndTap(
          tester,
          find.byKey(const Key('confirm_payment_accept')),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('berhasil dikonfirmasi'), findsOneWidget);

        final order = await orderService.getOrderById('order-1');
        expect(order!.paymentStatus, PaymentStatus.paid);
        expect(order.status, OrderStatus.completed);
        expect(order.paymentMethod, PaymentMethod.bankTransfer);

        // Produk berubah menjadi Sold setelah pembayaran berhasil
        products = await productService.getProducts();
        expect(
          products.firstWhere((p) => p.id == 'prod-booked-1').status,
          ProductStatus.sold,
        );

        // Pembayaran tidak dapat dikonfirmasi dua kali
        expect(
          find.byKey(const Key('order_detail_confirm_payment_button')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('order_detail_payment_blocked')),
          findsOneWidget,
        );
        expect(find.textContaining('sudah dikonfirmasi'), findsWidgets);
      },
    );

    testWidgets('Dialog konfirmasi dapat dibatalkan tanpa mengubah status', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await pumpApp(tester, authService: authService);
      await _loginAs(tester, chipKey: 'chip_fill_owner');
      await _openOrdersFromDrawer(tester);
      await _openCardByCode(tester, 'ORD-20261212-001');

      await _scrollAndTap(
        tester,
        find.byKey(const Key('order_detail_confirm_payment_button')),
      );
      await tester.pumpAndSettle();
      await _scrollAndTap(tester, find.byKey(const Key('payment_method_cash')));
      await tester.pumpAndSettle();
      await _scrollAndTap(tester, find.byKey(const Key('payment_method_next')));
      await tester.pumpAndSettle();
      await _scrollAndTap(
        tester,
        find.byKey(const Key('confirm_payment_cancel')),
      );
      await tester.pumpAndSettle();

      final order = await orderService.getOrderById('order-1');
      expect(order!.paymentStatus, PaymentStatus.unpaid);
      expect(order.status, OrderStatus.pending);

      final products = await productService.getProducts();
      expect(
        products.firstWhere((p) => p.id == 'prod-booked-1').status,
        ProductStatus.booked,
      );
    });

    testWidgets('Order Cancelled tidak dapat dibayar', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await pumpApp(tester, authService: authService);
      await _loginAs(tester, chipKey: 'chip_fill_owner');
      await _openOrdersFromDrawer(tester);
      await _openCardByCode(tester, 'ORD-20261210-001');

      expect(
        find.byKey(const Key('order_detail_confirm_payment_button')),
        findsNothing,
      );
      expect(
        find.byKey(const Key('order_detail_payment_blocked')),
        findsOneWidget,
      );
      expect(
        find.textContaining('sudah dibatalkan tidak dapat dibayar'),
        findsOneWidget,
      );
    });

    testWidgets(
      'Kegagalan pembaruan produk ditangani tanpa membuat Order Paid',
      (WidgetTester tester) async {
        setPhoneSize(tester);
        final authService = MockAuthService(simulatedDelay: Duration.zero);
        final failingProductService = _FailingUpdateProductService(
          initialProducts: _seedProducts(),
        );
        final failingOrderService = LocalOrderService(
          bookingService: bookingService,
          productService: failingProductService,
          storage: LocalOrderStorage(initialOrders: _seedOrders()),
          simulatedDelay: Duration.zero,
        );

        await pumpApp(
          tester,
          authService: authService,
          products: failingProductService,
          orders: failingOrderService,
        );
        await _loginAs(tester, chipKey: 'chip_fill_owner');
        await _openOrdersFromDrawer(tester);
        await _openCardByCode(tester, 'ORD-20261212-001');

        await _scrollAndTap(
          tester,
          find.byKey(const Key('order_detail_confirm_payment_button')),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('payment_method_cash')),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('payment_method_next')),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('confirm_payment_accept')),
        );
        await tester.pumpAndSettle();

        expect(
          find.textContaining('status produk tidak dapat diperbarui'),
          findsOneWidget,
        );

        final order = await failingOrderService.getOrderById('order-1');
        expect(order!.paymentStatus, PaymentStatus.unpaid);
        expect(order.status, OrderStatus.pending);

        // Tombol konfirmasi tetap tersedia karena pembayaran belum berhasil
        expect(
          find.byKey(const Key('order_detail_confirm_payment_button')),
          findsOneWidget,
        );
      },
    );
  });

  group('Hak akses Owner dan Admin', () {
    testWidgets('Owner melihat harga modal dan keuntungan pada Detail Order', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await pumpApp(tester, authService: authService);
      await _loginAs(tester, chipKey: 'chip_fill_owner');
      await _openOrdersFromDrawer(tester);
      await _openCardByCode(tester, 'ORD-20261212-001');

      expect(find.text('Informasi Keuangan Owner'), findsOneWidget);
      expect(find.text('Harga Modal'), findsOneWidget);
      expect(find.text('Keuntungan'), findsOneWidget);
      expect(find.text('Rp 55.000'), findsOneWidget);
      expect(find.text('Rp 65.000'), findsOneWidget);
    });

    testWidgets('Admin tidak melihat harga modal dan keuntungan', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await pumpApp(tester, authService: authService);
      await _loginAs(tester, chipKey: 'chip_fill_admin');
      await _openOrdersFromDrawer(tester);

      // Daftar order tidak menampilkan informasi keuangan Owner
      expect(find.textContaining('Modal'), findsNothing);
      expect(find.textContaining('Keuntungan'), findsNothing);

      await _openCardByCode(tester, 'ORD-20261212-001');
      expect(find.text('Informasi Keuangan Owner'), findsNothing);
      expect(find.textContaining('Modal'), findsNothing);
      expect(find.textContaining('Keuntungan'), findsNothing);
      expect(find.text('Rp 120.000'), findsWidgets);

      // Admin tetap dapat menjalankan konfirmasi pembayaran
      expect(
        find.byKey(const Key('order_detail_confirm_payment_button')),
        findsOneWidget,
      );
    });
  });

  group('Navigasi Menu Pesanan', () {
    testWidgets('Sidebar dan Roadmap Owner membuka Order Management', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await pumpApp(tester, authService: authService);
      await _loginAs(tester, chipKey: 'chip_fill_owner');

      await _openOrdersFromDrawer(tester);
      expect(find.text('Pesanan'), findsOneWidget);
      expect(find.text('Daftar Booking'), findsNothing);
      expect(find.text('Produk & Stok'), findsNothing);

      await tester.tap(find.byKey(const Key('orders_back_dashboard_button')));
      await tester.pumpAndSettle();
      expect(find.text('Halo, Owner Thriftivy!'), findsOneWidget);

      await _openOrdersFromRoadmap(tester);
      expect(find.text('Pesanan'), findsOneWidget);
      expect(find.text('Menampilkan 3 dari 3 order'), findsOneWidget);
    });

    testWidgets('Sidebar dan Roadmap Admin membuka Order Management', (
      WidgetTester tester,
    ) async {
      setPhoneSize(tester);
      final authService = MockAuthService(simulatedDelay: Duration.zero);
      await pumpApp(tester, authService: authService);
      await _loginAs(tester, chipKey: 'chip_fill_admin');

      await _openOrdersFromDrawer(tester);
      expect(find.text('Pesanan'), findsOneWidget);
      expect(find.text('Menampilkan 3 dari 3 order'), findsOneWidget);

      await tester.tap(find.byKey(const Key('orders_back_dashboard_button')));
      await tester.pumpAndSettle();
      expect(find.text('Halo, Admin Thriftivy!'), findsOneWidget);

      await _openOrdersFromRoadmap(tester);
      expect(find.text('Pesanan'), findsOneWidget);
      expect(find.text('Menampilkan 3 dari 3 order'), findsOneWidget);
    });

    testWidgets(
      'Menu Pesanan pada Sidebar Booking dan Produk membuka Order Management',
      (WidgetTester tester) async {
        setPhoneSize(tester);
        final authService = MockAuthService(simulatedDelay: Duration.zero);
        await pumpApp(tester, authService: authService);
        await _loginAs(tester, chipKey: 'chip_fill_owner');
        await _openBookingsFromDrawer(tester);

        await _scrollAndTap(
          tester,
          find.byKey(const Key('bookings_menu_button')),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('drawer_menu_orders')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pesanan'), findsOneWidget);

        await tester.tap(find.byKey(const Key('orders_back_dashboard_button')));
        await tester.pumpAndSettle();

        await _scrollAndTap(
          tester,
          find.byKey(const Key('roadmap_card_products')),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('products_menu_button')),
        );
        await tester.pumpAndSettle();
        await _scrollAndTap(
          tester,
          find.byKey(const Key('drawer_menu_orders')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Pesanan'), findsOneWidget);
      },
    );
  });
}

/// OrderService tiruan untuk menguji error state pada daftar order.
class _ErrorOrderService extends LocalOrderService {
  _ErrorOrderService({
    required super.bookingService,
    required super.productService,
  }) : super(simulatedDelay: Duration.zero);

  @override
  Future<List<Order>> getOrders() async {
    throw const OrderException('Simulasi gagal memuat data order.');
  }
}
