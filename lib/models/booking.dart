import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Status alur hidup booking barang thrift.
enum BookingStatus {
  active,
  expired,
  cancelled,
  converted,
}

/// Ekstensi label, warna, parsing, dan aturan transisi untuk [BookingStatus].
extension BookingStatusX on BookingStatus {
  String get label {
    switch (this) {
      case BookingStatus.active:
        return 'Active';
      case BookingStatus.expired:
        return 'Expired';
      case BookingStatus.cancelled:
        return 'Cancelled';
      case BookingStatus.converted:
        return 'Converted';
    }
  }

  String get jsonValue => name;

  Color get textColor {
    switch (this) {
      case BookingStatus.active:
        return AppColors.statusBooked;
      case BookingStatus.expired:
        return AppColors.brownMuted;
      case BookingStatus.cancelled:
        return AppColors.coralRedDark;
      case BookingStatus.converted:
        return AppColors.statusAvailable;
    }
  }

  Color get backgroundColor {
    switch (this) {
      case BookingStatus.active:
        return AppColors.statusBookedBg;
      case BookingStatus.expired:
        return AppColors.statusSoldBg;
      case BookingStatus.cancelled:
        return AppColors.peachLight;
      case BookingStatus.converted:
        return AppColors.statusAvailableBg;
    }
  }

  /// Hanya booking berstatus [BookingStatus.active] yang dapat berpindah status.
  bool canTransitionTo(BookingStatus nextStatus) {
    if (this != BookingStatus.active) {
      return false;
    }
    return nextStatus == BookingStatus.cancelled ||
        nextStatus == BookingStatus.expired ||
        nextStatus == BookingStatus.converted;
  }

  static BookingStatus fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'active':
        return BookingStatus.active;
      case 'expired':
        return BookingStatus.expired;
      case 'cancelled':
        return BookingStatus.cancelled;
      case 'converted':
        return BookingStatus.converted;
      default:
        throw FormatException('Status booking tidak valid: "$value".');
    }
  }
}

/// Sumber masuknya booking pelanggan (tanpa login pelanggan).
enum BookingSource {
  tiktokLive,
  whatsapp,
}

/// Ekstensi label dan parsing untuk [BookingSource].
extension BookingSourceX on BookingSource {
  String get label {
    switch (this) {
      case BookingSource.tiktokLive:
        return 'TikTok Live';
      case BookingSource.whatsapp:
        return 'WhatsApp';
    }
  }

  String get jsonValue => name;

  static BookingSource fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'tiktoklive':
      case 'tiktok_live':
      case 'tiktok live':
        return BookingSource.tiktokLive;
      case 'whatsapp':
        return BookingSource.whatsapp;
      default:
        throw FormatException('Sumber booking tidak valid: "$value".');
    }
  }
}

/// Model data Booking barang thrift untuk kanal TikTok Live / WhatsApp.
class Booking {
  final String id;
  final String bookingCode;
  final String productId;
  final String customerName;
  final String customerPhone;
  final BookingSource source;
  final DateTime bookingDate;
  final BookingStatus status;
  final String? notes;

  Booking({
    required this.id,
    required this.bookingCode,
    required this.productId,
    required this.customerName,
    required this.customerPhone,
    required this.source,
    required this.bookingDate,
    required this.status,
    this.notes,
  }) {
    validateFields(
      id: id,
      bookingCode: bookingCode,
      productId: productId,
      customerName: customerName,
      customerPhone: customerPhone,
    );
  }

  /// Validasi field wajib pada objek [Booking].
  static void validateFields({
    required String id,
    required String bookingCode,
    required String productId,
    required String customerName,
    required String customerPhone,
  }) {
    if (id.trim().isEmpty) {
      throw const FormatException('ID booking wajib diisi.');
    }
    if (bookingCode.trim().isEmpty) {
      throw const FormatException('Kode booking wajib diisi.');
    }
    if (productId.trim().isEmpty) {
      throw const FormatException('ID produk wajib diisi.');
    }
    if (customerName.trim().isEmpty) {
      throw const FormatException('Nama pelanggan wajib diisi.');
    }
    if (customerPhone.trim().isEmpty) {
      throw const FormatException('Nomor WhatsApp pelanggan wajib diisi.');
    }
  }

  factory Booking.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString();
    final bookingCode = (json['bookingCode'] ?? '').toString();
    final productId = (json['productId'] ?? '').toString();
    final customerName = (json['customerName'] ?? '').toString();
    final customerPhone = (json['customerPhone'] ?? '').toString();

    final rawDate = json['bookingDate']?.toString();
    if (rawDate == null || rawDate.trim().isEmpty) {
      throw const FormatException('Tanggal booking wajib diisi.');
    }
    final parsedDate = DateTime.tryParse(rawDate);
    if (parsedDate == null) {
      throw FormatException('Format tanggal booking tidak valid: "$rawDate".');
    }

    final rawNotes = json['notes']?.toString().trim();

    return Booking(
      id: id,
      bookingCode: bookingCode,
      productId: productId,
      customerName: customerName,
      customerPhone: customerPhone,
      source: BookingSourceX.fromString(json['source']?.toString()),
      bookingDate: parsedDate,
      status: BookingStatusX.fromString(json['status']?.toString()),
      notes: (rawNotes == null || rawNotes.isEmpty) ? null : rawNotes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'bookingCode': bookingCode,
      'productId': productId,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'source': source.jsonValue,
      'bookingDate': bookingDate.toIso8601String(),
      'status': status.jsonValue,
      'notes': notes,
    };
  }

  Booking copyWith({
    String? id,
    String? bookingCode,
    String? productId,
    String? customerName,
    String? customerPhone,
    BookingSource? source,
    DateTime? bookingDate,
    BookingStatus? status,
    String? notes,
    bool clearNotes = false,
  }) {
    return Booking(
      id: id ?? this.id,
      bookingCode: bookingCode ?? this.bookingCode,
      productId: productId ?? this.productId,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      source: source ?? this.source,
      bookingDate: bookingDate ?? this.bookingDate,
      status: status ?? this.status,
      notes: clearNotes ? null : (notes ?? this.notes),
    );
  }
}
