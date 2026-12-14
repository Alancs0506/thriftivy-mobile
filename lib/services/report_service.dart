import '../models/order.dart';
import '../models/product.dart';
import '../models/sales_report.dart';
import '../models/user_role.dart';
import 'order_service.dart';
import 'product_service.dart';

/// Exception khusus untuk laporan penjualan.
class ReportException implements Exception {
  final String message;

  const ReportException(this.message);

  @override
  String toString() => message;
}

/// Kontrak layanan Laporan Penjualan. Seluruh metode menolak peran Admin;
/// pada backend Supabase penolakan juga ditegakkan oleh RPC (RLS/SECURITY DEFINER).
abstract class ReportService {
  bool get isLocalStorage;

  Future<SalesReport> getSalesReport({
    DateTime? from,
    DateTime? to,
    required UserRole actorRole,
  });

  Future<List<SalesReportBreakdown>> getBrandSales({
    DateTime? from,
    DateTime? to,
    required UserRole actorRole,
  });

  Future<List<SalesReportBreakdown>> getCategorySales({
    DateTime? from,
    DateTime? to,
    required UserRole actorRole,
  });
}

bool _isPaidCompleted(Order order) =>
    order.paymentStatus == PaymentStatus.paid &&
    order.status == OrderStatus.completed;

bool _withinRange(DateTime date, DateTime? from, DateTime? to) {
  if (from != null && date.isBefore(from)) return false;
  if (to != null && date.isAfter(to)) return false;
  return true;
}

/// Implementasi lokal [ReportService] yang menghitung laporan dari order dan
/// produk lokal. Hanya order Paid + Completed yang dihitung; modal diambil dari
/// `Product.purchasePrice` lokal (setara `product_costs`, Owner-only).
class LocalReportService implements ReportService {
  LocalReportService({
    required this.orderService,
    required this.productService,
    this.simulatedDelay = const Duration(milliseconds: 200),
  });

  final OrderService orderService;
  final ProductService productService;
  final Duration simulatedDelay;

  @override
  bool get isLocalStorage => true;

  Future<void> _applyDelay() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
  }

  void _ensureOwner(UserRole actorRole) {
    if (!actorRole.canViewProfit || !actorRole.canViewPurchasePrice) {
      throw const ReportException(
        'Akses ditolak: laporan penjualan dan keuntungan hanya tersedia untuk Owner.',
      );
    }
  }

  Future<_ReportData> _loadData({
    DateTime? from,
    DateTime? to,
    required UserRole actorRole,
  }) async {
    _ensureOwner(actorRole);
    await _applyDelay();

    final results = await Future.wait([
      orderService.getOrders(),
      productService.getProducts(),
    ]);
    final orders = results[0] as List<Order>;
    final products = results[1] as List<Product>;
    final productsById = {for (final p in products) p.id: p};

    final paidOrders = orders
        .where(
          (o) => _isPaidCompleted(o) && _withinRange(o.orderDate, from, to),
        )
        .toList();

    var revenue = 0;
    var cost = 0;
    for (final order in paidOrders) {
      revenue += order.totalAmount;
      final product = productsById[order.productId];
      cost += product?.purchasePrice ?? 0;
    }

    return _ReportData(
      paidOrders: paidOrders,
      productsById: productsById,
      report: SalesReport(
        orderCount: paidOrders.length,
        productsSold: paidOrders.length,
        totalRevenue: revenue,
        totalCost: cost,
        totalProfit: revenue - cost,
        dateFrom: from,
        dateTo: to,
      ),
    );
  }

  @override
  Future<SalesReport> getSalesReport({
    DateTime? from,
    DateTime? to,
    required UserRole actorRole,
  }) async {
    final data = await _loadData(from: from, to: to, actorRole: actorRole);
    return data.report;
  }

  @override
  Future<List<SalesReportBreakdown>> getBrandSales({
    DateTime? from,
    DateTime? to,
    required UserRole actorRole,
  }) async {
    final data = await _loadData(from: from, to: to, actorRole: actorRole);
    return _group(
      paidOrders: data.paidOrders,
      productsById: data.productsById,
      selector: (product) {
        final brand = product?.brand.trim() ?? '';
        return brand.isEmpty ? 'Tanpa Brand' : brand;
      },
    );
  }

  @override
  Future<List<SalesReportBreakdown>> getCategorySales({
    DateTime? from,
    DateTime? to,
    required UserRole actorRole,
  }) async {
    final data = await _loadData(from: from, to: to, actorRole: actorRole);
    return _group(
      paidOrders: data.paidOrders,
      productsById: data.productsById,
      selector: (product) {
        final category = product?.category.trim() ?? '';
        return category.isEmpty ? 'Tanpa Kategori' : category;
      },
    );
  }

  List<SalesReportBreakdown> _group({
    required List<Order> paidOrders,
    required Map<String, Product> productsById,
    required String Function(Product? product) selector,
  }) {
    final accum = <String, _BreakdownAccumulator>{};

    for (final order in paidOrders) {
      final product = productsById[order.productId];
      final key = selector(product);
      final item = accum.putIfAbsent(
        key,
        () => _BreakdownAccumulator(name: key),
      );
      item.orderCount += 1;
      item.revenue += order.totalAmount;
      item.cost += product?.purchasePrice ?? 0;
    }

    final result = accum.values
        .map(
          (a) => SalesReportBreakdown(
            name: a.name,
            orderCount: a.orderCount,
            revenue: a.revenue,
            cost: a.cost,
            profit: a.revenue - a.cost,
          ),
        )
        .toList();

    result.sort((a, b) => b.revenue.compareTo(a.revenue));
    return result;
  }
}

class _ReportData {
  final List<Order> paidOrders;
  final Map<String, Product> productsById;
  final SalesReport report;

  const _ReportData({
    required this.paidOrders,
    required this.productsById,
    required this.report,
  });
}

class _BreakdownAccumulator {
  final String name;
  int orderCount = 0;
  int revenue = 0;
  int cost = 0;

  _BreakdownAccumulator({required this.name});
}
