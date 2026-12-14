import 'package:flutter_test/flutter_test.dart';
import 'package:thriftivy_mobile/models/booking.dart';
import 'package:thriftivy_mobile/models/product.dart';
import 'package:thriftivy_mobile/models/user_role.dart';
import 'package:thriftivy_mobile/services/booking_service.dart';
import 'package:thriftivy_mobile/services/product_service.dart';

class _TestBookingFixtures {
  static Product makeProduct({
    required String id,
    required String code,
    ProductStatus status = ProductStatus.available,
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
      description: 'Produk contoh untuk pengujian unit booking.',
      purchasePrice: 50000,
      sellingPrice: 120000,
      status: status,
      createdAt: DateTime(2026, 12, 12, 9, 0),
    );
  }
}

/// ProductService tiruan untuk menguji konsistensi ketika update produk gagal.
class _FailingUpdateProductService extends LocalProductService {
  _FailingUpdateProductService({required super.initialProducts})
    : super(simulatedDelay: Duration.zero);

  @override
  Future<Product> updateProduct(Product product, {UserRole? actorRole}) async {
    throw const ProductException('Simulasi gagal memperbarui produk');
  }
}

void main() {
  group('Model Booking dan Serialisasi JSON', () {
    test(
      'fromJson dan toJson berfungsi dengan benar untuk tanggal dan enum',
      () {
        final bookingDate = DateTime(2026, 12, 12, 18, 30, 15);
        final original = Booking(
          id: 'book-101',
          bookingCode: 'BK-20261212-001',
          productId: 'prod-1',
          customerName: 'Contoh Pelanggan',
          customerPhone: '080000000010',
          source: BookingSource.tiktokLive,
          bookingDate: bookingDate,
          status: BookingStatus.active,
          notes: 'Catatan live sesi malam',
        );

        final json = original.toJson();
        final decoded = Booking.fromJson(json);

        expect(decoded.id, original.id);
        expect(decoded.bookingCode, original.bookingCode);
        expect(decoded.productId, original.productId);
        expect(decoded.customerName, original.customerName);
        expect(decoded.customerPhone, original.customerPhone);
        expect(decoded.source, BookingSource.tiktokLive);
        expect(decoded.bookingDate, bookingDate);
        expect(decoded.status, BookingStatus.active);
        expect(decoded.notes, 'Catatan live sesi malam');
      },
    );

    test('fromJson menolak data wajib kosong, enum tidak dikenal, dan tanggal tidak valid', () {
      expect(
        () => Booking.fromJson({
          'id': '',
          'bookingCode': 'BK-20261212-001',
          'productId': 'prod-1',
          'customerName': 'Contoh',
          'customerPhone': '080000000001',
          'source': 'whatsapp',
          'bookingDate': '2026-12-12T10:00:00.000',
          'status': 'active',
        }),
        throwsFormatException,
      );

      expect(
        () => Booking.fromJson({
          'id': 'b-1',
          'bookingCode': 'BK-20261212-001',
          'productId': 'prod-1',
          'customerName': 'Contoh',
          'customerPhone': '080000000001',
          'source': 'instagram',
          'bookingDate': '2026-12-12T10:00:00.000',
          'status': 'active',
        }),
        throwsFormatException,
      );

      expect(
        () => Booking.fromJson({
          'id': 'b-1',
          'bookingCode': 'BK-20261212-001',
          'productId': 'prod-1',
          'customerName': 'Contoh',
          'customerPhone': '080000000001',
          'source': 'whatsapp',
          'bookingDate': 'bukan-tanggal',
          'status': 'active',
        }),
        throwsFormatException,
      );
    });
  });

  group('LocalBookingService Business Logic & Konsistensi Produk', () {
    late LocalProductService productService;
    late LocalBookingService bookingService;

    setUp(() {
      productService = LocalProductService(
        simulatedDelay: Duration.zero,
        initialProducts: [
          _TestBookingFixtures.makeProduct(
            id: 'p-avail-1',
            code: 'TF-TEST-01',
            status: ProductStatus.available,
          ),
          _TestBookingFixtures.makeProduct(
            id: 'p-avail-2',
            code: 'TF-TEST-02',
            status: ProductStatus.available,
          ),
          _TestBookingFixtures.makeProduct(
            id: 'p-booked',
            code: 'TF-TEST-03',
            status: ProductStatus.booked,
          ),
          _TestBookingFixtures.makeProduct(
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
    });

    test(
      'Booking berhasil dibuat dan mengubah status produk menjadi Booked',
      () async {
        final created = await bookingService.createBooking(
          productId: 'p-avail-1',
          customerName: 'Contoh Pembeli A',
          customerPhone: '080000000011',
          source: BookingSource.tiktokLive,
          notes: 'Keep sampai konfirmasi',
          bookingDate: DateTime(2026, 12, 12, 19, 0),
        );

        expect(created.status, BookingStatus.active);
        expect(created.source, BookingSource.tiktokLive);
        expect(created.bookingCode, 'BK-20261212-001');

        final products = await productService.getProducts();
        final updatedProduct = products.firstWhere((p) => p.id == 'p-avail-1');
        expect(updatedProduct.status, ProductStatus.booked);
        expect(
          await bookingService.hasActiveBookingForProduct('p-avail-1'),
          isTrue,
        );
      },
    );

    test('Booking tidak dapat dibuat jika produk sudah Booked', () async {
      await expectLater(
        () => bookingService.createBooking(
          productId: 'p-booked',
          customerName: 'Contoh Pembeli B',
          customerPhone: '080000000012',
          source: BookingSource.whatsapp,
        ),
        throwsA(isA<BookingException>()),
      );
    });

    test('Booking tidak dapat dibuat jika produk sudah Sold', () async {
      await expectLater(
        () => bookingService.createBooking(
          productId: 'p-sold',
          customerName: 'Contoh Pembeli C',
          customerPhone: '080000000013',
          source: BookingSource.whatsapp,
        ),
        throwsA(isA<BookingException>()),
      );
    });

    test('Satu produk tidak dapat memiliki dua booking aktif', () async {
      // Skenario 1: setelah booking pertama sukses, booking kedua ditolak
      await bookingService.createBooking(
        productId: 'p-avail-1',
        customerName: 'Contoh Pembeli 1',
        customerPhone: '080000000014',
        source: BookingSource.tiktokLive,
      );

      await expectLater(
        () => bookingService.createBooking(
          productId: 'p-avail-1',
          customerName: 'Contoh Pembeli 2',
          customerPhone: '080000000015',
          source: BookingSource.whatsapp,
        ),
        throwsA(isA<BookingException>()),
      );

      // Skenario 2: jika storage sudah memiliki active booking untuk p-avail-2
      final seededStorage = LocalBookingStorage(
        initialBookings: [
          Booking(
            id: 'existing-active',
            bookingCode: 'BK-20261212-099',
            productId: 'p-avail-2',
            customerName: 'Contoh Pembeli Lama',
            customerPhone: '080000000016',
            source: BookingSource.whatsapp,
            bookingDate: DateTime(2026, 12, 12, 10, 0),
            status: BookingStatus.active,
          ),
        ],
      );
      final serviceWithExistingActive = LocalBookingService(
        productService: productService,
        storage: seededStorage,
        simulatedDelay: Duration.zero,
      );

      await expectLater(
        () => serviceWithExistingActive.createBooking(
          productId: 'p-avail-2',
          customerName: 'Contoh Pembeli Baru',
          customerPhone: '080000000017',
          source: BookingSource.tiktokLive,
        ),
        throwsA(isA<BookingException>()),
      );
    });

    test(
      'Pembatalan booking mengembalikan status produk menjadi Available',
      () async {
        final created = await bookingService.createBooking(
          productId: 'p-avail-1',
          customerName: 'Contoh Pembeli Batal',
          customerPhone: '080000000018',
          source: BookingSource.whatsapp,
        );

        final cancelled = await bookingService.cancelBooking(created.id);
        expect(cancelled.status, BookingStatus.cancelled);

        final products = await productService.getProducts();
        final product = products.firstWhere((p) => p.id == 'p-avail-1');
        expect(product.status, ProductStatus.available);
        expect(
          await bookingService.hasActiveBookingForProduct('p-avail-1'),
          isFalse,
        );
      },
    );

    test(
      'Booking Expired mengembalikan status produk menjadi Available',
      () async {
        final created = await bookingService.createBooking(
          productId: 'p-avail-1',
          customerName: 'Contoh Pembeli Expired',
          customerPhone: '080000000019',
          source: BookingSource.tiktokLive,
        );

        final expired = await bookingService.updateBookingStatus(
          bookingId: created.id,
          newStatus: BookingStatus.expired,
        );
        expect(expired.status, BookingStatus.expired);

        final products = await productService.getProducts();
        final product = products.firstWhere((p) => p.id == 'p-avail-1');
        expect(product.status, ProductStatus.available);
        expect(
          await bookingService.hasActiveBookingForProduct('p-avail-1'),
          isFalse,
        );
      },
    );

    test('Booking Converted tidak dapat dibatalkan dan menjaga status produk tetap Sold', () async {
      final created = await bookingService.createBooking(
        productId: 'p-avail-1',
        customerName: 'Contoh Pembeli Order',
        customerPhone: '080000000020',
        source: BookingSource.whatsapp,
      );

      final converted = await bookingService.updateBookingStatus(
        bookingId: created.id,
        newStatus: BookingStatus.converted,
      );
      expect(converted.status, BookingStatus.converted);

      var products = await productService.getProducts();
      expect(
        products.firstWhere((p) => p.id == 'p-avail-1').status,
        ProductStatus.sold,
      );

      await expectLater(
        () => bookingService.cancelBooking(created.id),
        throwsA(isA<BookingException>()),
      );
      await expectLater(
        () => bookingService.updateBookingStatus(
          bookingId: created.id,
          newStatus: BookingStatus.expired,
        ),
        throwsA(isA<BookingException>()),
      );

      products = await productService.getProducts();
      expect(
        products.firstWhere((p) => p.id == 'p-avail-1').status,
        ProductStatus.sold,
      );
    });

    test('Booking dapat diambil berdasarkan ID dan status', () async {
      final b1 = await bookingService.createBooking(
        productId: 'p-avail-1',
        customerName: 'Contoh Pembeli Satu',
        customerPhone: '080000000021',
        source: BookingSource.tiktokLive,
      );
      final b2 = await bookingService.createBooking(
        productId: 'p-avail-2',
        customerName: 'Contoh Pembeli Dua',
        customerPhone: '080000000022',
        source: BookingSource.whatsapp,
      );
      await bookingService.cancelBooking(b2.id);

      final fetchedById = await bookingService.getBookingById(b1.id);
      expect(fetchedById, isNotNull);
      expect(fetchedById!.bookingCode, b1.bookingCode);
      expect(await bookingService.getBookingById('tidak-ada'), isNull);

      final activeList = await bookingService.getBookingsByStatus(
        BookingStatus.active,
      );
      final cancelledList = await bookingService.getBookingsByStatus(
        BookingStatus.cancelled,
      );
      final allList = await bookingService.getBookings();

      expect(activeList.map((b) => b.id), [b1.id]);
      expect(cancelledList.map((b) => b.id), [b2.id]);
      expect(allList.length, 2);
    });

    test(
      'Kode booking tidak duplikat dalam data yang dikelola service',
      () async {
        final date = DateTime(2026, 12, 12, 12, 0);
        final b1 = await bookingService.createBooking(
          productId: 'p-avail-1',
          customerName: 'Contoh Pembeli X',
          customerPhone: '080000000023',
          source: BookingSource.tiktokLive,
          bookingDate: date,
        );
        final b2 = await bookingService.createBooking(
          productId: 'p-avail-2',
          customerName: 'Contoh Pembeli Y',
          customerPhone: '080000000024',
          source: BookingSource.whatsapp,
          bookingDate: date,
        );
        await bookingService.cancelBooking(b1.id);
        final b3 = await bookingService.createBooking(
          productId: 'p-avail-1',
          customerName: 'Contoh Pembeli Z',
          customerPhone: '080000000025',
          source: BookingSource.whatsapp,
          bookingDate: date,
        );

        final codes = {b1.bookingCode, b2.bookingCode, b3.bookingCode};
        expect(codes.length, 3);
        expect(b1.bookingCode, 'BK-20261212-001');
        expect(b2.bookingCode, 'BK-20261212-002');
        expect(b3.bookingCode, 'BK-20261212-003');
      },
    );

    test(
      'Booking tidak tersimpan apabila pembaruan status produk gagal',
      () async {
        final failingProductService = _FailingUpdateProductService(
          initialProducts: [
            _TestBookingFixtures.makeProduct(
              id: 'p-fail',
              code: 'TF-FAIL-01',
              status: ProductStatus.available,
            ),
          ],
        );
        final safeBookingService = LocalBookingService(
          productService: failingProductService,
          storage: LocalBookingStorage(initialBookings: const []),
          simulatedDelay: Duration.zero,
        );

        await expectLater(
          () => safeBookingService.createBooking(
            productId: 'p-fail',
            customerName: 'Contoh Pembeli Fail',
            customerPhone: '080000000026',
            source: BookingSource.tiktokLive,
          ),
          throwsA(isA<BookingException>()),
        );

        expect(await safeBookingService.getBookings(), isEmpty);
      },
    );
  });
}
