import '../models/booking.dart';
import '../models/customer.dart';
import '../models/order.dart';
import 'booking_service.dart';
import 'order_service.dart';

/// Exception khusus untuk pengelolaan data pelanggan.
class CustomerException implements Exception {
  final String message;

  const CustomerException(this.message);

  @override
  String toString() => message;
}

/// Menormalkan nomor WhatsApp untuk pengelompokan dan pencocokan.
///
/// Menghapus karakter non-digit dan menyamakan awalan `62` (kode negara
/// Indonesia) menjadi `0` sehingga `+62812...` dan `0812...` dianggap nomor sama.
String normalizeCustomerPhone(String phone) {
  var digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.startsWith('62')) {
    digits = '0${digits.substring(2)}';
  }
  return digits;
}

/// Kontrak layanan Pelanggan agar UI terpisah dari sumber data.
abstract class CustomerService {
  bool get isLocalStorage;

  /// Mengembalikan daftar pelanggan beserta jumlah booking/order/transaksi.
  Future<List<CustomerWithStats>> getCustomerSummaries();

  /// Riwayat booking untuk satu pelanggan (dihubungkan via nomor WhatsApp
  /// snapshot, dan `customer_id` bila tersedia pada implementasi backend).
  Future<List<Booking>> getBookingsForCustomer(Customer customer);

  /// Riwayat pesanan untuk satu pelanggan.
  Future<List<Order>> getOrdersForCustomer(Customer customer);
}

class _CustomerGroup {
  String name;
  String phone;
  DateTime? lastActivityAt;
  final List<Booking> bookings = [];
  final List<Order> orders = [];

  _CustomerGroup({
    required this.name,
    required this.phone,
    this.lastActivityAt,
  });
}

/// Mengelompokkan booking dan order menjadi daftar pelanggan + statistik.
///
/// Sumber kebenaran adalah data transaksi nyata (bukan pelanggan palsu).
/// [existingCustomers] opsional dari tabel `customers` untuk memperkaya
/// `customer_id`, username TikTok, dan catatan alamat bila tersedia.
List<CustomerWithStats> buildCustomerSummaries({
  required List<Booking> bookings,
  required List<Order> orders,
  List<Customer> existingCustomers = const [],
}) {
  final groups = <String, _CustomerGroup>{};

  void touch({
    required String key,
    required String name,
    required String phone,
    required DateTime date,
  }) {
    final existing = groups[key];
    if (existing == null) {
      groups[key] = _CustomerGroup(
        name: name,
        phone: phone,
        lastActivityAt: date,
      );
      return;
    }
    if (existing.lastActivityAt == null ||
        date.isAfter(existing.lastActivityAt!)) {
      existing
        ..name = name
        ..phone = phone
        ..lastActivityAt = date;
    }
  }

  for (final booking in bookings) {
    final key = normalizeCustomerPhone(booking.customerPhone);
    if (key.isEmpty) continue;
    touch(
      key: key,
      name: booking.customerName,
      phone: booking.customerPhone,
      date: booking.bookingDate,
    );
    groups[key]!.bookings.add(booking);
  }

  for (final order in orders) {
    final key = normalizeCustomerPhone(order.customerPhone);
    if (key.isEmpty) continue;
    touch(
      key: key,
      name: order.customerName,
      phone: order.customerPhone,
      date: order.orderDate,
    );
    groups[key]!.orders.add(order);
  }

  final rowByPhone = <String, Customer>{};
  for (final customer in existingCustomers) {
    final key = normalizeCustomerPhone(customer.whatsappNumber);
    if (key.isNotEmpty) {
      rowByPhone[key] = customer;
    }
  }

  final summaries = <CustomerWithStats>[];

  groups.forEach((key, group) {
    final matchedRow = rowByPhone[key];
    final displayName = (matchedRow?.name.trim().isNotEmpty ?? false)
        ? matchedRow!.name.trim()
        : group.name;
    final displayPhone = group.phone.trim().isNotEmpty
        ? group.phone
        : (matchedRow?.whatsappNumber ?? '');

    final customer = Customer(
      id: matchedRow?.id ?? 'phone:$key',
      name: displayName,
      whatsappNumber: displayPhone,
      tiktokUsername: matchedRow?.tiktokUsername,
      addressNote: matchedRow?.addressNote,
      isActive: matchedRow?.isActive ?? true,
      createdAt: matchedRow?.createdAt,
    );

    final paidOrders = group.orders
        .where(
          (o) =>
              o.paymentStatus == PaymentStatus.paid &&
              o.status == OrderStatus.completed,
        )
        .toList();

    var totalSpent = 0;
    for (final order in paidOrders) {
      totalSpent += order.totalAmount;
    }

    summaries.add(
      CustomerWithStats(
        customer: customer,
        bookingCount: group.bookings.length,
        orderCount: group.orders.length,
        paidOrderCount: paidOrders.length,
        totalSpent: totalSpent,
        lastActivityAt: group.lastActivityAt,
      ),
    );
  });

  summaries.sort((a, b) {
    final aDate = a.lastActivityAt;
    final bDate = b.lastActivityAt;
    if (aDate == null && bDate == null) {
      return a.customer.name.toLowerCase().compareTo(
        b.customer.name.toLowerCase(),
      );
    }
    if (aDate == null) return 1;
    if (bDate == null) return -1;
    final byDate = bDate.compareTo(aDate);
    if (byDate != 0) return byDate;
    return a.customer.name.toLowerCase().compareTo(
      b.customer.name.toLowerCase(),
    );
  });

  return summaries;
}

/// Implementasi lokal [CustomerService] yang menurunkan data pelanggan dari
/// booking dan order yang sudah ada (tanpa data palsu).
class LocalCustomerService implements CustomerService {
  LocalCustomerService({
    required this.bookingService,
    required this.orderService,
    this.simulatedDelay = const Duration(milliseconds: 150),
  });

  final BookingService bookingService;
  final OrderService orderService;
  final Duration simulatedDelay;

  @override
  bool get isLocalStorage => true;

  Future<void> _applyDelay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  @override
  Future<List<CustomerWithStats>> getCustomerSummaries() async {
    await _applyDelay();
    final results = await Future.wait([
      bookingService.getBookings(),
      orderService.getOrders(),
    ]);
    final bookings = results[0] as List<Booking>;
    final orders = results[1] as List<Order>;
    return buildCustomerSummaries(bookings: bookings, orders: orders);
  }

  @override
  Future<List<Booking>> getBookingsForCustomer(Customer customer) async {
    await _applyDelay();
    final key = normalizeCustomerPhone(customer.whatsappNumber);
    if (key.isEmpty) return const [];
    final bookings = await bookingService.getBookings();
    final result = bookings
        .where((b) => normalizeCustomerPhone(b.customerPhone) == key)
        .toList();
    result.sort((a, b) => b.bookingDate.compareTo(a.bookingDate));
    return result;
  }

  @override
  Future<List<Order>> getOrdersForCustomer(Customer customer) async {
    await _applyDelay();
    final key = normalizeCustomerPhone(customer.whatsappNumber);
    if (key.isEmpty) return const [];
    final orders = await orderService.getOrders();
    final result = orders
        .where((o) => normalizeCustomerPhone(o.customerPhone) == key)
        .toList();
    result.sort((a, b) => b.orderDate.compareTo(a.orderDate));
    return result;
  }
}
