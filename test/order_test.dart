import 'package:flutter_test/flutter_test.dart';
import 'package:thriftivy_mobile/models/booking.dart';
import 'package:thriftivy_mobile/models/order.dart';
import 'package:thriftivy_mobile/models/product.dart';
import 'package:thriftivy_mobile/models/user_role.dart';
import 'package:thriftivy_mobile/services/booking_service.dart';
import 'package:thriftivy_mobile/services/order_service.dart';
import 'package:thriftivy_mobile/services/product_service.dart';

Product _makeProduct({
  required String id,
  required String code,
  ProductStatus status = ProductStatus.available,
  int purchasePrice = 50000,
  int sellingPrice = 120000,
}) {
  return Product(
    id: id,
    productCode: code,
    productName: 'Sample Thrift $code',
    brand: 'Uniqlo',
    category: 'Baju',
    size: 'L',
    color: 'Cream',
    condition: '9/10',
    description: 'Produk contoh untuk pengujian unit order.',
    purchasePrice: purchasePrice,
    sellingPrice: sellingPrice,
    status: status,
    createdAt: DateTime(2026, 12, 10, 9, 0),
  );
}

void main() {
  group('Model Order dan Serialisasi JSON', () {
    test(
      'fromJson dan toJson berfungsi dengan benar untuk tanggal dan enum',
      () {
        final orderDate = DateTime(2026, 12, 12, 18, 30, 15);
        final original = Order(
          id: 'order-101',
          orderCode: 'ORD-20261212-001',
          bookingId: 'book-101',
          productId: 'prod-1',
          customerName: 'Contoh Pelanggan',
          customerPhone: '080000000010',
          orderDate: orderDate,
          totalAmount: 120000,
          status: OrderStatus.pending,
          paymentStatus: PaymentStatus.unpaid,
          paymentMethod: PaymentMethod.bankTransfer,
          notes: 'Catatan order',
        );

        final json = original.toJson();
        final decoded = Order.fromJson(json);

        expect(decoded.id, original.id);
        expect(decoded.orderCode, original.orderCode);
        expect(decoded.bookingId, original.bookingId);
        expect(decoded.productId, original.productId);
        expect(decoded.customerName, original.customerName);
        expect(decoded.customerPhone, original.customerPhone);
        expect(decoded.orderDate, orderDate);
        expect(decoded.totalAmount, 120000);
        expect(decoded.status, OrderStatus.pending);
        expect(decoded.paymentStatus, PaymentStatus.unpaid);
        expect(decoded.paymentMethod, PaymentMethod.bankTransfer);
        expect(decoded.notes, 'Catatan order');
      },
    );

    test('toJson tidak menyimpan harga modal maupun keuntungan', () {
      final json = Order(
        id: 'order-102',
        orderCode: 'ORD-20261212-002',
        bookingId: 'book-102',
        productId: 'prod-1',
        customerName: 'Contoh Pelanggan',
        customerPhone: '080000000011',
        orderDate: DateTime(2026, 12, 12, 10, 0),
        totalAmount: 120000,
        status: OrderStatus.pending,
        paymentStatus: PaymentStatus.unpaid,
      ).toJson();

      expect(json.containsKey('purchasePrice'), isFalse);
      expect(json.containsKey('profit'), isFalse);
      expect(json.containsKey('profitMargin'), isFalse);
    });

    test('fromJson menolak data wajib kosong, enum tidak dikenal, dan tanggal tidak valid', () {
      final baseJson = <String, dynamic>{
        'id': 'order-1',
        'orderCode': 'ORD-20261212-001',
        'bookingId': 'book-1',
        'productId': 'prod-1',
        'customerName': 'Contoh',
        'customerPhone': '080000000001',
        'orderDate': '2026-12-12T10:00:00.000',
        'totalAmount': 120000,
        'status': 'pending',
        'paymentStatus': 'unpaid',
      };

      expect(
        () => Order.fromJson({...baseJson, 'id': ''}),
        throwsFormatException,
      );
      expect(
        () => Order.fromJson({...baseJson, 'orderCode': ''}),
        throwsFormatException,
      );
      expect(
        () => Order.fromJson({...baseJson, 'bookingId': ''}),
        throwsFormatException,
      );
      expect(
        () => Order.fromJson({...baseJson, 'totalAmount': 0}),
        throwsFormatException,
      );
      expect(
        () => Order.fromJson({...baseJson, 'status': 'dikirim'}),
        throwsFormatException,
      );
      expect(
        () => Order.fromJson({...baseJson, 'paymentStatus': 'dp'}),
        throwsFormatException,
      );
      expect(
        () => Order.fromJson({...baseJson, 'paymentMethod': 'kripto'}),
        throwsFormatException,
      );
      expect(
        () => Order.fromJson({...baseJson, 'orderDate': 'bukan-tanggal'}),
        throwsFormatException,
      );
    });

    test(
      'copyWith memperbarui field dan dapat mengosongkan nilai opsional',
      () {
        final original = Order(
          id: 'order-103',
          orderCode: 'ORD-20261212-003',
          bookingId: 'book-103',
          productId: 'prod-1',
          customerName: 'Contoh Pelanggan',
          customerPhone: '080000000012',
          orderDate: DateTime(2026, 12, 12, 10, 0),
          totalAmount: 120000,
          status: OrderStatus.pending,
          paymentStatus: PaymentStatus.unpaid,
          paymentMethod: PaymentMethod.cash,
          notes: 'Catatan awal',
        );

        final updated = original.copyWith(
          status: OrderStatus.completed,
          paymentStatus: PaymentStatus.paid,
        );
        expect(updated.status, OrderStatus.completed);
        expect(updated.paymentStatus, PaymentStatus.paid);
        expect(updated.paymentMethod, PaymentMethod.cash);
        expect(updated.notes, 'Catatan awal');

        final cleared = original.copyWith(
          clearPaymentMethod: true,
          clearNotes: true,
        );
        expect(cleared.paymentMethod, isNull);
        expect(cleared.notes, isNull);
        expect(cleared.id, original.id);
      },
    );

    test(
      'Aturan transisi status Order dan Pembayaran terpisah satu sama lain',
      () {
        expect(
          OrderStatus.pending.canTransitionTo(OrderStatus.completed),
          isTrue,
        );
        expect(
          OrderStatus.pending.canTransitionTo(OrderStatus.cancelled),
          isTrue,
        );
        expect(
          OrderStatus.completed.canTransitionTo(OrderStatus.cancelled),
          isFalse,
        );
        expect(
          OrderStatus.cancelled.canTransitionTo(OrderStatus.completed),
          isFalse,
        );

        expect(
          PaymentStatus.unpaid.canTransitionTo(PaymentStatus.paid),
          isTrue,
        );
        expect(
          PaymentStatus.paid.canTransitionTo(PaymentStatus.unpaid),
          isFalse,
        );
      },
    );
  });

  group('LocalOrderService Business Logic', () {
    late LocalProductService productService;
    late LocalBookingService bookingService;
    late LocalOrderService orderService;

    setUp(() {
      productService = LocalProductService(
        simulatedDelay: Duration.zero,
        initialProducts: [
          _makeProduct(id: 'p-avail-1', code: 'TF-TEST-01'),
          _makeProduct(id: 'p-avail-2', code: 'TF-TEST-02'),
          _makeProduct(
            id: 'p-booked',
            code: 'TF-TEST-03',
            status: ProductStatus.booked,
          ),
          _makeProduct(
            id: 'p-sold',
            code: 'TF-TEST-04',
            status: ProductStatus.sold,
          ),
        ],
      );

      bookingService = LocalBookingService(
        productService: productService,
        storage: LocalBookingStorage(initialBookings: const []),
        simulatedDelay: Duration.zero,
      );

      orderService = LocalOrderService(
        bookingService: bookingService,
        productService: productService,
        storage: LocalOrderStorage(initialOrders: const []),
        simulatedDelay: Duration.zero,
      );
    });

    Future<Booking> createActiveBooking({
      required String productId,
      String customerName = 'Contoh Pelanggan',
      String customerPhone = '080000000001',
      BookingSource source = BookingSource.whatsapp,
      String? notes,
    }) {
      return bookingService.createBooking(
        productId: productId,
        customerName: customerName,
        customerPhone: customerPhone,
        source: source,
        notes: notes,
        bookingDate: DateTime(2026, 12, 12, 19, 0),
      );
    }

    Future<Product> findProduct(String id) async {
      final products = await productService.getProducts();
      return products.firstWhere((product) => product.id == id);
    }

    test('Order berhasil dibuat dari Booking valid dengan status Pending dan Unpaid', () async {
      final booking = await createActiveBooking(
        productId: 'p-avail-1',
        customerName: 'Siti Aisyah',
        customerPhone: '081234567801',
        notes: 'Keep sampai jam 9 malam',
      );

      final order = await orderService.createOrderFromBooking(
        bookingId: booking.id,
        orderDate: DateTime(2026, 12, 12, 20, 0),
      );

      expect(order.status, OrderStatus.pending);
      expect(order.paymentStatus, PaymentStatus.unpaid);
      expect(order.paymentMethod, isNull);
      expect(order.bookingId, booking.id);
      expect(order.orderCode, 'ORD-20261212-001');

      // Data Customer dan Product pada Order sesuai dengan Booking sumbernya.
      expect(order.productId, booking.productId);
      expect(order.customerName, booking.customerName);
      expect(order.customerPhone, booking.customerPhone);

      // Booking sumber ditandai Converted.
      final updatedBooking = await bookingService.getBookingById(booking.id);
      expect(updatedBooking!.status, BookingStatus.converted);
    });

    test(
      'Total harga Order berasal dari harga jual, bukan harga modal',
      () async {
        final booking = await createActiveBooking(productId: 'p-avail-1');

        final order = await orderService.createOrderFromBooking(
          bookingId: booking.id,
        );

        final product = await findProduct('p-avail-1');
        expect(order.totalAmount, product.sellingPrice);
        expect(order.totalAmount, 120000);
        expect(order.totalAmount, isNot(product.purchasePrice));
      },
    );

    test('Produk tidak otomatis menjadi Sold ketika Order dibuat', () async {
      final booking = await createActiveBooking(productId: 'p-avail-1');

      await orderService.createOrderFromBooking(bookingId: booking.id);

      final product = await findProduct('p-avail-1');
      expect(product.status, ProductStatus.booked);
      expect(product.status, isNot(ProductStatus.sold));
    });

    test(
      'Produk berubah menjadi Sold setelah pembayaran dikonfirmasi',
      () async {
        final booking = await createActiveBooking(productId: 'p-avail-1');
        final order = await orderService.createOrderFromBooking(
          bookingId: booking.id,
        );

        await orderService.confirmPayment(
          orderId: order.id,
          paymentMethod: PaymentMethod.cash,
        );

        final product = await findProduct('p-avail-1');
        expect(product.status, ProductStatus.sold);
      },
    );

    test('Konfirmasi pembayaran gagal dengan aman bila status produk gagal diperbarui', () async {
      final booking = await createActiveBooking(productId: 'p-avail-1');
      final failingProductService = _FailingUpdateProductService(
        initialProducts: await productService.getProducts(),
      );
      final failingOrderService = LocalOrderService(
        bookingService: bookingService,
        productService: failingProductService,
        storage: LocalOrderStorage(initialOrders: const []),
        simulatedDelay: Duration.zero,
      );
      final order = await failingOrderService.createOrderFromBooking(
        bookingId: booking.id,
      );

      await expectLater(
        () => failingOrderService.confirmPayment(
          orderId: order.id,
          paymentMethod: PaymentMethod.cash,
        ),
        throwsA(isA<OrderException>()),
      );

      // Pembayaran tidak boleh berstatus Paid bila produk gagal diperbarui.
      final stored = await failingOrderService.getOrderById(order.id);
      expect(stored!.paymentStatus, PaymentStatus.unpaid);
      expect(stored.status, OrderStatus.pending);

      final product = await failingProductService.getProducts();
      expect(
        product.firstWhere((item) => item.id == 'p-avail-1').status,
        ProductStatus.booked,
      );
    });

    test(
      'Kode Order unik untuk beberapa Order pada tanggal yang sama',
      () async {
        final booking1 = await createActiveBooking(productId: 'p-avail-1');
        final booking2 = await createActiveBooking(productId: 'p-avail-2');

        final order1 = await orderService.createOrderFromBooking(
          bookingId: booking1.id,
          orderDate: DateTime(2026, 12, 12, 20, 0),
        );
        final order2 = await orderService.createOrderFromBooking(
          bookingId: booking2.id,
          orderDate: DateTime(2026, 12, 12, 21, 0),
        );

        expect(order1.orderCode, 'ORD-20261212-001');
        expect(order2.orderCode, 'ORD-20261212-002');
        expect(order1.orderCode, isNot(order2.orderCode));
      },
    );

    test(
      'Kode Order tidak menabrakan kode yang sudah ada di penyimpanan',
      () async {
        final serviceWithExistingCode = LocalOrderService(
          bookingService: bookingService,
          productService: productService,
          storage: LocalOrderStorage(
            initialOrders: [
              Order(
                id: 'order-existing',
                orderCode: 'ORD-20261212-001',
                bookingId: 'book-existing',
                productId: 'p-booked',
                customerName: 'Pelanggan Lama',
                customerPhone: '080000000099',
                orderDate: DateTime(2026, 12, 12, 8, 0),
                totalAmount: 120000,
                status: OrderStatus.pending,
                paymentStatus: PaymentStatus.unpaid,
              ),
            ],
          ),
          simulatedDelay: Duration.zero,
        );

        expect(
          serviceWithExistingCode.generateOrderCode(
            date: DateTime(2026, 12, 12),
          ),
          'ORD-20261212-002',
        );
      },
    );

    test(
      'Order dapat diambil berdasarkan ID, kode, dan nomor pelanggan',
      () async {
        final booking = await createActiveBooking(
          productId: 'p-avail-1',
          customerName: 'Siti Aisyah',
          customerPhone: '081234567801',
        );
        final created = await orderService.createOrderFromBooking(
          bookingId: booking.id,
          orderDate: DateTime(2026, 12, 12, 20, 0),
        );

        final byId = await orderService.getOrderById(created.id);
        expect(byId, isNotNull);
        expect(byId!.orderCode, created.orderCode);
        expect(await orderService.getOrderById('tidak-ada'), isNull);
        expect(await orderService.getOrderById('   '), isNull);

        final byCode = await orderService.getOrderByCode(created.orderCode);
        expect(byCode, isNotNull);
        expect(byCode!.id, created.id);
        expect(
          (await orderService.getOrderByCode('ord-20261212-001'))?.id,
          created.id,
        );
        expect(await orderService.getOrderByCode('ORD-99999999-999'), isNull);

        final byCustomer = await orderService.getOrdersByCustomerPhone(
          '081234567801',
        );
        expect(byCustomer.map((order) => order.id), [created.id]);
        expect(
          await orderService.getOrdersByCustomerPhone('080000000000'),
          isEmpty,
        );

        final allOrders = await orderService.getOrders();
        expect(allOrders.length, 1);
      },
    );

    test(
      'Booking yang sudah pernah dikonversi tidak dapat dikonversi lagi',
      () async {
        final booking = await createActiveBooking(productId: 'p-avail-1');
        await orderService.createOrderFromBooking(bookingId: booking.id);

        await expectLater(
          () => orderService.createOrderFromBooking(bookingId: booking.id),
          throwsA(isA<OrderException>()),
        );

        final orders = await orderService.getOrders();
        expect(orders.length, 1);
        expect(await orderService.isBookingConverted(booking.id), isTrue);
        expect(await orderService.canConvertBooking(booking.id), isFalse);
      },
    );

    test(
      'Booking yang dibatalkan tidak dapat dikonversi menjadi Order',
      () async {
        final booking = await createActiveBooking(productId: 'p-avail-1');
        await bookingService.cancelBooking(booking.id);

        await expectLater(
          () => orderService.createOrderFromBooking(bookingId: booking.id),
          throwsA(isA<OrderException>()),
        );
        expect(await orderService.getOrders(), isEmpty);
        expect(await orderService.canConvertBooking(booking.id), isFalse);
      },
    );

    test(
      'Booking yang kedaluwarsa tidak dapat dikonversi menjadi Order',
      () async {
        final booking = await createActiveBooking(productId: 'p-avail-1');
        await bookingService.updateBookingStatus(
          bookingId: booking.id,
          newStatus: BookingStatus.expired,
        );

        await expectLater(
          () => orderService.createOrderFromBooking(bookingId: booking.id),
          throwsA(isA<OrderException>()),
        );
        expect(await orderService.getOrders(), isEmpty);
      },
    );

    test('Booking yang tidak ditemukan atau ID kosong ditolak', () async {
      await expectLater(
        () => orderService.createOrderFromBooking(bookingId: 'tidak-ada'),
        throwsA(isA<OrderException>()),
      );
      await expectLater(
        () => orderService.createOrderFromBooking(bookingId: '   '),
        throwsA(isA<OrderException>()),
      );
      expect(await orderService.isBookingConverted('tidak-ada'), isFalse);
    });

    test(
      'Produk Sold atau tidak lagi terikat booking tidak dapat digunakan',
      () async {
        final inconsistentService = LocalOrderService(
          bookingService: LocalBookingService(
            productService: productService,
            storage: LocalBookingStorage(
              initialBookings: [
                Booking(
                  id: 'b-sold',
                  bookingCode: 'BK-20261212-010',
                  productId: 'p-sold',
                  customerName: 'Pelanggan Sold',
                  customerPhone: '080000000021',
                  source: BookingSource.whatsapp,
                  bookingDate: DateTime(2026, 12, 12, 10, 0),
                  status: BookingStatus.active,
                ),
                Booking(
                  id: 'b-released',
                  bookingCode: 'BK-20261212-011',
                  productId: 'p-avail-2',
                  customerName: 'Pelanggan Lepas',
                  customerPhone: '080000000022',
                  source: BookingSource.tiktokLive,
                  bookingDate: DateTime(2026, 12, 12, 11, 0),
                  status: BookingStatus.active,
                ),
              ],
            ),
            simulatedDelay: Duration.zero,
          ),
          productService: productService,
          storage: LocalOrderStorage(initialOrders: const []),
          simulatedDelay: Duration.zero,
        );

        await expectLater(
          () => inconsistentService.createOrderFromBooking(bookingId: 'b-sold'),
          throwsA(isA<OrderException>()),
        );
        await expectLater(
          () => inconsistentService.createOrderFromBooking(
            bookingId: 'b-released',
          ),
          throwsA(isA<OrderException>()),
        );
        expect(await inconsistentService.getOrders(), isEmpty);
      },
    );

    test('Produk yang tidak ditemukan pada Booking ditolak', () async {
      final missingProductService = LocalOrderService(
        bookingService: LocalBookingService(
          productService: productService,
          storage: LocalBookingStorage(
            initialBookings: [
              Booking(
                id: 'b-missing',
                bookingCode: 'BK-20261212-012',
                productId: 'p-tidak-ada',
                customerName: 'Pelanggan',
                customerPhone: '080000000023',
                source: BookingSource.whatsapp,
                bookingDate: DateTime(2026, 12, 12, 12, 0),
                status: BookingStatus.active,
              ),
            ],
          ),
          simulatedDelay: Duration.zero,
        ),
        productService: productService,
        storage: LocalOrderStorage(initialOrders: const []),
        simulatedDelay: Duration.zero,
      );

      await expectLater(
        () => missingProductService.createOrderFromBooking(
          bookingId: 'b-missing',
        ),
        throwsA(isA<OrderException>()),
      );
    });

    test(
      'Konfirmasi pembayaran mengubah Unpaid menjadi Paid dan menyimpan metode',
      () async {
        final booking = await createActiveBooking(productId: 'p-avail-1');
        final order = await orderService.createOrderFromBooking(
          bookingId: booking.id,
        );

        final paid = await orderService.confirmPayment(
          orderId: order.id,
          paymentMethod: PaymentMethod.bankTransfer,
        );

        expect(paid.paymentStatus, PaymentStatus.paid);
        expect(paid.paymentMethod, PaymentMethod.bankTransfer);
        expect(paid.status, OrderStatus.completed);

        final stored = await orderService.getOrderById(order.id);
        expect(stored!.paymentStatus, PaymentStatus.paid);
      },
    );

    test('Status pembayaran tidak dapat diubah secara sembarangan', () async {
      final booking = await createActiveBooking(productId: 'p-avail-1');
      final order = await orderService.createOrderFromBooking(
        bookingId: booking.id,
      );

      // Paid tanpa metode pembayaran ditolak.
      await expectLater(
        () => orderService.updatePaymentStatus(
          orderId: order.id,
          newStatus: PaymentStatus.paid,
        ),
        throwsA(isA<OrderException>()),
      );

      await orderService.confirmPayment(
        orderId: order.id,
        paymentMethod: PaymentMethod.eWallet,
      );

      // Paid tidak dapat dikembalikan menjadi Unpaid.
      await expectLater(
        () => orderService.updatePaymentStatus(
          orderId: order.id,
          newStatus: PaymentStatus.unpaid,
        ),
        throwsA(isA<OrderException>()),
      );

      // Order yang tidak ditemukan ditolak.
      await expectLater(
        () => orderService.confirmPayment(
          orderId: 'tidak-ada',
          paymentMethod: PaymentMethod.cash,
        ),
        throwsA(isA<OrderException>()),
      );
    });

    test(
      'Order hanya dapat Completed setelah pembayaran dikonfirmasi',
      () async {
        final booking = await createActiveBooking(productId: 'p-avail-1');
        final order = await orderService.createOrderFromBooking(
          bookingId: booking.id,
        );

        await expectLater(
          () => orderService.updateOrderStatus(
            orderId: order.id,
            newStatus: OrderStatus.completed,
          ),
          throwsA(isA<OrderException>()),
        );

        await orderService.confirmPayment(
          orderId: order.id,
          paymentMethod: PaymentMethod.cash,
        );

        // Konfirmasi pembayaran langsung menyelesaikan Order.
        final completed = await orderService.getOrderById(order.id);
        expect(completed!.status, OrderStatus.completed);
        expect(completed.paymentStatus, PaymentStatus.paid);

        // Order yang sudah selesai tidak dapat dibatalkan.
        await expectLater(
          () => orderService.cancelOrder(order.id),
          throwsA(isA<OrderException>()),
        );
        await expectLater(
          () => orderService.updateOrderStatus(
            orderId: order.id,
            newStatus: OrderStatus.cancelled,
          ),
          throwsA(isA<OrderException>()),
        );
      },
    );

    test('Order dapat diambil berdasarkan Booking sumbernya', () async {
      final booking = await createActiveBooking(productId: 'p-avail-1');
      final order = await orderService.createOrderFromBooking(
        bookingId: booking.id,
      );

      final byBooking = await orderService.getOrderByBookingId(booking.id);
      expect(byBooking, isNotNull);
      expect(byBooking!.id, order.id);
      expect(await orderService.getOrderByBookingId('tidak-ada'), isNull);
      expect(await orderService.getOrderByBookingId('   '), isNull);
    });

    test('Order Unpaid dapat dibatalkan dan tidak dapat diubah status pembayarannya', () async {
      final booking = await createActiveBooking(productId: 'p-avail-1');
      final order = await orderService.createOrderFromBooking(
        bookingId: booking.id,
      );

      final cancelled = await orderService.cancelOrder(order.id);
      expect(cancelled.status, OrderStatus.cancelled);
      expect(cancelled.paymentStatus, PaymentStatus.unpaid);

      await expectLater(
        () => orderService.confirmPayment(
          orderId: order.id,
          paymentMethod: PaymentMethod.cash,
        ),
        throwsA(isA<OrderException>()),
      );
      await expectLater(
        () => orderService.updateOrderStatus(
          orderId: order.id,
          newStatus: OrderStatus.completed,
        ),
        throwsA(isA<OrderException>()),
      );
    });

    test('Order yang sudah dibayar tidak dapat dibatalkan', () async {
      final booking = await createActiveBooking(productId: 'p-avail-1');
      final order = await orderService.createOrderFromBooking(
        bookingId: booking.id,
      );
      await orderService.confirmPayment(
        orderId: order.id,
        paymentMethod: PaymentMethod.cash,
      );

      await expectLater(
        () => orderService.cancelOrder(order.id),
        throwsA(isA<OrderException>()),
      );
    });

    test('Admin tidak mendapatkan harga modal dan keuntungan, Owner tetap dapat mengakses', () async {
      final booking = await createActiveBooking(productId: 'p-avail-1');
      final order = await orderService.createOrderFromBooking(
        bookingId: booking.id,
      );

      await expectLater(
        () => orderService.getOrderFinancials(
          orderId: order.id,
          actorRole: UserRole.admin,
        ),
        throwsA(isA<OrderException>()),
      );

      final financials = await orderService.getOrderFinancials(
        orderId: order.id,
        actorRole: UserRole.owner,
      );
      expect(financials.purchasePrice, 50000);
      expect(financials.sellingPrice, 120000);
      expect(financials.profit, 70000);

      // Data Order yang dapat diakses Admin tidak memuat informasi keuangan Owner.
      final adminVisibleOrder = await orderService.getOrderById(order.id);
      final json = adminVisibleOrder!.toJson();
      expect(json.containsKey('purchasePrice'), isFalse);
      expect(json.containsKey('profit'), isFalse);
      expect(json['totalAmount'], 120000);
    });

    test('Validasi konversi Booking mencerminkan kelayakan Booking', () async {
      final booking = await createActiveBooking(productId: 'p-avail-1');

      expect(await orderService.canConvertBooking(booking.id), isTrue);
      expect(await orderService.isBookingConverted(booking.id), isFalse);
      await orderService.validateBookingForConversion(booking.id);

      final cancelled = await createActiveBooking(productId: 'p-avail-2');
      await bookingService.cancelBooking(cancelled.id);
      expect(await orderService.canConvertBooking(cancelled.id), isFalse);
    });

    test(
      'Order tidak tersimpan apabila penandaan Booking converted gagal',
      () async {
        final booking = await createActiveBooking(productId: 'p-avail-1');
        final failingOrderService = LocalOrderService(
          bookingService: _FailingConvertBookingService(
            productService: productService,
            storage: LocalBookingStorage(initialBookings: [booking]),
          ),
          productService: productService,
          storage: LocalOrderStorage(initialOrders: const []),
          simulatedDelay: Duration.zero,
        );

        await expectLater(
          () =>
              failingOrderService.createOrderFromBooking(bookingId: booking.id),
          throwsA(isA<OrderException>()),
        );

        expect(await failingOrderService.getOrders(), isEmpty);
      },
    );
  });
}

/// BookingService tiruan untuk menguji rollback Order saat konversi Booking gagal.
class _FailingConvertBookingService extends LocalBookingService {
  _FailingConvertBookingService({
    required super.productService,
    required super.storage,
  }) : super(simulatedDelay: Duration.zero);

  @override
  Future<Booking> markBookingAsConverted(String bookingId) async {
    throw const BookingException('Simulasi gagal menandai booking converted');
  }
}

/// ProductService tiruan untuk menguji kegagalan pembaruan status produk.
class _FailingUpdateProductService extends LocalProductService {
  _FailingUpdateProductService({required super.initialProducts})
    : super(simulatedDelay: Duration.zero);

  @override
  Future<Product> updateProduct(Product product, {UserRole? actorRole}) async {
    throw const ProductException('Simulasi gagal memperbarui produk');
  }
}
