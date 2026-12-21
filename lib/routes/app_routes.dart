import 'package:flutter/material.dart';

import '../models/user_role.dart';
import '../screens/admin_management_screen.dart';
import '../screens/booking_list_screen.dart';
import '../screens/customer_list_screen.dart';
import '../screens/dashboard_screen.dart';
import '../screens/login_screen.dart';
import '../screens/order_list_screen.dart';
import '../screens/product_list_screen.dart';
import '../screens/sales_report_screen.dart';
import '../screens/store_profile_screen.dart';
import '../services/admin_service.dart';
import '../services/auth_service.dart';
import '../services/booking_service.dart';
import '../services/customer_service.dart';
import '../services/order_service.dart';
import '../services/product_service.dart';
import '../services/report_service.dart';
import '../services/store_profile_service.dart';

/// Pengaturan navigasi dan route terpusat untuk aplikasi Thriftivy.
class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String dashboard = '/dashboard';
  static const String products = '/products';
  static const String bookings = '/bookings';
  static const String orders = '/orders';
  static const String customers = '/customers';
  static const String salesReports = '/sales-reports';
  static const String adminManagement = '/admin-management';
  static const String storeSettings = '/store-profile';

  /// Memetakan [AppMenuId] ke nama route. Mengembalikan null jika tidak ada.
  static String? routeForMenu(AppMenuId id) {
    switch (id) {
      case AppMenuId.dashboard:
        return dashboard;
      case AppMenuId.products:
        return products;
      case AppMenuId.bookings:
        return bookings;
      case AppMenuId.orders:
        return orders;
      case AppMenuId.customers:
        return customers;
      case AppMenuId.salesReports:
        return salesReports;
      case AppMenuId.adminManagement:
        return adminManagement;
      case AppMenuId.storeSettings:
        return storeSettings;
    }
  }

  static Route<dynamic> onGenerateRoute(
    RouteSettings settings, {
    required AuthService authService,
    required ProductService productService,
    required BookingService bookingService,
    OrderService? orderService,
    CustomerService? customerService,
    ReportService? reportService,
    AdminService? adminService,
    StoreProfileService? storeProfileService,
    Future<String?> Function()? onPickGalleryImage,
  }) {
    final resolvedOrderService =
        orderService ??
        LocalOrderService(
          bookingService: bookingService,
          productService: productService,
        );

    final resolvedCustomerService =
        customerService ??
        LocalCustomerService(
          bookingService: bookingService,
          orderService: resolvedOrderService,
        );

    final resolvedReportService =
        reportService ??
        LocalReportService(
          orderService: resolvedOrderService,
          productService: productService,
        );

    final resolvedAdminService = adminService ?? LocalAdminService();

    final resolvedStoreProfileService =
        storeProfileService ?? LocalStoreProfileService();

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
            bookingService: bookingService,
            orderService: resolvedOrderService,
            customerService: resolvedCustomerService,
            reportService: resolvedReportService,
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

      case customers:
        {
          final args = settings.arguments;
          final user = args is AuthUser ? args : authService.currentUser;
          if (user == null) {
            return _loginRoute(authService);
          }
          if (!user.role.canAccess(AppMenuId.customers)) {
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
            builder: (_) => CustomerListScreen(
              currentUser: user,
              authService: authService,
              customerService: resolvedCustomerService,
            ),
          );
        }

      case salesReports:
        {
          final args = settings.arguments;
          final user = args is AuthUser ? args : authService.currentUser;
          if (user == null) {
            return _loginRoute(authService);
          }
          // Guard: laporan & keuntungan hanya Owner. Admin dialihkan ke dashboard.
          if (!user.role.canAccess(AppMenuId.salesReports)) {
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
            builder: (_) => SalesReportScreen(
              currentUser: user,
              authService: authService,
              reportService: resolvedReportService,
              orderService: resolvedOrderService,
              productService: productService,
            ),
          );
        }

      case adminManagement:
        {
          final args = settings.arguments;
          final user = args is AuthUser ? args : authService.currentUser;
          if (user == null) {
            return _loginRoute(authService);
          }
          // Guard: manajemen admin hanya Owner.
          if (!user.role.canAccess(AppMenuId.adminManagement)) {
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
            builder: (_) => AdminManagementScreen(
              currentUser: user,
              authService: authService,
              adminService: resolvedAdminService,
            ),
          );
        }

      case storeSettings:
        {
          final args = settings.arguments;
          final user = args is AuthUser ? args : authService.currentUser;
          if (user == null) {
            return _loginRoute(authService);
          }
          // Halaman Profil Toko dapat dilihat Owner & Admin. Perubahan data
          // (write) dibatasi Owner di service + RLS; guard ini hanya pengaman
          // bila ada role yang tidak diberi akses lihat ke menu ini.
          if (!user.role.canAccess(AppMenuId.storeSettings)) {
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
            builder: (_) => StoreProfileScreen(
              currentUser: user,
              authService: authService,
              storeProfileService: resolvedStoreProfileService,
              onPickGalleryImage: onPickGalleryImage,
            ),
          );
        }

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
