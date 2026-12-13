import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

/// Status alur hidup Order (terpisah dari status pembayaran).
enum OrderStatus {
  pending,
  completed,
  cancelled,
}

/// Ekstensi label, warna, parsing, dan aturan transisi untuk [OrderStatus].
extension OrderStatusX on OrderStatus {
  String get label {
    switch (this) {
      case OrderStatus.pending:
        return 'Pending';
      case OrderStatus.completed:
        return 'Completed';
      case OrderStatus.cancelled:
        return 'Cancelled';
    }
  }

  String get jsonValue => name;

  Color get textColor {
    switch (this) {
      case OrderStatus.pending:
        return AppColors.statusBooked;
      case OrderStatus.completed:
        return AppColors.statusAvailable;
      case OrderStatus.cancelled:
        return const Color(0xFFC62828);
    }
  }

  Color get backgroundColor {
    switch (this) {
      case OrderStatus.pending:
        return AppColors.statusBookedBg;
      case OrderStatus.completed:
        return AppColors.statusAvailableBg;
      case OrderStatus.cancelled:
        return const Color(0xFFFDECEA);
    }
  }

  /// Hanya Order berstatus [OrderStatus.pending] yang dapat berpindah status.
  bool canTransitionTo(OrderStatus nextStatus) {
    if (this != OrderStatus.pending) {
      return false;
    }
    return nextStatus == OrderStatus.completed ||
        nextStatus == OrderStatus.cancelled;
  }

  static OrderStatus fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'pending':
        return OrderStatus.pending;
      case 'completed':
        return OrderStatus.completed;
      case 'cancelled':
        return OrderStatus.cancelled;
      default:
        throw FormatException('Status order tidak valid: "$value".');
    }
  }
}

/// Status pembayaran Order (terpisah dari status Order).
enum PaymentStatus {
  unpaid,
  paid,
}

/// Ekstensi label, warna, parsing, dan aturan transisi untuk [PaymentStatus].
extension PaymentStatusX on PaymentStatus {
  String get label {
    switch (this) {
      case PaymentStatus.unpaid:
        return 'Unpaid';
      case PaymentStatus.paid:
        return 'Paid';
    }
  }

  String get jsonValue => name;

  Color get textColor {
    switch (this) {
      case PaymentStatus.unpaid:
        return AppColors.statusBooked;
      case PaymentStatus.paid:
        return AppColors.statusAvailable;
    }
  }

  Color get backgroundColor {
    switch (this) {
      case PaymentStatus.unpaid:
        return AppColors.statusBookedBg;
      case PaymentStatus.paid:
        return AppColors.statusAvailableBg;
    }
  }

  /// Pembayaran hanya dapat bergerak dari Unpaid ke Paid.
  bool canTransitionTo(PaymentStatus nextStatus) {
    if (this != PaymentStatus.unpaid) {
      return false;
    }
    return nextStatus == PaymentStatus.paid;
  }

  static PaymentStatus fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'unpaid':
        return PaymentStatus.unpaid;
      case 'paid':
        return PaymentStatus.paid;
      default:
        throw FormatException('Status pembayaran tidak valid: "$value".');
    }
  }
}

/// Metode pembayaran yang dicatat pada Order.
enum PaymentMethod {
  cash,
  bankTransfer,
  eWallet,
}

/// Ekstensi label dan parsing untuk [PaymentMethod].
extension PaymentMethodX on PaymentMethod {
  String get label {
    switch (this) {
      case PaymentMethod.cash:
        return 'Tunai';
      case PaymentMethod.bankTransfer:
        return 'Transfer Bank';
      case PaymentMethod.eWallet:
        return 'E-Wallet';
    }
  }

  String get jsonValue => name;

  static PaymentMethod fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'cash':
      case 'tunai':
        return PaymentMethod.cash;
      case 'banktransfer':
      case 'bank_transfer':
      case 'transfer bank':
        return PaymentMethod.bankTransfer;
      case 'ewallet':
      case 'e_wallet':
      case 'e-wallet':
        return PaymentMethod.eWallet;
      default:
        throw FormatException('Metode pembayaran tidak valid: "$value".');
    }
  }
}

/// Model data Order hasil konversi Booking.
///
/// Catatan keamanan: model ini sengaja tidak menyimpan harga modal maupun
/// keuntungan sehingga Admin tidak dapat mengakses informasi keuangan Owner.
class Order {
  final String id;
  final String orderCode;
  final String bookingId;
  final String productId;
  final String customerName;
  final String customerPhone;
  final DateTime orderDate;
  final int totalAmount;
  final OrderStatus status;
  final PaymentStatus paymentStatus;
  final PaymentMethod? paymentMethod;
  final String? notes;

  Order({
    required this.id,
    required this.orderCode,
    required this.bookingId,
    required this.productId,
    required this.customerName,
    required this.customerPhone,
    required this.orderDate,
    required this.totalAmount,
    required this.status,
    required this.paymentStatus,
    this.paymentMethod,
    this.notes,
  }) {
    validateFields(
      id: id,
      orderCode: orderCode,
      bookingId: bookingId,
      productId: productId,
      customerName: customerName,
      customerPhone: customerPhone,
      totalAmount: totalAmount,
    );
  }

  /// Validasi field wajib pada objek [Order].
  static void validateFields({
    required String id,
    required String orderCode,
    required String bookingId,
    required String productId,
    required String customerName,
    required String customerPhone,
    required int totalAmount,
  }) {
    if (id.trim().isEmpty) {
      throw const FormatException('ID order wajib diisi.');
    }
    if (orderCode.trim().isEmpty) {
      throw const FormatException('Kode order wajib diisi.');
    }
    if (bookingId.trim().isEmpty) {
      throw const FormatException('ID booking wajib diisi.');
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
    if (totalAmount <= 0) {
      throw const FormatException('Total harga order harus lebih besar dari nol.');
    }
  }

  factory Order.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString();
    final orderCode = (json['orderCode'] ?? '').toString();
    final bookingId = (json['bookingId'] ?? '').toString();
    final productId = (json['productId'] ?? '').toString();
    final customerName = (json['customerName'] ?? '').toString();
    final customerPhone = (json['customerPhone'] ?? '').toString();
    final totalAmount = (json['totalAmount'] as num?)?.toInt() ?? 0;

    final rawDate = json['orderDate']?.toString();
    if (rawDate == null || rawDate.trim().isEmpty) {
      throw const FormatException('Tanggal order wajib diisi.');
    }
    final parsedDate = DateTime.tryParse(rawDate);
    if (parsedDate == null) {
      throw FormatException('Format tanggal order tidak valid: "$rawDate".');
    }

    final rawPaymentMethod = json['paymentMethod']?.toString().trim();
    final rawNotes = json['notes']?.toString().trim();

    return Order(
      id: id,
      orderCode: orderCode,
      bookingId: bookingId,
      productId: productId,
      customerName: customerName,
      customerPhone: customerPhone,
      orderDate: parsedDate,
      totalAmount: totalAmount,
      status: OrderStatusX.fromString(json['status']?.toString()),
      paymentStatus: PaymentStatusX.fromString(
        json['paymentStatus']?.toString(),
      ),
      paymentMethod: (rawPaymentMethod == null || rawPaymentMethod.isEmpty)
          ? null
          : PaymentMethodX.fromString(rawPaymentMethod),
      notes: (rawNotes == null || rawNotes.isEmpty) ? null : rawNotes,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'orderCode': orderCode,
      'bookingId': bookingId,
      'productId': productId,
      'customerName': customerName,
      'customerPhone': customerPhone,
      'orderDate': orderDate.toIso8601String(),
      'totalAmount': totalAmount,
      'status': status.jsonValue,
      'paymentStatus': paymentStatus.jsonValue,
      'paymentMethod': paymentMethod?.jsonValue,
      'notes': notes,
    };
  }

  Order copyWith({
    String? id,
    String? orderCode,
    String? bookingId,
    String? productId,
    String? customerName,
    String? customerPhone,
    DateTime? orderDate,
    int? totalAmount,
    OrderStatus? status,
    PaymentStatus? paymentStatus,
    PaymentMethod? paymentMethod,
    bool clearPaymentMethod = false,
    String? notes,
    bool clearNotes = false,
  }) {
    return Order(
      id: id ?? this.id,
      orderCode: orderCode ?? this.orderCode,
      bookingId: bookingId ?? this.bookingId,
      productId: productId ?? this.productId,
      customerName: customerName ?? this.customerName,
      customerPhone: customerPhone ?? this.customerPhone,
      orderDate: orderDate ?? this.orderDate,
      totalAmount: totalAmount ?? this.totalAmount,
      status: status ?? this.status,
      paymentStatus: paymentStatus ?? this.paymentStatus,
      paymentMethod: clearPaymentMethod
          ? null
          : (paymentMethod ?? this.paymentMethod),
      notes: clearNotes ? null : (notes ?? this.notes),
    );
  }
}
