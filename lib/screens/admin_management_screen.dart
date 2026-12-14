import 'package:flutter/material.dart';

import '../models/admin_account.dart';
import '../models/user_role.dart';
import '../routes/app_routes.dart';
import '../services/admin_service.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../widgets/app_drawer.dart';
import '../widgets/placeholder_notice_banner.dart';

/// Halaman Manajemen Akun Admin, khusus Owner.
///
/// Pembuatan akun Admin baru dilakukan melalui Supabase Dashboard (Auth),
/// bukan dari aplikasi. Aplikasi hanya menampilkan daftar dan mengaktifkan/
/// menonaktifkan akun. Tidak ada penyimpanan/penampilan password.
class AdminManagementScreen extends StatefulWidget {
  final AuthUser currentUser;
  final AuthService authService;
  final AdminService adminService;

  const AdminManagementScreen({
    super.key,
    required this.currentUser,
    required this.authService,
    required this.adminService,
  });

  @override
  State<AdminManagementScreen> createState() => _AdminManagementScreenState();
}

class _AdminManagementScreenState extends State<AdminManagementScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  List<AdminAccount> _admins = [];
  bool _isLoading = true;
  bool _isProcessing = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (widget.currentUser.role == UserRole.owner) {
      _loadAdmins();
    } else {
      _isLoading = false;
      _errorMessage =
          'Akses ditolak: manajemen akun Admin hanya tersedia untuk Owner.';
    }
  }

  Future<void> _loadAdmins({bool showLoading = true}) async {
    setState(() {
      if (showLoading) _isLoading = true;
      _errorMessage = null;
    });

    try {
      final data = await widget.adminService.getAdmins(
        actorRole: widget.currentUser.role,
      );
      if (!mounted) return;
      setState(() {
        _admins = data;
        _isLoading = false;
      });
    } on AdminException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat daftar admin: $e';
        _isLoading = false;
      });
    }
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: AppColors.darkBrown,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
  }

  void _handleDrawerMenu(AppMenuItem menu) {
    Navigator.of(context).pop();

    if (!widget.currentUser.role.canAccess(menu.id)) {
      _showSnackBar(
        'Akses ditolak: menu ${menu.title} hanya tersedia untuk Owner.',
      );
      return;
    }

    if (menu.id == AppMenuId.adminManagement) {
      return;
    }

    final route = AppRoutes.routeForMenu(menu.id);
    if (route != null) {
      Navigator.of(context)
          .pushReplacementNamed(route, arguments: widget.currentUser);
      return;
    }

    _showSnackBar('Menu ${menu.title} belum tersedia.');
  }

  Future<void> _handleLogout() async {
    Navigator.of(context).pop();
    await widget.authService.logout();
    if (!mounted) return;
    Navigator.of(context)
        .pushNamedAndRemoveUntil(AppRoutes.login, (route) => false);
  }

  String _formatDate(DateTime? date) {
    if (date == null) return 'Tanggal tidak tersedia';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$day/$month/${date.year}';
  }

  Future<void> _confirmAndToggle(AdminAccount admin, bool activate) async {
    final action = activate ? 'Mengaktifkan' : 'Menonaktifkan';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('$action Akun?'),
        content: Text(
          activate
              ? 'Aktifkan kembali ${admin.name} (${admin.email})? Akun akan dapat login kembali.'
              : 'Nonaktifkan ${admin.name} (${admin.email})? Akun tidak akan dapat login hingga diaktifkan kembali.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            key: const Key('admin_toggle_confirm'),
            style: ElevatedButton.styleFrom(
              backgroundColor: activate
                  ? AppColors.statusAvailable
                  : AppColors.coralRed,
              foregroundColor: AppColors.pureWhite,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(activate ? 'Aktifkan' : 'Nonaktifkan'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _isProcessing = true);
    try {
      final updated = await widget.adminService.setAdminActive(
        adminId: admin.id,
        isActive: activate,
        actorRole: widget.currentUser.role,
      );

      if (!mounted) return;
      setState(() {
        final index = _admins.indexWhere((a) => a.id == admin.id);
        if (index != -1) {
          _admins[index] = updated;
        }
      });
      _showSnackBar(
        activate
            ? 'Akun ${admin.name} diaktifkan.'
            : 'Akun ${admin.name} dinonaktifkan.',
      );
    } on AdminException catch (e) {
      _showSnackBar(e.message);
    } catch (e) {
      _showSnackBar('Gagal mengubah status akun: $e');
    } finally {
      if (mounted) {
        setState(() => _isProcessing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: AppDrawer(
        currentUser: widget.currentUser,
        selectedMenu: AppMenuId.adminManagement,
        onSelectMenu: _handleDrawerMenu,
        onLogout: _handleLogout,
        isSimulationMode: widget.authService.isSimulationMode,
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 640;
            final padding = isWide
                ? AppConstants.pagePaddingTablet
                : AppConstants.pagePaddingMobile;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 920),
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.fromLTRB(padding, 16, padding, 0),
                      child: _buildHeader(),
                    ),
                    Expanded(child: _buildBody(padding)),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      children: [
        Container(
          decoration: BoxDecoration(
            color: AppColors.pureWhite,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.warmBorder),
          ),
          child: IconButton(
            key: const Key('admin_menu_button'),
            tooltip: 'Buka menu navigasi',
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            icon: const Icon(Icons.menu_rounded, color: AppColors.darkBrown),
          ),
        ),
        const SizedBox(width: 12),
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Manajemen Admin', style: AppStyles.headlineLarge),
              Text(
                'Kelola akun Admin internal (khusus Owner)',
                style: AppStyles.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('admin_back_dashboard_button'),
          tooltip: 'Kembali ke Dashboard',
          onPressed: () {
            Navigator.of(context).pushReplacementNamed(
              AppRoutes.dashboard,
              arguments: widget.currentUser,
            );
          },
          icon: const Icon(
            Icons.dashboard_outlined,
            color: AppColors.coralRedDark,
          ),
        ),
      ],
    );
  }

  Widget _buildBody(double padding) {
    if (_isLoading) {
      return const Center(
        key: ValueKey('admin_loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.coralRed),
            SizedBox(height: 12),
            Text('Memuat akun admin...', style: AppStyles.bodySmall),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        key: const ValueKey('admin_error'),
        child: Padding(
          padding: EdgeInsets.all(padding),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: AppStyles.cardDecoration(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.lock_outline_rounded,
                  size: 40,
                  color: AppColors.coralRedDark,
                ),
                const SizedBox(height: 10),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                  style: AppStyles.bodyMedium,
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: () => _loadAdmins(),
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Muat Ulang'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.coralRed,
      onRefresh: () => _loadAdmins(showLoading: false),
      child: ListView(
        key: const ValueKey('admin_content'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(padding, 14, padding, 96),
        children: [
          if (widget.adminService.isLocalStorage) ...[
            const PlaceholderNoticeBanner(
              title: 'Mode Simulasi Lokal',
              message: 'Menampilkan akun Admin simulasi. Perubahan status hanya berlaku selama sesi lokal ini. Pada backend Supabase, status tersimpan di tabel profiles dan akun nonaktif ditolak saat login.',
            ),
            const SizedBox(height: 14),
          ],
          _buildInfoCard(),
          const SizedBox(height: 16),
          Text(
            'Daftar Akun Admin (${_admins.length})',
            style: AppStyles.titleMedium,
          ),
          const SizedBox(height: 10),
          if (_admins.isEmpty)
            _buildEmptyState()
          else
            ..._admins.map(_buildAdminCard),
        ],
      ),
    );
  }

  Widget _buildInfoCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppStyles.highlightCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                size: 18,
                color: AppColors.coralRedDark,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Pembuatan & Keamanan Akun',
                  style: AppStyles.titleMedium.copyWith(fontSize: 13.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            '• Akun Admin baru dibuat melalui Supabase Dashboard: Authentication → Users → Add user. Trigger membuat profil dengan role Admin secara otomatis dan akun muncul di daftar ini.\n'
            '• Password dikelola Supabase Auth; tidak pernah disimpan atau ditampilkan di aplikasi.\n'
            '• Hanya Owner yang membuka halaman ini. Perubahan role ke Owner tidak dapat dilakukan dari aplikasi.\n'
            '• Akun nonaktif ditolak login oleh Supabase Auth dan pemeriksaan profil.',
            style: AppStyles.bodySmall,
          ),
        ],
      ),
    );
  }

  Widget _buildAdminCard(AdminAccount admin) {
    final initial = admin.name.trim().isNotEmpty
        ? admin.name.trim()[0].toUpperCase()
        : '?';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: AppStyles.cardDecoration(),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: admin.isActive
                ? AppColors.statusAvailableBg
                : AppColors.statusSoldBg,
            child: Text(
              initial,
              style: AppStyles.titleMedium.copyWith(
                color: admin.isActive
                    ? AppColors.statusAvailable
                    : AppColors.statusSold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  admin.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppStyles.titleMedium,
                ),
                const SizedBox(height: 2),
                Text(
                  admin.email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppStyles.bodySmall,
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _badge(
                      admin.isActive ? 'Aktif' : 'Nonaktif',
                      admin.isActive
                          ? AppColors.statusAvailable
                          : AppColors.statusSold,
                      admin.isActive
                          ? AppColors.statusAvailableBg
                          : AppColors.statusSoldBg,
                    ),
                    _badge(
                      'Admin',
                      AppColors.coralRedDark,
                      AppColors.peachLight,
                    ),
                    Text(
                      'Dibuat: ${_formatDate(admin.createdAt)}',
                      style: AppStyles.bodySmall.copyWith(fontSize: 10.5),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (_isProcessing)
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            )
          else
            Switch(
              key: Key('admin_status_switch_${admin.id}'),
              value: admin.isActive,
              activeThumbColor: AppColors.statusAvailable,
              onChanged: _isProcessing
                  ? null
                  : (value) => _confirmAndToggle(admin, value),
            ),
        ],
      ),
    );
  }

  Widget _badge(String text, Color textColor, Color bgColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
      ),
      child: Text(
        text,
        style: AppStyles.labelBadge.copyWith(fontSize: 10.5, color: textColor),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      key: const Key('admin_empty_state'),
      padding: const EdgeInsets.all(24),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(
              color: AppColors.peachLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.manage_accounts_outlined,
              size: 28,
              color: AppColors.coralRedDark,
            ),
          ),
          const SizedBox(height: 12),
          const Text('Belum ada akun Admin', style: AppStyles.titleMedium),
          const SizedBox(height: 6),
          const Text(
            'Buat akun Admin melalui Supabase Dashboard (Authentication → Add user). Akun akan muncul di sini setelah profil dibuat.',
            textAlign: TextAlign.center,
            style: AppStyles.bodySmall,
          ),
        ],
      ),
    );
  }
}
