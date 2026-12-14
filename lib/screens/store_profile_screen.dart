import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:image_picker/image_picker.dart';

import '../models/store_profile.dart';
import '../models/user_role.dart';
import '../routes/app_routes.dart';
import '../services/auth_service.dart';
import '../services/store_profile_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../widgets/app_drawer.dart';
import '../widgets/placeholder_notice_banner.dart';
import '../widgets/product_image_view.dart';

/// Halaman Profil Toko.
///
/// Dapat dibuka Owner dan Admin. Admin hanya melihat (read-only); tombol Edit
/// dan penyimpanan hanya tersedia untuk Owner. Penolakan tulis juga ditegakkan
/// oleh service dan RLS/Storage policy di backend, bukan sekadar UI.
class StoreProfileScreen extends StatefulWidget {
  final AuthUser currentUser;
  final AuthService authService;
  final StoreProfileService storeProfileService;
  final Future<String?> Function()? onPickGalleryImage;

  const StoreProfileScreen({
    super.key,
    required this.currentUser,
    required this.authService,
    required this.storeProfileService,
    this.onPickGalleryImage,
  });

  @override
  State<StoreProfileScreen> createState() => _StoreProfileScreenState();
}

class _StoreProfileScreenState extends State<StoreProfileScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final ImagePicker _imagePicker = ImagePicker();

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _taglineController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _addressController = TextEditingController();
  final TextEditingController _whatsappController = TextEditingController();
  final TextEditingController _instagramController = TextEditingController();
  final TextEditingController _tiktokController = TextEditingController();

  StoreProfile? _profile;
  String? _logoPath;
  String? _existingLogoPath;

  Uint8List? _logoBytes;
  String? _logoFileName;
  String? _logoContentType;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isEditing = false;
  String? _errorMessage;

  bool get _isOwner => widget.currentUser.role.canManageStoreProfile;

  @override
  void initState() {
    super.initState();
    if (widget.currentUser.role.canAccess(AppMenuId.storeSettings)) {
      _loadProfile();
    } else {
      _isLoading = false;
      _errorMessage =
          'Akses ditolak: Anda tidak memiliki izin membuka halaman ini.';
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _taglineController.dispose();
    _descriptionController.dispose();
    _addressController.dispose();
    _whatsappController.dispose();
    _instagramController.dispose();
    _tiktokController.dispose();
    super.dispose();
  }

  Future<void> _loadProfile() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final profile = await widget.storeProfileService.getProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _syncControllers(profile);
        _isLoading = false;
      });
    } on StoreProfileException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal memuat profil toko: $e';
        _isLoading = false;
      });
    }
  }

  void _syncControllers(StoreProfile profile) {
    _nameController.text = profile.storeName;
    _taglineController.text = profile.tagline ?? '';
    _descriptionController.text = profile.description ?? '';
    _addressController.text = profile.address ?? '';
    _whatsappController.text = profile.whatsappNumber ?? '';
    _instagramController.text = profile.instagramUsername ?? '';
    _tiktokController.text = profile.tiktokUsername ?? '';
    _logoPath = profile.logoPath;
    _existingLogoPath = profile.logoPath;
    _logoBytes = null;
    _logoFileName = null;
    _logoContentType = null;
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

    if (menu.id == AppMenuId.storeSettings) {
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

  void _startEditing() {
    if (!_isOwner) {
      _showSnackBar('Hanya Owner yang dapat mengubah profil toko.');
      return;
    }
    setState(() => _isEditing = true);
  }

  void _cancelEditing() {
    final profile = _profile;
    if (profile != null) {
      _syncControllers(profile);
    }
    setState(() => _isEditing = false);
  }

  Future<void> _pickLogo() async {
    String? path;
    Uint8List? bytes;
    String? fileName;
    String? contentType;

    try {
      if (widget.onPickGalleryImage != null) {
        // Jalur uji coba / pemilih gambar yang disuntikkan (mengembalikan path).
        path = await widget.onPickGalleryImage!();
      } else {
        final file = await _imagePicker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 80,
        );
        if (file != null) {
          path = file.path;
          fileName = file.name;
          contentType = file.mimeType ?? 'image/jpeg';
          bytes = await file.readAsBytes();
        }
      }
    } on PlatformException catch (e) {
      _showSnackBar('Gagal mengakses galeri: ${e.message ?? e.code}');
      return;
    } catch (_) {
      _showSnackBar('Gagal memilih gambar.');
      return;
    }

    if (path == null || path.isEmpty) {
      _showSnackBar('Pemilihan foto dibatalkan.');
      return;
    }

    setState(() {
      _logoPath = path;
      _logoBytes = bytes;
      _logoFileName = fileName;
      _logoContentType = contentType;
    });
  }

  void _removeLogo() {
    setState(() {
      _logoPath = null;
      _logoBytes = null;
      _logoFileName = null;
      _logoContentType = null;
    });
  }

  String? _validateName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Nama toko wajib diisi.';
    }
    return null;
  }

  String? _validateWhatsapp(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    final digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) {
      return 'Nomor WhatsApp tidak valid (minimal 8 digit).';
    }
    return null;
  }

  String? _cleanUsername(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty) return null;
    return text.startsWith('@') ? text.substring(1).trim() : text;
  }

  String? _nullIfEmpty(String? value) {
    final text = value?.trim() ?? '';
    return text.isEmpty ? null : text;
  }

  Future<void> _save() async {
    if (!_isOwner) {
      _showSnackBar('Hanya Owner yang dapat menyimpan perubahan profil toko.');
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    final base = _profile ?? StoreProfile.defaults();
    final clearedLogo = _logoPath == null && _existingLogoPath != null;

    setState(() => _isSaving = true);
    try {
      var logoToPersist = _logoPath;

      // Unggah biner logo ke Storage hanya pada mode backend (Supabase).
      // Mode lokal menyimpan path file yang dipilih (simulasi dalam memori).
      if (_logoBytes != null && !widget.storeProfileService.isLocalStorage) {
        final objectKey = await widget.storeProfileService.uploadLogo(
          bytes: _logoBytes!,
          fileName: _logoFileName ?? 'logo.jpg',
          contentType: _logoContentType ?? 'image/jpeg',
          actorRole: widget.currentUser.role,
        );
        logoToPersist = objectKey;
      }

      final updated = base.copyWith(
        storeName: _nameController.text.trim(),
        tagline: _nullIfEmpty(_taglineController.text),
        description: _nullIfEmpty(_descriptionController.text),
        address: _nullIfEmpty(_addressController.text),
        whatsappNumber: _nullIfEmpty(_whatsappController.text),
        instagramUsername: _cleanUsername(_instagramController.text),
        tiktokUsername: _cleanUsername(_tiktokController.text),
        logoPath: logoToPersist,
        clearLogoPath: clearedLogo,
      );

      final saved = await widget.storeProfileService.updateProfile(
        updated,
        actorRole: widget.currentUser.role,
      );
      if (!mounted) return;

      setState(() {
        _profile = saved;
        _syncControllers(saved);
        _isEditing = false;
      });
      _showSnackBar('Profil toko berhasil disimpan.');
    } on StoreProfileException catch (e) {
      _showSnackBar(e.message);
    } catch (e) {
      _showSnackBar('Gagal menyimpan profil: $e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      drawer: AppDrawer(
        currentUser: widget.currentUser,
        selectedMenu: AppMenuId.storeSettings,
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
            key: const Key('store_menu_button'),
            tooltip: 'Buka menu navigasi',
            onPressed: () => _scaffoldKey.currentState?.openDrawer(),
            icon: const Icon(Icons.menu_rounded, color: AppColors.darkBrown),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Profil Toko', style: AppStyles.headlineLarge),
              Text(
                _isOwner
                    ? 'Kelola identitas dan kontak toko'
                    : 'Lihat informasi identitas toko (baca-saja)',
                style: AppStyles.bodySmall,
              ),
            ],
          ),
        ),
        IconButton(
          key: const Key('store_back_dashboard_button'),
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
        key: ValueKey('store_loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.coralRed),
            SizedBox(height: 12),
            Text('Memuat profil toko...', style: AppStyles.bodySmall),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        key: const ValueKey('store_error'),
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
                  onPressed: _loadProfile,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Muat Ulang'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (_isEditing && _isOwner) {
      return _buildEditView(padding);
    }
    return _buildReadOnlyView(padding);
  }

  // ----------------------------- Mode baca ---------------------------------

  Widget _buildReadOnlyView(double padding) {
    final profile = _profile ?? StoreProfile.defaults();
    final logoUrl = widget.storeProfileService.resolveLogoUrl(_logoPath);
    final description = profile.description?.trim() ?? '';

    return RefreshIndicator(
      color: AppColors.coralRed,
      onRefresh: _loadProfile,
      child: ListView(
        key: const ValueKey('store_readonly_content'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(padding, 14, padding, 96),
        children: [
          if (widget.storeProfileService.isLocalStorage) ...[
            const PlaceholderNoticeBanner(
              title: 'Mode Simulasi Lokal',
              message: 'Data profil disimpan di memori selama sesi lokal. Pada backend Supabase, data tersimpan di tabel store_profile dan logo di bucket Storage store-assets.',
            ),
            const SizedBox(height: 14),
          ],
          if (!_isOwner) ...[
            _buildReadOnlyBanner(),
            const SizedBox(height: 14),
          ],
          _buildLogoHeaderCard(profile, logoUrl),
          const SizedBox(height: 16),
          if (_isOwner) ...[
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton.icon(
                key: const Key('store_edit_button'),
                onPressed: _startEditing,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit Profil Toko'),
                style: AppStyles.primaryButtonStyle(),
              ),
            ),
            const SizedBox(height: 16),
          ],
          _buildDescriptionCard(description),
          const SizedBox(height: 16),
          _buildContactCard(profile),
        ],
      ),
    );
  }

  Widget _buildReadOnlyBanner() {
    return Container(
      key: const Key('store_admin_readonly_banner'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.peach),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.lock_outline_rounded,
            size: 18,
            color: AppColors.coralRedDark,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Anda masuk sebagai Admin. Profil toko bersifat baca-saja; hanya Owner yang dapat mengubah informasi ini.',
              style: AppStyles.bodySmall.copyWith(color: AppColors.darkBrown),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoHeaderCard(StoreProfile profile, String? logoUrl) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: AppStyles.highlightCardDecoration(),
      child: Column(
        children: [
          _logoImage(logoUrl, size: 120),
          const SizedBox(height: 16),
          Text(
            profile.storeName,
            textAlign: TextAlign.center,
            style: AppStyles.titleLarge.copyWith(fontSize: 20),
          ),
          if ((profile.tagline ?? '').trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              profile.tagline!.trim(),
              textAlign: TextAlign.center,
              style: AppStyles.bodyMedium.copyWith(color: AppColors.brownMuted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDescriptionCard(String description) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Deskripsi Toko', style: AppStyles.titleMedium),
          const SizedBox(height: 10),
          if (description.isEmpty)
            Row(
              children: [
                const Icon(
                  Icons.inbox_outlined,
                  size: 18,
                  color: AppColors.brownMuted,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Deskripsi toko belum tersedia.',
                    style: AppStyles.bodySmall.copyWith(
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
              ],
            )
          else
            Text(
              description,
              style: AppStyles.bodyMedium.copyWith(height: 1.55),
            ),
        ],
      ),
    );
  }

  Widget _buildContactCard(StoreProfile profile) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        children: [
          _infoRow(Icons.location_on_outlined, 'Alamat', profile.address),
          const Divider(height: 1),
          _infoRow(
            Icons.chat_outlined,
            'Nomor WhatsApp',
            profile.whatsappNumber,
          ),
          const Divider(height: 1),
          _infoRow(
            Icons.camera_alt_outlined,
            'Instagram',
            profile.instagramUsername == null ||
                    profile.instagramUsername!.trim().isEmpty
                ? null
                : '@${profile.instagramUsername!.trim()}',
          ),
          const Divider(height: 1),
          _infoRow(
            Icons.live_tv_rounded,
            'TikTok',
            profile.tiktokUsername == null ||
                    profile.tiktokUsername!.trim().isEmpty
                ? null
                : '@${profile.tiktokUsername!.trim()}',
          ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String? value) {
    final trimmed = value?.trim() ?? '';
    final isEmpty = trimmed.isEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.coralRedDark),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppStyles.bodySmall.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.brownMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  isEmpty ? 'Belum diisi' : trimmed,
                  style: AppStyles.bodyMedium.copyWith(
                    color: isEmpty ? AppColors.brownMuted : AppColors.darkBrown,
                    fontStyle: isEmpty ? FontStyle.italic : FontStyle.normal,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ----------------------------- Mode edit ---------------------------------

  Widget _buildEditView(double padding) {
    return ListView(
      key: const ValueKey('store_edit_content'),
      padding: EdgeInsets.fromLTRB(padding, 14, padding, 96),
      children: [
        if (widget.storeProfileService.isLocalStorage) ...[
          const PlaceholderNoticeBanner(
            title: 'Mode Simulasi Lokal',
            message: 'Perubahan profil dan logo disimpan di memori selama sesi lokal. Pada backend Supabase, data tersimpan di tabel store_profile dan logo di bucket Storage store-assets.',
          ),
          const SizedBox(height: 14),
        ],
        _buildLogoSection(),
        const SizedBox(height: 16),
        _buildStorageNote(),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: AppStyles.cardDecoration(),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const Key('store_name_field'),
                  controller: _nameController,
                  validator: _validateName,
                  decoration: AppStyles.inputDecoration(
                    label: 'Nama Toko *',
                    hint: 'Contoh: Thriftivy',
                    prefixIcon: const Icon(
                      Icons.storefront_outlined,
                      color: AppColors.brownMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('store_tagline_field'),
                  controller: _taglineController,
                  decoration: AppStyles.inputDecoration(
                    label: 'Tagline / Slogan',
                    hint: 'Contoh: Thrift berkualitas, harga bersahabat',
                    prefixIcon: const Icon(
                      Icons.short_text_rounded,
                      color: AppColors.brownMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('store_description_field'),
                  controller: _descriptionController,
                  maxLines: 5,
                  decoration: AppStyles.inputDecoration(
                    label: 'Deskripsi Lengkap Toko',
                    hint: 'Identitas toko, jenis produk, konsep, dan layanan untuk pelanggan.',
                    prefixIcon: const Icon(
                      Icons.notes_rounded,
                      color: AppColors.brownMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('store_address_field'),
                  controller: _addressController,
                  maxLines: 2,
                  decoration: AppStyles.inputDecoration(
                    label: 'Alamat Toko',
                    hint: 'Jalan, kota, atau catatan pengiriman',
                    prefixIcon: const Icon(
                      Icons.location_on_outlined,
                      color: AppColors.brownMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('store_whatsapp_field'),
                  controller: _whatsappController,
                  keyboardType: TextInputType.phone,
                  validator: _validateWhatsapp,
                  decoration: AppStyles.inputDecoration(
                    label: 'Nomor WhatsApp',
                    hint: 'Contoh: 081234567890',
                    prefixIcon: const Icon(
                      Icons.chat_outlined,
                      color: AppColors.brownMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('store_instagram_field'),
                  controller: _instagramController,
                  decoration: AppStyles.inputDecoration(
                    label: 'Akun Instagram',
                    hint: 'Username tanpa @',
                    prefixIcon: const Icon(
                      Icons.camera_alt_outlined,
                      color: AppColors.brownMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  key: const Key('store_tiktok_field'),
                  controller: _tiktokController,
                  decoration: AppStyles.inputDecoration(
                    label: 'Akun TikTok',
                    hint: 'Username tanpa @',
                    prefixIcon: const Icon(
                      Icons.live_tv_rounded,
                      color: AppColors.brownMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  height: 48,
                  child: ElevatedButton.icon(
                    key: const Key('store_profile_save_button'),
                    onPressed: _isSaving ? null : _save,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: AppColors.pureWhite,
                            ),
                          )
                        : const Icon(Icons.save_outlined),
                    label: Text(
                      _isSaving ? 'Menyimpan...' : 'Simpan Perubahan',
                    ),
                    style: AppStyles.primaryButtonStyle(),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    key: const Key('store_cancel_edit_button'),
                    onPressed: _isSaving ? null : _cancelEditing,
                    style: AppStyles.secondaryButtonStyle(),
                    child: const Text('Batal'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _logoImage(String? resolvedUrl, {required double size}) {
    final ref = resolvedUrl?.trim();
    if (ref != null &&
        ref.isNotEmpty &&
        (ref.startsWith('http://') ||
            ref.startsWith('https://') ||
            ref.startsWith('blob:'))) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Image.network(
          ref,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _logoPlaceholder(size),
        ),
      );
    }
    return ProductImageView(
      imagePath: ref,
      categoryLabel: 'Toko',
      width: size,
      height: size,
      borderRadius: 18,
      placeholderIconSize: 44,
      showPlaceholderLabel: false,
    );
  }

  Widget _logoPlaceholder(double size) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.peach),
      ),
      child: const Icon(
        Icons.storefront_rounded,
        size: 44,
        color: AppColors.coralRed,
      ),
    );
  }

  Widget _buildLogoSection() {
    final previewUrl =
        widget.storeProfileService.resolveLogoUrl(_logoPath) ?? _logoPath;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: AppStyles.cardDecoration(),
      child: Column(
        children: [
          _logoImage(previewUrl, size: 132),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              OutlinedButton.icon(
                key: const Key('store_pick_logo_button'),
                onPressed: _pickLogo,
                icon: const Icon(Icons.image_outlined, size: 18),
                label: Text(_logoPath == null ? 'Pilih Logo' : 'Ganti Logo'),
                style: AppStyles.secondaryButtonStyle(),
              ),
              if (_logoPath != null) ...[
                const SizedBox(width: 10),
                TextButton.icon(
                  key: const Key('store_remove_logo_button'),
                  onPressed: _removeLogo,
                  icon: const Icon(Icons.delete_outline_rounded, size: 18),
                  label: const Text('Hapus'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.coralRedDark,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStorageNote() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.peach),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.cloud_outlined,
            size: 18,
            color: AppColors.coralRedDark,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Logo diunggah ke bucket Supabase Storage "store-assets" '
              '(migration 0012) sebagai object key, bukan Base64 di database. '
              'Hanya Owner yang dapat mengunggah; logo lama tidak dihapus sebelum '
              'unggahan baru berhasil. Format JPG/PNG/WebP, maksimal 5 MB.',
              style: AppStyles.bodySmall,
            ),
          ),
        ],
      ),
    );
  }
}
