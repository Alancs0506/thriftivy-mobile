import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Status ketersediaan barang thrift unik (1 stok per produk).
enum ProductStatus { available, booked, sold }

/// Ekstensi label dan warna tema untuk [ProductStatus].
extension ProductStatusX on ProductStatus {
  String get label {
    switch (this) {
      case ProductStatus.available:
        return 'Available';
      case ProductStatus.booked:
        return 'Booked';
      case ProductStatus.sold:
        return 'Sold';
    }
  }

  Color get textColor {
    switch (this) {
      case ProductStatus.available:
        return AppColors.statusAvailable;
      case ProductStatus.booked:
        return AppColors.statusBooked;
      case ProductStatus.sold:
        return AppColors.statusSold;
    }
  }

  Color get backgroundColor {
    switch (this) {
      case ProductStatus.available:
        return AppColors.statusAvailableBg;
      case ProductStatus.booked:
        return AppColors.statusBookedBg;
      case ProductStatus.sold:
        return AppColors.statusSoldBg;
    }
  }

  static ProductStatus fromString(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    switch (normalized) {
      case 'booked':
        return ProductStatus.booked;
      case 'sold':
        return ProductStatus.sold;
      case 'available':
      default:
        return ProductStatus.available;
    }
  }
}

/// Struktur data referensi Brand produk thrift.
class Brand {
  final String id;
  final String name;

  const Brand({required this.id, required this.name});

  static const List<Brand> defaults = [
    Brand(id: 'brand-uniqlo', name: 'Uniqlo'),
    Brand(id: 'brand-dickies', name: 'Dickies'),
    Brand(id: 'brand-carhartt', name: 'Carhartt'),
    Brand(id: 'brand-lacoste', name: 'Lacoste'),
    Brand(id: 'brand-zara', name: 'Zara'),
    Brand(id: 'brand-fred-perry', name: 'Fred Perry'),
  ];
}

/// Struktur data referensi Kategori produk thrift.
class Category {
  final String id;
  final String name;

  const Category({required this.id, required this.name});

  static const List<Category> defaults = [
    Category(id: 'cat-baju', name: 'Baju'),
    Category(id: 'cat-celana', name: 'Celana'),
  ];
}

/// Model utama produk thrift pada Thriftivy.
class Product {
  final String id;
  final String productCode;
  final String productName;
  final String brand;
  final String category;
  final String size;
  final String color;
  final String condition;
  final String description;
  final int purchasePrice;
  final int sellingPrice;
  final String? imagePath;
  final ProductStatus status;
  final bool isArchived;
  final DateTime? archivedAt;
  final String? archivedBy;
  final DateTime createdAt;

  const Product({
    required this.id,
    required this.productCode,
    required this.productName,
    required this.brand,
    required this.category,
    required this.size,
    required this.color,
    required this.condition,
    required this.description,
    required this.purchasePrice,
    required this.sellingPrice,
    this.imagePath,
    required this.status,
    this.isArchived = false,
    this.archivedAt,
    this.archivedBy,
    required this.createdAt,
  });

  /// Selisih harga jual dan harga modal (hanya boleh ditampilkan untuk Owner).
  int get profitMargin => sellingPrice - purchasePrice;

  factory Product.fromJson(Map<String, dynamic> json) {
    final rawArchivedAt = json['archivedAt']?.toString();
    return Product(
      id: (json['id'] ?? '').toString(),
      productCode: (json['productCode'] ?? '').toString(),
      productName: (json['productName'] ?? '').toString(),
      brand: (json['brand'] ?? '').toString(),
      category: (json['category'] ?? '').toString(),
      size: (json['size'] ?? '').toString(),
      color: (json['color'] ?? '').toString(),
      condition: (json['condition'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      purchasePrice: (json['purchasePrice'] as num?)?.toInt() ?? 0,
      sellingPrice: (json['sellingPrice'] as num?)?.toInt() ?? 0,
      imagePath: json['imagePath'] as String?,
      status: ProductStatusX.fromString(json['status']?.toString()),
      isArchived: json['isArchived'] == true,
      archivedAt:
          (rawArchivedAt == null || rawArchivedAt.isEmpty)
          ? null
          : DateTime.tryParse(rawArchivedAt),
      archivedBy: json['archivedBy']?.toString(),
      createdAt:
          DateTime.tryParse(json['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'productCode': productCode,
      'productName': productName,
      'brand': brand,
      'category': category,
      'size': size,
      'color': color,
      'condition': condition,
      'description': description,
      'purchasePrice': purchasePrice,
      'sellingPrice': sellingPrice,
      'imagePath': imagePath,
      'status': status.label,
      'isArchived': isArchived,
      'archivedAt': archivedAt?.toIso8601String(),
      'archivedBy': archivedBy,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  Product copyWith({
    String? id,
    String? productCode,
    String? productName,
    String? brand,
    String? category,
    String? size,
    String? color,
    String? condition,
    String? description,
    int? purchasePrice,
    int? sellingPrice,
    String? imagePath,
    bool clearImagePath = false,
    ProductStatus? status,
    bool? isArchived,
    DateTime? archivedAt,
    String? archivedBy,
    bool clearArchivedMeta = false,
    DateTime? createdAt,
  }) {
    return Product(
      id: id ?? this.id,
      productCode: productCode ?? this.productCode,
      productName: productName ?? this.productName,
      brand: brand ?? this.brand,
      category: category ?? this.category,
      size: size ?? this.size,
      color: color ?? this.color,
      condition: condition ?? this.condition,
      description: description ?? this.description,
      purchasePrice: purchasePrice ?? this.purchasePrice,
      sellingPrice: sellingPrice ?? this.sellingPrice,
      imagePath: clearImagePath ? null : (imagePath ?? this.imagePath),
      status: status ?? this.status,
      isArchived: isArchived ?? this.isArchived,
      archivedAt: clearArchivedMeta ? null : (archivedAt ?? this.archivedAt),
      archivedBy: clearArchivedMeta ? null : (archivedBy ?? this.archivedBy),
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
