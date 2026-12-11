import 'package:flutter/material.dart';
import 'screens/dashboard_screen.dart';
import 'theme/app_theme.dart';
import 'utils/app_constants.dart';

void main() {
  runApp(const ThriftivyApp());
}

/// Root widget aplikasi mobile Thriftivy.
class ThriftivyApp extends StatelessWidget {
  const ThriftivyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: const DashboardScreen(),
    );
  }
}
