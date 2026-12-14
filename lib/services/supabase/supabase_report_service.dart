import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../../models/sales_report.dart';
import '../../models/user_role.dart';
import '../report_service.dart';

/// Implementasi [ReportService] memakai RPC Owner-only:
/// - `report_sales`
/// - `report_brand_sales`
/// - `report_category_sales`
///
/// Fungsi database menolak Admin dengan error `42501`; pemeriksaan peran di
/// klien dilakukan sebagai lapisan tambahan, bukan satu-satunya pengaman.
class SupabaseReportService implements ReportService {
  SupabaseReportService(this._client);

  final sb.SupabaseClient _client;

  @override
  bool get isLocalStorage => false;

  void _ensureOwner(UserRole actorRole) {
    if (!actorRole.canViewProfit || !actorRole.canViewPurchasePrice) {
      throw const ReportException(
        'Akses ditolak: laporan penjualan dan keuntungan hanya tersedia untuk Owner.',
      );
    }
  }

  Map<String, dynamic> _dateParams(DateTime? from, DateTime? to) {
    return {
      'p_date_from': from?.toUtc().toIso8601String(),
      'p_date_to': to?.toUtc().toIso8601String(),
    };
  }

  @override
  Future<SalesReport> getSalesReport({
    DateTime? from,
    DateTime? to,
    required UserRole actorRole,
  }) async {
    _ensureOwner(actorRole);
    try {
      final result = await _client.rpc(
        'report_sales',
        params: _dateParams(from, to),
      );
      return SalesReport.fromRpc(Map<String, dynamic>.from(result as Map));
    } on sb.PostgrestException catch (e) {
      throw ReportException(e.message);
    }
  }

  @override
  Future<List<SalesReportBreakdown>> getBrandSales({
    DateTime? from,
    DateTime? to,
    required UserRole actorRole,
  }) async {
    _ensureOwner(actorRole);
    try {
      final result = await _client.rpc(
        'report_brand_sales',
        params: _dateParams(from, to),
      );
      return _mapBreakdownList(result, nameKey: 'brand');
    } on sb.PostgrestException catch (e) {
      throw ReportException(e.message);
    }
  }

  @override
  Future<List<SalesReportBreakdown>> getCategorySales({
    DateTime? from,
    DateTime? to,
    required UserRole actorRole,
  }) async {
    _ensureOwner(actorRole);
    try {
      final result = await _client.rpc(
        'report_category_sales',
        params: _dateParams(from, to),
      );
      return _mapBreakdownList(result, nameKey: 'category');
    } on sb.PostgrestException catch (e) {
      throw ReportException(e.message);
    }
  }

  List<SalesReportBreakdown> _mapBreakdownList(
    dynamic result, {
    required String nameKey,
  }) {
    if (result is! List) return const [];
    return result
        .map(
          (raw) => SalesReportBreakdown.fromRpc(
            Map<String, dynamic>.from(raw as Map),
            nameKey: nameKey,
          ),
        )
        .toList();
  }
}
