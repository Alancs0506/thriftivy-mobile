/// Model data Pelanggan Thriftivy.
///
/// Pelanggan tidak login ke aplikasi; data ini dapat berasal dari tabel
/// `customers` maupun diturunkan dari snapshot nama/nomor pada booking/order.
/// `customer_id` pada booking/order bersifat nullable dan nomor WhatsApp
/// menjadi kunci penghubung yang andal karena selalu tersimpan sebagai snapshot.
class Customer {
  final String id;
  final String name;
  final String whatsappNumber;
  final String? tiktokUsername;
  final String? addressNote;
  final bool isActive;
  final DateTime? createdAt;

  const Customer({
    required this.id,
    required this.name,
    required this.whatsappNumber,
    this.tiktokUsername,
    this.addressNote,
    this.isActive = true,
    this.createdAt,
  });

  /// ID sintetis untuk pelanggan yang diturunkan dari transaksi tetapi belum
  /// memiliki baris di tabel `customers`. Tidak pernah dikirim sebagai uuid ke DB.
  bool get isDerivedFromTransactions => id.startsWith('phone:');

  factory Customer.fromJson(Map<String, dynamic> json) {
    final rawDate = json['createdAt']?.toString();
    return Customer(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      whatsappNumber: (json['whatsappNumber'] ?? '').toString(),
      tiktokUsername: _nullableString(json['tiktokUsername']),
      addressNote: _nullableString(json['addressNote']),
      isActive: json['isActive'] == null ? true : json['isActive'] == true,
      createdAt: rawDate == null || rawDate.isEmpty
          ? null
          : DateTime.tryParse(rawDate),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'whatsappNumber': whatsappNumber,
      'tiktokUsername': tiktokUsername,
      'addressNote': addressNote,
      'isActive': isActive,
      'createdAt': createdAt?.toIso8601String(),
    };
  }

  Customer copyWith({
    String? id,
    String? name,
    String? whatsappNumber,
    String? tiktokUsername,
    String? addressNote,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return Customer(
      id: id ?? this.id,
      name: name ?? this.name,
      whatsappNumber: whatsappNumber ?? this.whatsappNumber,
      tiktokUsername: tiktokUsername ?? this.tiktokUsername,
      addressNote: addressNote ?? this.addressNote,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  static String? _nullableString(dynamic value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }
}

/// Agregat statistik transaksi untuk satu pelanggan pada daftar pelanggan.
class CustomerWithStats {
  final Customer customer;
  final int bookingCount;
  final int orderCount;
  final int paidOrderCount;
  final int totalSpent;
  final DateTime? lastActivityAt;

  const CustomerWithStats({
    required this.customer,
    this.bookingCount = 0,
    this.orderCount = 0,
    this.paidOrderCount = 0,
    this.totalSpent = 0,
    this.lastActivityAt,
  });
}
