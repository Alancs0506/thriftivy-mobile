import 'package:flutter/material.dart';
import '../models/user_role.dart';
import '../screens/booking_list_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/login_screen.dart';
import '../screens/order_list_screen.dart';
import '../screens/product_list_screen.dart';
import '../services/auth_service.dart';
import '../services/booking_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';

/// Pengaturan navigasi dan route terpusat untuk aplikasi Thriftivy.
class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String products = '/products';
  static const String bookings = '/bookings';
  static const String orders = '/orders';

  static Route<dynamic> onGenerateRoute(
    RouteSettings settings, {
    required AuthService authService,
    required ProductService productService,
    required BookingService bookingService,
    OrderService? orderService,
    Future<String?> Function()? onPickGalleryImage,
  }) {
    final resolvedOrderService =
        orderService ??
        LocalOrderService(
          bookingService: bookingService,
          productService: productService,
        );

    switch (settings.name) {
      case dashboard:
        final args = settings.arguments;
        final user = args is AuthUser ? args : authService.currentUser;
        if (user == null) {
          return _loginRoute(authService);
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => DashboardScreen(
            currentUser: user,
            authService: authService,
            productService: productService,
          ),
        );

      case products:
        final args = settings.arguments;
        final user = args is AuthUser ? args : authService.currentUser;
        // Route guard: halaman produk hanya boleh dibuka setelah login dan sesuai role.
        if (user == null) {
          return _loginRoute(authService);
        }
        if (!user.role.canAccess(AppMenuId.products)) {
          return MaterialPageRoute<void>(
            settings: const RouteSettings(name: dashboard),
            builder: (_) => DashboardScreen(
              currentUser: user,
              authService: authService,
              productService: productService,
            ),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => ProductListScreen(
            currentUser: user,
            authService: authService,
            productService: productService,
            onPickGalleryImage: onPickGalleryImage,
          ),
        );

      case bookings:
        final args = settings.arguments;
        final user = args is AuthUser ? args : authService.currentUser;
        // Route guard: halaman booking hanya boleh dibuka setelah login dan sesuai role.
        if (user == null) {
          return _loginRoute(authService);
        }
        if (!user.role.canAccess(AppMenuId.bookings)) {
          return MaterialPageRoute<void>(
            settings: const RouteSettings(name: dashboard),
            builder: (_) => DashboardScreen(
              currentUser: user,
              authService: authService,
              productService: productService,
            ),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => BookingListScreen(
            currentUser: user,
            authService: authService,
            bookingService: bookingService,
            productService: productService,
            orderService: resolvedOrderService,
          ),
        );

      case orders:
        final args = settings.arguments;
        final user = args is AuthUser ? args : authService.currentUser;
        // Route guard: halaman order hanya boleh dibuka setelah login dan sesuai role.
        if (user == null) {
          return _loginRoute(authService);
        }
        if (!user.role.canAccess(AppMenuId.orders)) {
          return MaterialPageRoute<void>(
            settings: const RouteSettings(name: dashboard),
            builder: (_) => DashboardScreen(
              currentUser: user,
              authService: authService,
              productService: productService,
            ),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => OrderListScreen(
            currentUser: user,
            authService: authService,
            orderService: resolvedOrderService,
            productService: productService,
          ),
        );

      case login:
      default:
        return _loginRoute(authService);
    }
  }

  static MaterialPageRoute<void> _loginRoute(AuthService authService) {
    return MaterialPageRoute<void>(
      settings: const RouteSettings(name: login),
      builder: (_) => LoginScreen(authService: authService),
    );
  }
}
