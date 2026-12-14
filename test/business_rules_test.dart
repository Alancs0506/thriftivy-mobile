import 'package:flutter_test/flutter_test.dart';
import 'package:thriftivy_mobile/models/booking.dart';
import 'package:thriftivy_mobile/models/order.dart';
import 'package:thriftivy_mobile/models/product.dart';
import 'package:thriftivy_mobile/models/user_role.dart';
import 'package:thriftivy_mobile/services/auth_service.dart';
import 'package:thriftivy_mobile/services/booking_service.dart';
import 'package:thriftivy_mobile/services/order_service.dart';
import 'package:thriftivy_mobile/services/product_service.dart';

void main() {
  late LocalProductService products;
  late LocalBookingService bookings;
  late LocalOrderService orders;

  setUp(() {
    products = LocalProductService(simulatedDelay: Duration.zero);
    bookings = LocalBookingService(
      productService: products,
      simulatedDelay: Duration.zero,
    );
    orders = LocalOrderService(
      bookingService: bookings,
      productService: products,
      simulatedDelay: Duration.zero,
    );
  });

  Future<Product> findProduct(String id) async {
    final list = await products.getProducts();
    return list.firstWhere((p) => p.id == id);
  }

  Future<Booking> createActiveBooking({
    String productId = 'prod-001',
    BookingSource source = BookingSource.whatsapp,
  }) {
    return bookings.createBooking(
      productId: productId,
      customerName: 'Pelanggan Thriftivy',
      customerPhone: '081234567890',
      source: source,
    );
  }

  group('Autentikasi simulasi (Owner/Admin)', () {
    test('Login Owner mengembalikan peran owner', () async {
      final auth = MockAuthService(simulatedDelay: Duration.zero);
      final user = await auth.login(
        email: 'owner@thriftivy.local',
        password: 'rahasia123',
      );
      await expectLater(user.role, UserRole.owner);
      await expectLater(user.email, 'owner@thriftivy.local');
    });

    test('Login Admin mengembalikan peran admin', () async {
      final auth = MockAuthService(simulatedDelay: Duration.zero);
      final user = await auth.login(
        email: 'admin@thriftivy.local',
        password: 'rahasia123',
      );
      await expectLater(user.role, UserRole.admin);
    });

    test('Email tidak dikenal melempar AuthException', () async {
      final auth = MockAuthService(simulatedDelay: Duration.zero);
      await expectLater(
        auth.login(email: 'tidak-ada@thriftivy.local', password: 'rahasia123'),
        throwsA(isA<AuthException>()),
      );
    });
  });

  group('Booking dan stok', () {
    test(
      'Booking mengunci produk, cegah double booking, dan batal melepas stok',
      () async {
        final booking = await createActiveBooking();
        await expectLater(booking.status, BookingStatus.active);

        var product = await findProduct('prod-001');
        await expectLater(product.status, ProductStatus.booked);

        await expectLater(
          createActiveBooking(source: BookingSource.tiktokLive),
          throwsA(isA<BookingException>()),
        );

        await bookings.cancelBooking(booking.id);

        product = await findProduct('prod-001');
        await expectLater(product.status, ProductStatus.available);

        final cancelled = await bookings.getBookingById(booking.id);
        await expectLater(cancelled!.status, BookingStatus.cancelled);
      },
    );
  });

  group('Konversi Booking ke Order', () {
    test(
      'Booking Active menjadi Order Pending/Unpaid dan produk tetap Booked',
      () async {
        final booking = await createActiveBooking(
          source: BookingSource.tiktokLive,
        );

        final order = await orders.createOrderFromBooking(
          bookingId: booking.id,
          paymentMethod: PaymentMethod.cash,
        );

        await expectLater(order.status, OrderStatus.pending);
        await expectLater(order.paymentStatus, PaymentStatus.unpaid);
        await expectLater(order.bookingId, booking.id);

        final afterBooking = await bookings.getBookingById(booking.id);
        await expectLater(afterBooking!.status, BookingStatus.converted);

        final product = await findProduct('prod-001');
        await expectLater(product.status, ProductStatus.booked);

        // Satu booking maksimal satu order.
        await expectLater(
          orders.createOrderFromBooking(bookingId: booking.id),
          throwsA(isA<OrderException>()),
        );
      },
    );
  });

  group('Pembayaran dan pembatalan Order', () {
    test(
      'Pembayaran mengonfirmasi order, menjual produk, dan menolak bayar ganda',
      () async {
        final booking = await createActiveBooking();
        final order = await orders.createOrderFromBooking(
          bookingId: booking.id,
        );

        final paid = await orders.confirmPayment(
          orderId: order.id,
          paymentMethod: PaymentMethod.bankTransfer,
        );

        await expectLater(paid.paymentStatus, PaymentStatus.paid);
        await expectLater(paid.status, OrderStatus.completed);
        await expectLater(paid.paymentMethod, PaymentMethod.bankTransfer);

        final product = await findProduct('prod-001');
        await expectLater(product.status, ProductStatus.sold);

        // Pembayaran kedua ditolak.
        await expectLater(
          orders.confirmPayment(
            orderId: order.id,
            paymentMethod: PaymentMethod.cash,
          ),
          throwsA(isA<OrderException>()),
        );

        // Order yang sudah lunas tidak boleh dibatalkan.
        await expectLater(
          orders.cancelOrder(order.id),
          throwsA(isA<OrderException>()),
        );
      },
    );

    test(
      'Batalkan order unpaid: order & booking Cancelled, produk Available',
      () async {
        final booking = await createActiveBooking();
        final order = await orders.createOrderFromBooking(
          bookingId: booking.id,
        );

        await expectLater(
          (await findProduct('prod-001')).status,
          ProductStatus.booked,
        );
        await expectLater(
          (await bookings.getBookingById(booking.id))!.status,
          BookingStatus.converted,
        );

        await orders.cancelOrder(order.id);

        final cancelledOrder = await orders.getOrderById(order.id);
        await expectLater(cancelledOrder!.status, OrderStatus.cancelled);

        final cancelledBooking = await bookings.getBookingById(booking.id);
        await expectLater(cancelledBooking!.status, BookingStatus.cancelled);

        final product = await findProduct('prod-001');
        await expectLater(product.status, ProductStatus.available);
      },
    );
  });

  group('Hak akses keuangan', () {
    test('Owner melihat keuangan order; Admin ditolak', () async {
      final booking = await createActiveBooking();
      final order = await orders.createOrderFromBooking(bookingId: booking.id);
      await orders.confirmPayment(
        orderId: order.id,
        paymentMethod: PaymentMethod.eWallet,
      );

      final financials = await orders.getOrderFinancials(
        orderId: order.id,
        actorRole: UserRole.owner,
      );
      await expectLater(financials.purchasePrice, 55000);
      await expectLater(financials.sellingPrice, 115000);
      await expectLater(financials.profit, 60000);

      await expectLater(
        orders.getOrderFinancials(orderId: order.id, actorRole: UserRole.admin),
        throwsA(isA<OrderException>()),
      );
    });
  });
}
