import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../models/booking.dart';
import '../booking_service.dart';
import 'supabase_mappers.dart';

/// Implementasi [BookingService] memakai REST untuk baca dan RPC untuk
/// seluruh operasi tulis transaksional (buat/batal booking).
///
/// Perubahan status produk dan konsistensi stok ditangani atomik oleh RPC
/// `create_booking` / `cancel_booking` serta trigger di database.
class SupabaseBookingService implements BookingService {
  SupabaseBookingService(this._client);

  final sb.SupabaseClient _client;

  static const String _table = 'bookings';

  @override
  bool get isLocalStorage => false;

  @override
  Future<List<Booking>> getBookings() async {
    final rows = await _client
        .from(_table)
        .select()
        .order('booking_date', ascending: false);
    return (rows as List)
        .map(
          (raw) => Booking.fromJson(
            rowToCamel(Map<String, dynamic>.from(raw as Map)),
          ),
        )
        .toList();
  }

  @override
  Future<Booking?> getBookingById(String id) async {
    final row = await _client.from(_table).select().eq('id', id).maybeSingle();
    if (row == null) return null;
    return Booking.fromJson(rowToCamel(Map<String, dynamic>.from(row as Map)));
  }

  @override
  Future<List<Booking>> getBookingsByStatus(BookingStatus status) async {
    final rows = await _client
        .from(_table)
        .select()
        .eq('status', status.name)
        .order('booking_date', ascending: false);
    return (rows as List)
        .map(
          (raw) => Booking.fromJson(
            rowToCamel(Map<String, dynamic>.from(raw as Map)),
          ),
        )
        .toList();
  }

  @override
  Future<bool> hasActiveBookingForProduct(String productId) async {
    final rows = await _client
        .from(_table)
        .select('id')
        .eq('product_id', productId)
        .eq('status', BookingStatus.active.name)
        .limit(1);
    return (rows as List).isNotEmpty;
  }

  @override
  Future<Booking> createBooking({
    required String productId,
    required String customerName,
    required String customerPhone,
    required BookingSource source,
    String? notes,
    DateTime? bookingDate,
  }) async {
    try {
      final result = await _client.rpc(
        'create_booking',
        params: {
          'p_product_id': productId,
          'p_customer_name': customerName,
          'p_customer_phone': customerPhone,
          'p_source': _sourceToDb(source),
          'p_notes': notes,
          'p_booking_date': bookingDate?.toUtc().toIso8601String(),
        },
      );
      return Booking.fromJson(
        rowToCamel(Map<String, dynamic>.from(result as Map)),
      );
    } on sb.PostgrestException catch (e) {
      throw BookingException(e.message);
    }
  }

  @override
  Future<Booking> cancelBooking(String bookingId) {
    return _transition(rpcName: 'cancel_booking', bookingId: bookingId);
  }

  @override
  Future<Booking> updateBookingStatus({
    required String bookingId,
    required BookingStatus newStatus,
  }) async {
    // Alur yang didukung aplikasi: pembatalan booking aktif. Perubahan lain
    // (expired) ditunda bersama aturan kedaluwarsa 24 jam; konversi ke order
    // ditangani oleh RPC create_order_from_booking.
    if (newStatus == BookingStatus.cancelled) {
      return cancelBooking(bookingId);
    }
    throw BookingException(
      'Perubahan status booking ke ${newStatus.label} tidak didukung melalui jalur ini.',
    );
  }

  @override
  Future<Booking> markBookingAsConverted(String bookingId) async {
    // Konversi booking menjadi order dilakukan atomik oleh
    // create_order_from_booking RPC; tidak ada RPC terpisah untuk ini.
    throw const BookingException(
      'Konversi booking ditangani oleh alur pembuatan Order (create_order_from_booking).',
    );
  }

  Future<Booking> _transition({
    required String rpcName,
    required String bookingId,
  }) async {
    try {
      final result = await _client.rpc(
        rpcName,
        params: {'p_booking_id': bookingId},
      );
      return Booking.fromJson(
        rowToCamel(Map<String, dynamic>.from(result as Map)),
      );
    } on sb.PostgrestException catch (e) {
      throw BookingException(e.message);
    }
  }

  String _sourceToDb(BookingSource source) {
    switch (source) {
      case BookingSource.tiktokLive:
        return 'tiktok_live';
      case BookingSource.whatsapp:
        return 'whatsapp';
    }
  }

  @override
  String generateBookingCode({DateTime? date}) {
    // Kode dibuat oleh database/RPC dengan penomoran yang aman terhadap konkuren.
    throw UnimplementedError(
      'Kode booking dibuat oleh database melalui RPC create_booking.',
    );
  }
}
