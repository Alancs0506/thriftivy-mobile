/// Profil toko Thriftivy (satu baris, id selalu 1 pada tabel `store_profile`).
///
/// `logoPath` menyimpan object key di Supabase Storage (bucket `store-assets`)
/// atau path lokal sementara pada mode simulasi. Bukan data Base64.
class StoreProfile {
  final int id;
  final String storeName;
  final String? tagline;
  final String? description;
  final String? address;
  final String? whatsappNumber;
  final String? instagramUsername;
  final String? tiktokUsername;
  final String? logoPath;
  final DateTime? updatedAt;

  const StoreProfile({
    this.id = 1,
    required this.storeName,
    this.tagline,
    this.description,
    this.address,
    this.whatsappNumber,
    this.instagramUsername,
    this.tiktokUsername,
    this.logoPath,
    this.updatedAt,
  });

  factory StoreProfile.defaults() => const StoreProfile(storeName: 'Thriftivy');

  factory StoreProfile.fromJson(Map<String, dynamic> json) {
    final rawDate =
        json['updatedAt']?.toString() ?? json['createdAt']?.toString();
    final rawId = json['id'];
    return StoreProfile(
      id: rawId is num ? rawId.toInt() : int.tryParse('${rawId ?? 1}') ?? 1,
      storeName: (json['storeName'] ?? 'Thriftivy').toString(),
      tagline: _nullable(json['tagline']),
      description: _nullable(json['description']),
      address: _nullable(json['address']),
      whatsappNumber: _nullable(json['whatsappNumber']),
      instagramUsername: _nullable(json['instagramUsername']),
      tiktokUsername: _nullable(json['tiktokUsername']),
      logoPath: _nullable(json['logoPath']),
      updatedAt: rawDate == null || rawDate.isEmpty
          ? null
          : DateTime.tryParse(rawDate),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'storeName': storeName,
      'tagline': tagline,
      'description': description,
      'address': address,
      'whatsappNumber': whatsappNumber,
      'instagramUsername': instagramUsername,
      'tiktokUsername': tiktokUsername,
      'logoPath': logoPath,
      'updatedAt': updatedAt?.toIso8601String(),
    };
  }

  StoreProfile copyWith({
    int? id,
    String? storeName,
    String? tagline,
    String? description,
    String? address,
    String? whatsappNumber,
    String? instagramUsername,
    String? tiktokUsername,
    String? logoPath,
    bool clearLogoPath = false,
    DateTime? updatedAt,
  }) {
    return StoreProfile(
      id: id ?? this.id,
      storeName: storeName ?? this.storeName,
      tagline: tagline ?? this.tagline,
      description: description ?? this.description,
      address: address ?? this.address,
      whatsappNumber: whatsappNumber ?? this.whatsappNumber,
      instagramUsername: instagramUsername ?? this.instagramUsername,
      tiktokUsername: tiktokUsername ?? this.tiktokUsername,
      logoPath: clearLogoPath ? null : (logoPath ?? this.logoPath),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  static String? _nullable(dynamic value) {
    final text = value?.toString().trim();
    return (text == null || text.isEmpty) ? null : text;
  }
}
