import 'package:flutter/material.dart';
import 'routes/app_routes.dart';
import 'services/auth_service.dart';
import 'services/booking_service.dart';
import 'services/order_service.dart';
import 'services/product_service.dart';
import 'theme/app_theme.dart';
import 'utils/app_constants.dart';

void main() {
  runApp(ThriftivyApp());
}

/// Root widget aplikasi mobile Thriftivy.
class ThriftivyApp extends StatelessWidget {
  final AuthService _authService;
  final ProductService _productService;
  final BookingService _bookingService;
  final OrderService _orderService;
  final Future<String?> Function()? onPickGalleryImage;

  factory ThriftivyApp({
    Key? key,
    AuthService? authService,
    ProductService? productService,
    BookingService? bookingService,
    OrderService? orderService,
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
    return ThriftivyApp._internal(
      resolvedAuth,
      resolvedProducts,
      resolvedBookings,
      resolvedOrders,
      key: key,
      onPickGalleryImage: onPickGalleryImage,
    );
  }

  const ThriftivyApp._internal(
    this._authService,
    this._productService,
    this._bookingService,
    this._orderService, {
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
        onPickGalleryImage: onPickGalleryImage,
      ),
    );
  }
}
