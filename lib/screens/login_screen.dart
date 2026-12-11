import 'package:flutter/material.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../widgets/thriftivy_logo.dart';

/// Halaman Login internal Thriftivy untuk Owner dan Admin.
/// Saat ini menggunakan [AuthService] simulasi lokal sebelum REST API tersedia.
class LoginScreen extends StatefulWidget {
  final AuthService authService;

  const LoginScreen({
    super.key,
    required this.authService,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _errorMessage;

  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';
    if (email.isEmpty) {
      return 'Email tidak boleh kosong.';
    }
    if (!_emailRegex.hasMatch(email)) {
      return 'Format email tidak valid.';
    }
    return null;
  }

  String? _validatePassword(String? value) {
    final password = value ?? '';
    if (password.trim().isEmpty) {
      return 'Password tidak boleh kosong.';
    }
    if (password.trim().length < 6) {
      return 'Password minimal 6 karakter.';
    }
    return null;
  }

  void _fillSimulationEmail(String email) {
    if (_isLoading) return;
    setState(() {
      _emailController.text = email;
      _errorMessage = null;
    });
  }

  Future<void> _handleLogin() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
    });

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      final user = await widget.authService.login(
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(
        AppRoutes.dashboard,
        arguments: user,
      );
    } on AuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Terjadi kesalahan saat memproses login.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 600;
            final horizontalPadding = isWide
                ? AppConstants.pagePaddingTablet
                : AppConstants.pagePaddingMobile;

            return Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(
                  horizontal: horizontalPadding,
                  vertical: 24,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildBrandHeader(),
                      const SizedBox(height: 20),
                      _buildLoginCard(),
                      if (widget.authService.isSimulationMode) ...[
                        const SizedBox(height: 16),
                        _buildSimulationInfoCard(),
                      ],
                      const SizedBox(height: 16),
                      const Text(
                        'Akses khusus tim internal (Owner & Admin). Pelanggan tidak memerlukan login.',
                        textAlign: TextAlign.center,
                        style: AppStyles.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBrandHeader() {
    return Column(
      children: [
        const ThriftivyLogo(size: 72),
        const SizedBox(height: 14),
        const Text(
          AppConstants.appName,
          style: AppStyles.headlineLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        const Text(
          AppConstants.appTagline,
          style: AppStyles.bodySmall,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: AppColors.peachLight,
            borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
            border: Border.all(color: AppColors.peach),
          ),
          child: Text(
            AppConstants.partnerName,
            style: AppStyles.labelBadge.copyWith(
              color: AppColors.coralRedDark,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLoginCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: AppStyles.cardDecoration(),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Masuk ke Akun Internal',
              style: AppStyles.titleLarge,
            ),
            const SizedBox(height: 4),
            const Text(
              'Gunakan akun Owner atau Admin untuk mengelola operasional Thriftivy.',
              style: AppStyles.bodySmall,
            ),
            const SizedBox(height: 18),
            if (_errorMessage != null) ...[
              _buildErrorBanner(_errorMessage!),
              const SizedBox(height: 14),
            ],
            TextFormField(
              key: const Key('login_email_field'),
              controller: _emailController,
              enabled: !_isLoading,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autocorrect: false,
              validator: _validateEmail,
              decoration: AppStyles.inputDecoration(
                label: 'Email',
                hint: 'contoh: owner@thriftivy.local',
                prefixIcon: const Icon(
                  Icons.email_outlined,
                  color: AppColors.brownMuted,
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextFormField(
              key: const Key('login_password_field'),
              controller: _passwordController,
              enabled: !_isLoading,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _handleLogin(),
              validator: _validatePassword,
              decoration: AppStyles.inputDecoration(
                label: 'Password',
                hint: 'Minimal 6 karakter',
                prefixIcon: const Icon(
                  Icons.lock_outline_rounded,
                  color: AppColors.brownMuted,
                ),
                suffixIcon: IconButton(
                  key: const Key('toggle_password_visibility'),
                  tooltip: _obscurePassword
                      ? 'Tampilkan password'
                      : 'Sembunyikan password',
                  onPressed: _isLoading
                      ? null
                      : () {
                          setState(() {
                            _obscurePassword = !_obscurePassword;
                          });
                        },
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: AppColors.brownMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                key: const Key('login_submit_button'),
                onPressed: _isLoading ? null : _handleLogin,
                style: AppStyles.primaryButtonStyle(),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: AppColors.pureWhite,
                        ),
                      )
                    : const Text('Masuk'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      key: const Key('login_error_banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.peachLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.coralRed),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.error_outline_rounded,
            color: AppColors.coralRedDark,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: AppStyles.bodySmall.copyWith(
                color: AppColors.coralRedDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSimulationInfoCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.peach),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.science_outlined,
                size: 18,
                color: AppColors.coralRedDark,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Mode Simulasi Autentikasi Lokal',
                  style: AppStyles.titleMedium.copyWith(fontSize: 13.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Belum terhubung ke REST API/PostgreSQL dan bukan sistem keamanan produksi. '
            'Pilih email simulasi di bawah lalu isi password bebas minimal 6 karakter:',
            style: AppStyles.bodySmall,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                key: const Key('chip_fill_owner'),
                avatar: const Icon(
                  Icons.admin_panel_settings_outlined,
                  size: 16,
                  color: AppColors.coralRedDark,
                ),
                label: const Text('Isi Email Owner'),
                backgroundColor: AppColors.pureWhite,
                side: const BorderSide(color: AppColors.peach),
                labelStyle: AppStyles.bodySmall.copyWith(
                  color: AppColors.darkBrown,
                  fontWeight: FontWeight.w600,
                ),
                onPressed: () => _fillSimulationEmail('owner@thriftivy.local'),
              ),
              ActionChip(
                key: const Key('chip_fill_admin'),
                avatar: const Icon(
                  Icons.badge_outlined,
                  size: 16,
                  color: AppColors.coralRedDark,
                ),
                label: const Text('Isi Email Admin'),
                backgroundColor: AppColors.pureWhite,
                side: const BorderSide(color: AppColors.peach),
                labelStyle: AppStyles.bodySmall.copyWith(
                  color: AppColors.darkBrown,
                  fontWeight: FontWeight.w600,
                ),
                onPressed: () => _fillSimulationEmail('admin@thriftivy.local'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
