/// Ringkasan laporan penjualan Owner-only.
///
/// Seluruh angka hanya berasal dari order yang sudah dibayar (`paid`) dan
/// selesai (`completed`). Order Unpaid/Cancelled tidak dihitung. Modal diambil
/// dari `product_costs` (Owner-only), bukan dari kolom harga di tabel products.
class SalesReport {
  final int orderCount;
  final int productsSold;
  final int totalRevenue;
  final int totalCost;
  final int totalProfit;
  final DateTime? dateFrom;
  final DateTime? dateTo;

  const SalesReport({
    this.orderCount = 0,
    this.productsSold = 0,
    this.totalRevenue = 0,
    this.totalCost = 0,
    this.totalProfit = 0,
    this.dateFrom,
    this.dateTo,
  });

  factory SalesReport.fromRpc(Map<String, dynamic> json) {
    DateTime? parseDate(dynamic value) {
      final text = value?.toString();
      if (text == null || text.isEmpty) return null;
      return DateTime.tryParse(text);
    }

    final revenue =
        (json['total_revenue'] as num?)?.toInt() ??
        (json['totalRevenue'] as num?)?.toInt() ??
        0;
    final cost =
        (json['total_cost'] as num?)?.toInt() ??
        (json['totalCost'] as num?)?.toInt() ??
        0;
    final profit =
        (json['total_profit'] as num?)?.toInt() ??
        (json['totalProfit'] as num?)?.toInt() ??
        (revenue - cost);
    final count =
        (json['order_count'] as num?)?.toInt() ??
        (json['orderCount'] as num?)?.toInt() ??
        0;

    return SalesReport(
      orderCount: count,
      // Satu order Thriftivy selalu berisi satu item produk (single-item).
      productsSold: count,
      totalRevenue: revenue,
      totalCost: cost,
      totalProfit: profit,
      dateFrom: parseDate(json['date_from'] ?? json['dateFrom']),
      dateTo: parseDate(json['date_to'] ?? json['dateTo']),
    );
  }
}

/// Baris ringkasan penjualan per Brand atau Kategori.
class SalesReportBreakdown {
  final String name;
  final int orderCount;
  final int revenue;
  final int cost;
  final int profit;

  const SalesReportBreakdown({
    required this.name,
    this.orderCount = 0,
    this.revenue = 0,
    this.cost = 0,
    this.profit = 0,
  });

  factory SalesReportBreakdown.fromRpc(
    Map<String, dynamic> json, {
    required String nameKey,
  }) {
    int asInt(List<String> keys) {
      for (final key in keys) {
        final value = json[key];
        if (value is num) return value.toInt();
      }
      return 0;
    }

    return SalesReportBreakdown(
      name: (json[nameKey] ?? '').toString().trim().isEmpty
          ? 'Tanpa $nameKey'
          : json[nameKey].toString(),
      orderCount: asInt(const ['order_count', 'orderCount']),
      revenue: asInt(const ['revenue', 'total_revenue']),
      cost: asInt(const ['cost', 'total_cost']),
      profit: asInt(const ['profit', 'total_profit']),
    );
  }
}
