import 'package:flutter/material.dart';
import 'routes/app_routes.dart';
import 'services/auth_service.dart';
import 'theme/app_theme.dart';
import 'utils/app_constants.dart';

void main() {
  runApp(ThriftivyApp());
}

/// Root widget aplikasi mobile Thriftivy.
class ThriftivyApp extends StatelessWidget {
  final AuthService _authService;

  ThriftivyApp({
    super.key,
    AuthService? authService,
  }) : _authService = authService ?? MockAuthService();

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
      ),
    );
  }
}
