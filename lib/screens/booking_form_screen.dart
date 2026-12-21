import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/product.dart';
import '../models/user_role.dart';
import '../services/booking_service.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';

/// Halaman form tambah booking baru untuk kanal TikTok Live dan WhatsApp.
/// Hanya produk berstatus Available tanpa booking aktif yang dapat dipilih.
class BookingFormScreen extends StatefulWidget {
  final AuthUser currentUser;
  final BookingService bookingService;
  final ProductService productService;

  const BookingFormScreen({
    super.key,
    required this.currentUser,
    required this.bookingService,
    required this.productService,
  });

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _productFieldKey = GlobalKey<FormFieldState<String>>();

  final TextEditingController _productCodeController = TextEditingController();
  final TextEditingController _productNameController = TextEditingController();
  final TextEditingController _customerNameController = TextEditingController();
  final TextEditingController _customerPhoneController =
      TextEditingController();
  final TextEditingController _notesController = TextEditingController();

  List<Product> _selectableProducts = [];
  String? _selectedProductId;
  BookingSource? _selectedSource;

  bool _isLoadingProducts = true;
  String? _loadErrorMessage;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadSelectableProducts();
  }

  @override
  void dispose() {
    _productCodeController.dispose();
    _productNameController.dispose();
    _customerNameController.dispose();
    _customerPhoneController.dispose();
    _notesController.dispose();
    super.dispose();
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

  Future<void> _loadSelectableProducts() async {
    setState(() {
      _isLoadingProducts = true;
      _loadErrorMessage = null;
    });

    try {
      final results = await Future.wait([
        widget.productService.getProducts(),
        widget.bookingService.getBookings(),
      ]);

      if (!mounted) return;
      final products = results[0] as List<Product>;
      final bookings = results[1] as List<Booking>;
      final productIdsWithActiveBooking = bookings
          .where((booking) => booking.status == BookingStatus.active)
          .map((booking) => booking.productId)
          .toSet();

      setState(() {
        _selectableProducts = products
            .where(
              (product) =>
                  !product.isArchived &&
                  product.status == ProductStatus.available &&
                  !productIdsWithActiveBooking.contains(product.id),
            )
            .toList();
        _isLoadingProducts = false;
      });

      // Produk yang sudah tidak dapat dipilih dilepas dari pilihan saat ini.
      if (_selectedProductId != null &&
          !_selectableProducts.any((p) => p.id == _selectedProductId)) {
        _clearSelectedProduct();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadErrorMessage = 'Gagal memuat daftar produk: $e';
        _isLoadingProducts = false;
      });
    }
  }

  void _clearSelectedProduct() {
    setState(() {
      _selectedProductId = null;
      _productCodeController.clear();
      _productNameController.clear();
    });
    _productFieldKey.currentState?.didChange(null);
  }

  void _handleProductChanged(String? productId) {
    if (productId == null) {
      _clearSelectedProduct();
      return;
    }

    final selectedProduct = _findSelectableProduct(productId);
    if (selectedProduct == null) return;

    setState(() {
      _selectedProductId = selectedProduct.id;
      _productCodeController.text = selectedProduct.productCode;
      _productNameController.text = selectedProduct.productName;
    });
    _productFieldKey.currentState?.didChange(productId);
  }

  Product? _findSelectableProduct(String productId) {
    for (final product in _selectableProducts) {
      if (product.id == productId) return product;
    }
    return null;
  }

  String? _validateRequired(String? value, String fieldLabel) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldLabel wajib diisi.';
    }
    return null;
  }

  String? _validateCustomerPhone(String? value) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) {
      return 'Nomor WhatsApp wajib diisi.';
    }
    if (!RegExp(r'^[0-9+\-\s()]+$').hasMatch(raw)) {
      return 'Nomor WhatsApp hanya boleh berisi angka.';
    }
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) {
      return 'Nomor WhatsApp minimal 8 digit.';
    }
    if (digits.length > 15) {
      return 'Nomor WhatsApp maksimal 15 digit.';
    }
    return null;
  }

  Future<void> _handleSave() async {
    FocusScope.of(context).unfocus();
    setState(() {
      _errorMessage = null;
    });

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final productId = _selectedProductId;
    if (productId == null) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final notes = _notesController.text.trim();
      final createdBooking = await widget.bookingService.createBooking(
        productId: productId,
        customerName: _customerNameController.text.trim(),
        customerPhone: _customerPhoneController.text.trim(),
        source: _selectedSource ?? BookingSource.whatsapp,
        notes: notes.isEmpty ? null : notes,
      );

      if (!mounted) return;
      Navigator.of(context).pop(createdBooking);
    } on BookingException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
      _showSnackBar(e.message);
      // Muat ulang agar produk yang baru saja dibooking tidak lagi dapat dipilih.
      await _loadSelectableProducts();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Terjadi kesalahan saat menyimpan data booking.';
      });
      _showSnackBar('Terjadi kesalahan saat menyimpan data booking.');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tambah Booking'),
        leading: IconButton(
          key: const Key('booking_form_back_button'),
          tooltip: 'Kembali',
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= 640;
            final horizontalPadding = isWide
                ? AppConstants.pagePaddingTablet
                : AppConstants.pagePaddingMobile;

            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: _buildBody(horizontalPadding),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildBody(double horizontalPadding) {
    if (_isLoadingProducts) {
      return const Center(
        key: ValueKey('booking_form_loading'),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: AppColors.coralRed),
            SizedBox(height: 12),
            Text(
              'Memuat produk yang dapat dibooking...',
              style: AppStyles.bodySmall,
            ),
          ],
        ),
      );
    }

    if (_loadErrorMessage != null) {
      return Center(
        key: const ValueKey('booking_form_load_error'),
        child: Padding(
          padding: EdgeInsets.all(horizontalPadding),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: AppStyles.cardDecoration(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 40,
                  color: AppColors.coralRedDark,
                ),
                const SizedBox(height: 10),
                Text(
                  _loadErrorMessage!,
                  textAlign: TextAlign.center,
                  style: AppStyles.bodyMedium,
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  key: const Key('booking_form_retry_button'),
                  onPressed: _loadSelectableProducts,
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Muat Ulang'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return SingleChildScrollView(
      key: const ValueKey('booking_form_content'),
      padding: EdgeInsets.symmetric(
        horizontal: horizontalPadding,
        vertical: 16,
      ),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: AppStyles.cardDecoration(),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Catat booking pelanggan dari TikTok Live atau WhatsApp. '
                'Status produk otomatis berubah menjadi Booked setelah disimpan.',
                style: AppStyles.bodySmall,
              ),
              const SizedBox(height: 16),
              if (_errorMessage != null) ...[
                _buildErrorBanner(_errorMessage!),
                const SizedBox(height: 14),
              ],
              if (_selectableProducts.isEmpty) ...[
                _buildNoProductBanner(),
                const SizedBox(height: 14),
              ],
              _buildProductSection(),
              const SizedBox(height: 14),
              _buildCustomerSection(),
              const SizedBox(height: 14),
              _buildSourceSection(),
              const SizedBox(height: 14),
              TextFormField(
                key: const Key('booking_form_notes'),
                controller: _notesController,
                enabled: !_isSaving,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: AppStyles.inputDecoration(
                  label: 'Catatan Tambahan (Opsional)',
                  hint: 'Contoh: keep sampai jam 9 malam',
                  prefixIcon: const Icon(
                    Icons.sticky_note_2_outlined,
                    color: AppColors.brownMuted,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('booking_form_cancel_button'),
                      onPressed: _isSaving
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: AppStyles.secondaryButtonStyle(),
                      child: const Text('Batal'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      key: const Key('booking_form_save_button'),
                      onPressed: (_isSaving || _selectableProducts.isEmpty)
                          ? null
                          : _handleSave,
                      style: AppStyles.primaryButtonStyle(),
                      child: _isSaving
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.2,
                                color: AppColors.pureWhite,
                              ),
                            )
                          : const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProductSection() {
    final hasProducts = _selectableProducts.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormField<String>(
          key: _productFieldKey,
          initialValue: _selectedProductId,
          validator: (value) =>
              (value == null || value.isEmpty) ? 'Produk wajib dipilih.' : null,
          builder: (fieldState) {
            return InputDecorator(
              decoration: AppStyles.inputDecoration(
                label: 'Pilih Produk *',
                prefixIcon: const Icon(
                  Icons.checkroom_rounded,
                  color: AppColors.brownMuted,
                ),
                errorText: fieldState.errorText,
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  key: const Key('booking_form_product_dropdown'),
                  value: _selectedProductId,
                  isExpanded: true,
                  isDense: true,
                  hint: const Text(
                    'Pilih produk berstatus Available',
                    style: AppStyles.bodySmall,
                  ),
                  items: _selectableProducts
                      .map(
                        (product) => DropdownMenuItem<String>(
                          value: product.id,
                          child: Text(
                            '${product.productCode} • ${product.productName}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (_isSaving || !hasProducts)
                      ? null
                      : _handleProductChanged,
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const Key('booking_form_product_code'),
          controller: _productCodeController,
          readOnly: true,
          decoration: AppStyles.inputDecoration(
            label: 'Kode Produk',
            hint: 'Terisi otomatis setelah produk dipilih',
            prefixIcon: const Icon(
              Icons.qr_code_2_rounded,
              color: AppColors.brownMuted,
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const Key('booking_form_product_name'),
          controller: _productNameController,
          readOnly: true,
          decoration: AppStyles.inputDecoration(
            label: 'Nama Produk',
            hint: 'Terisi otomatis setelah produk dipilih',
            prefixIcon: const Icon(
              Icons.inventory_2_outlined,
              color: AppColors.brownMuted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCustomerSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          key: const Key('booking_form_customer_name'),
          controller: _customerNameController,
          enabled: !_isSaving,
          textCapitalization: TextCapitalization.words,
          validator: (value) => _validateRequired(value, 'Nama pelanggan'),
          decoration: AppStyles.inputDecoration(
            label: 'Nama Pelanggan *',
            hint: 'Contoh: Siti Aisyah',
            prefixIcon: const Icon(
              Icons.person_outline_rounded,
              color: AppColors.brownMuted,
            ),
          ),
        ),
        const SizedBox(height: 14),
        TextFormField(
          key: const Key('booking_form_customer_phone'),
          controller: _customerPhoneController,
          enabled: !_isSaving,
          keyboardType: TextInputType.phone,
          validator: _validateCustomerPhone,
          decoration: AppStyles.inputDecoration(
            label: 'Nomor WhatsApp *',
            hint: 'Contoh: 081234567890',
            prefixIcon: const Icon(
              Icons.chat_outlined,
              color: AppColors.brownMuted,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSourceSection() {
    return FormField<BookingSource>(
      initialValue: _selectedSource,
      validator: (value) =>
          value == null ? 'Sumber booking wajib dipilih.' : null,
      builder: (fieldState) {
        return InputDecorator(
          decoration: AppStyles.inputDecoration(
            label: 'Sumber Booking *',
            errorText: fieldState.errorText,
          ),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: BookingSource.values.map((source) {
              final isSelected = fieldState.value == source;
              final isLive = source == BookingSource.tiktokLive;

              return ChoiceChip(
                key: Key('booking_form_source_${source.name}'),
                selected: isSelected,
                showCheckmark: false,
                selectedColor: AppColors.coralRed,
                backgroundColor: AppColors.pureWhite,
                side: BorderSide(
                  color: isSelected ? AppColors.coralRed : AppColors.warmBorder,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
                ),
                avatar: Icon(
                  isLive
                      ? Icons.live_tv_rounded
                      : Icons.chat_bubble_outline_rounded,
                  size: 16,
                  color: isSelected
                      ? AppColors.pureWhite
                      : AppColors.coralRedDark,
                ),
                label: Text(
                  source.label,
                  style: AppStyles.labelBadge.copyWith(
                    fontSize: 12,
                    color: isSelected
                        ? AppColors.pureWhite
                        : AppColors.darkBrown,
                  ),
                ),
                onSelected: _isSaving
                    ? null
                    : (_) {
                        setState(() {
                          _selectedSource = source;
                        });
                        fieldState.didChange(source);
                      },
              );
            }).toList(),
          ),
        );
      },
    );
  }

  Widget _buildNoProductBanner() {
    return Container(
      key: const Key('booking_form_no_product_banner'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.peach),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: AppColors.coralRedDark,
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Tidak ada produk berstatus Available yang dapat dibooking saat ini.',
              style: AppStyles.bodySmall.copyWith(
                color: AppColors.darkBrown,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
      key: const Key('booking_form_error_banner'),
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
}
