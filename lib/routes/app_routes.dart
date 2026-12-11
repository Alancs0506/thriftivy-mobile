import 'package:flutter/material.dart';
import '../models/user_role.dart';
import '../screens/dashboard_screen.dart';
import '../screens/login_screen.dart';
import '../services/auth_service.dart';

/// Pengaturan navigasi dan route terpusat untuk aplikasi Thriftivy.
class AppRoutes {
  AppRoutes._();

  static const String login = '/login';
  static const String dashboard = '/dashboard';

  static Route<dynamic> onGenerateRoute(
    RouteSettings settings, {
    required AuthService authService,
  }) {
    switch (settings.name) {
      case dashboard:
        final args = settings.arguments;
        final user = args is AuthUser ? args : authService.currentUser;
        if (user == null) {
          // Route guard: arahkan kembali ke Login bila belum terautentikasi.
          return MaterialPageRoute<void>(
            settings: const RouteSettings(name: login),
            builder: (_) => LoginScreen(authService: authService),
          );
        }
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => DashboardScreen(
            currentUser: user,
            authService: authService,
          ),
        );

      case login:
      default:
        return MaterialPageRoute<void>(
          settings: const RouteSettings(name: login),
          builder: (_) => LoginScreen(authService: authService),
        );
    }
  }
}
