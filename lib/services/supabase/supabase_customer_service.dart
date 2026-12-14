import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../models/booking.dart';
import '../../models/customer.dart';
import '../../models/order.dart';
import '../customer_service.dart';
import 'supabase_mappers.dart';

/// Implementasi [CustomerService] memakai REST pada tabel `bookings`, `orders`,
/// dan `customers`.
///
/// Daftar pelanggan diturunkan dari data transaksi nyata (snapshot nama/nomor)
/// lalu diperkaya tabel `customers` bila tersedia. Riwayat dihubungkan lewat
/// nomor WhatsApp snapshot (dan `customer_id` bila terisi).
class SupabaseCustomerService implements CustomerService {
  SupabaseCustomerService(this._client);

  final sb.SupabaseClient _client;

  static const String _bookingsTable = 'bookings';
  static const String _ordersTable = 'orders';
  static const String _customersTable = 'customers';

  @override
  bool get isLocalStorage => false;

  @override
  Future<List<CustomerWithStats>> getCustomerSummaries() async {
    final results = await Future.wait([
      _client
          .from(_bookingsTable)
          .select()
          .order('booking_date', ascending: false),
      _client.from(_ordersTable).select().order('order_date', ascending: false),
    ]);

    final bookingRows = results[0] as List;
    final orderRows = results[1] as List;

    final bookings = bookingRows
        .map(
          (raw) => Booking.fromJson(
            rowToCamel(Map<String, dynamic>.from(raw as Map)),
          ),
        )
        .toList();
    final orders = orderRows
        .map(
          (raw) =>
              Order.fromJson(rowToCamel(Map<String, dynamic>.from(raw as Map))),
        )
        .toList();

    List<Customer> existingCustomers = const [];
    try {
      final customerRows = await _client
          .from(_customersTable)
          .select()
          .order('created_at', ascending: false);
      existingCustomers = (customerRows as List)
          .map(
            (raw) => Customer.fromJson(
              rowToCamel(Map<String, dynamic>.from(raw as Map)),
            ),
          )
          .toList();
    } on sb.PostgrestException {
      // Tabel belum terisi atau kebijakan RLS membatasi: tetap tampilkan
      // pelanggan yang berasal dari data booking/order sebenarnya.
      existingCustomers = const [];
    }

    return buildCustomerSummaries(
      bookings: bookings,
      orders: orders,
      existingCustomers: existingCustomers,
    );
  }

  @override
  Future<List<Booking>> getBookingsForCustomer(Customer customer) async {
    final key = normalizeCustomerPhone(customer.whatsappNumber);
    if (key.isEmpty) return const [];

    final rows = await _client
        .from(_bookingsTable)
        .select()
        .order('booking_date', ascending: false);

    final all = (rows as List)
        .map(
          (raw) => Booking.fromJson(
            rowToCamel(Map<String, dynamic>.from(raw as Map)),
          ),
        )
        .toList();

    return all
        .where(
          (booking) => normalizeCustomerPhone(booking.customerPhone) == key,
        )
        .toList();
  }

  @override
  Future<List<Order>> getOrdersForCustomer(Customer customer) async {
    final key = normalizeCustomerPhone(customer.whatsappNumber);
    if (key.isEmpty) return const [];

    final rows = await _client
        .from(_ordersTable)
        .select()
        .order('order_date', ascending: false);

    final all = (rows as List)
        .map(
          (raw) =>
              Order.fromJson(rowToCamel(Map<String, dynamic>.from(raw as Map))),
        )
        .toList();

    return all
        .where((order) => normalizeCustomerPhone(order.customerPhone) == key)
        .toList();
  }
}
