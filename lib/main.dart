import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'config/supabase_config.dart';
import 'models/booking.dart';
import 'models/order.dart';
import 'routes/app_routes.dart';
import 'services/admin_service.dart';
import 'services/auth_service.dart';
import 'services/booking_service.dart';
import 'services/customer_service.dart';
import 'services/order_service.dart';
import 'services/product_service.dart';
import 'services/report_service.dart';
import 'services/store_profile_service.dart';
import 'services/supabase/supabase_admin_service.dart';
import 'services/supabase/supabase_auth_service.dart';
import 'services/supabase/supabase_booking_service.dart';
import 'services/supabase/supabase_customer_service.dart';
import 'services/supabase/supabase_order_service.dart';
import 'services/supabase/supabase_product_service.dart';
import 'services/supabase/supabase_report_service.dart';
import 'services/supabase/supabase_store_profile_service.dart';
import 'theme/app_theme.dart';
import 'utils/app_constants.dart';

void _attachLocalRelationChecker(
  ProductService productService,
  BookingService bookingService,
  OrderService orderService,
) {
  if (productService is! LocalProductService) return;
  productService.attachRelationChecker((productId) async {
    final results = await Future.wait([
      bookingService.getBookings(),
      orderService.getOrders(),
    ]);
    final bookings = (results[0] as List<Booking>).where(
      (b) => b.productId == productId,
    );
    final orders = (results[1] as List<Order>).where(
      (o) => o.productId == productId,
    );

    final hasPaidOrder = orders.any(
      (o) =>
          o.status == OrderStatus.completed &&
          o.paymentStatus == PaymentStatus.paid,
    );
    return ProductTransactionRelations(
      hasBookings: bookings.isNotEmpty,
      hasActiveBooking: bookings.any((b) => b.status == BookingStatus.active),
      hasOrders: orders.isNotEmpty,
      hasPendingOrder: orders.any(
        (o) =>
            o.status == OrderStatus.pending &&
            o.paymentStatus == PaymentStatus.unpaid,
      ),
      hasPaidOrder: hasPaidOrder,
      hasPayments: hasPaidOrder,
    );
  });
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  AuthService authService = MockAuthService();
  ProductService productService = LocalProductService();
  BookingService bookingService = LocalBookingService(
    productService: productService,
  );
  OrderService orderService = LocalOrderService(
    bookingService: bookingService,
    productService: productService,
  );
  CustomerService customerService = LocalCustomerService(
    bookingService: bookingService,
    orderService: orderService,
  );
  ReportService reportService = LocalReportService(
    orderService: orderService,
    productService: productService,
  );
  AdminService adminService = LocalAdminService();
  StoreProfileService storeProfileService = LocalStoreProfileService();

  if (SupabaseConfig.isConfigured) {
    try {
      await Supabase.initialize(
        url: SupabaseConfig.url,
        publishableKey: SupabaseConfig.anonKey,
      );
      final client = Supabase.instance.client;

      final supabaseAuth = SupabaseAuthService(client);
      await supabaseAuth.loadCurrentUser();

      authService = supabaseAuth;
      productService = SupabaseProductService(client);
      bookingService = SupabaseBookingService(client);
      orderService = SupabaseOrderService(client);
      customerService = SupabaseCustomerService(client);
      reportService = SupabaseReportService(client);
      adminService = SupabaseAdminService(client);
      storeProfileService = SupabaseStoreProfileService(client);
    } catch (e) {
      // Jika inisialisasi/koneksi awal gagal, kembali ke layanan lokal agar
      // aplikasi tetap berjalan. Tidak ada kredensial yang dikarang.
      debugPrint('Supabase tidak tersedia, memakai layanan lokal: $e');
      authService = MockAuthService();
      productService = LocalProductService();
      bookingService = LocalBookingService(productService: productService);
      orderService = LocalOrderService(
        bookingService: bookingService,
        productService: productService,
      );
      customerService = LocalCustomerService(
        bookingService: bookingService,
        orderService: orderService,
      );
      reportService = LocalReportService(
        orderService: orderService,
        productService: productService,
      );
      adminService = LocalAdminService();
      storeProfileService = LocalStoreProfileService();
    }
  }

  runApp(
    ThriftivyApp(
      authService: authService,
      productService: productService,
      bookingService: bookingService,
      orderService: orderService,
      customerService: customerService,
      reportService: reportService,
      adminService: adminService,
      storeProfileService: storeProfileService,
    ),
  );
}

/// Root widget aplikasi mobile Thriftivy.
class ThriftivyApp extends StatelessWidget {
  final AuthService _authService;
  final ProductService _productService;
  final BookingService _bookingService;
  final OrderService _orderService;
  final CustomerService _customerService;
  final ReportService _reportService;
  final AdminService _adminService;
  final StoreProfileService _storeProfileService;
  final Future<String?> Function()? onPickGalleryImage;

  factory ThriftivyApp({
    Key? key,
    AuthService? authService,
    ProductService? productService,
    BookingService? bookingService,
    OrderService? orderService,
    CustomerService? customerService,
    ReportService? reportService,
    AdminService? adminService,
    StoreProfileService? storeProfileService,
    Future<String?> Function()? onPickGalleryImage,
  }) {
    final resolvedAuth = authService ?? MockAuthService();
    final resolvedProducts = productService ?? LocalProductService();
    final resolvedBookings =
        bookingService ?? LocalBookingService(productService: resolvedProducts);
    final resolvedOrders =
        orderService ??
        LocalOrderService(
          bookingService: resolvedBookings,
          productService: resolvedProducts,
        );
    final resolvedCustomers =
        customerService ??
        LocalCustomerService(
          bookingService: resolvedBookings,
          orderService: resolvedOrders,
        );
    final resolvedReports =
        reportService ??
        LocalReportService(
          orderService: resolvedOrders,
          productService: resolvedProducts,
        );
    final resolvedAdmins = adminService ?? LocalAdminService();
    final resolvedStoreProfile =
        storeProfileService ?? LocalStoreProfileService();

    _attachLocalRelationChecker(
      resolvedProducts,
      resolvedBookings,
      resolvedOrders,
    );

    return ThriftivyApp._internal(
      resolvedAuth,
      resolvedProducts,
      resolvedBookings,
      resolvedOrders,
      resolvedCustomers,
      resolvedReports,
      resolvedAdmins,
      resolvedStoreProfile,
      key: key,
      onPickGalleryImage: onPickGalleryImage,
    );
  }

  const ThriftivyApp._internal(
    this._authService,
    this._productService,
    this._bookingService,
    this._orderService,
    this._customerService,
    this._reportService,
    this._adminService,
    this._storeProfileService, {
    super.key,
    this.onPickGalleryImage,
  });

  /// Layanan booking bersama untuk tahap integrasi UI berikutnya.
  BookingService get bookingService => _bookingService;

  /// Layanan order bersama untuk halaman Order Management.
  OrderService get orderService => _orderService;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: AppRoutes.login,
      onGenerateRoute: (settings) => AppRoutes.onGenerateRoute(
        settings,
        authService: _authService,
        productService: _productService,
        bookingService: _bookingService,
        orderService: _orderService,
        customerService: _customerService,
        reportService: _reportService,
        adminService: _adminService,
        storeProfileService: _storeProfileService,
        onPickGalleryImage: onPickGalleryImage,
      ),
    );
  }
}
