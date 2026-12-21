import 'package:flutter/foundation.dart' hide Category;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../models/product.dart';
import '../models/user_role.dart';
import '../services/product_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';
import '../utils/product_image_helper.dart';
import '../widgets/product_image_view.dart';

/// Halaman form untuk menambah produk baru atau mengedit produk yang sudah ada.
/// Field harga modal hanya ditampilkan dan dapat diubah oleh [UserRole.owner].
class ProductFormScreen extends StatefulWidget {
  final AuthUser currentUser;
  final ProductService productService;
  final Product? existingProduct;
  final Future<String?> Function()? onPickGalleryImage;

  const ProductFormScreen({
    super.key,
    required this.currentUser,
    required this.productService,
    this.existingProduct,
    this.onPickGalleryImage,
  });

  bool get isEditMode => existingProduct != null;

  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  static const String _otherBrandOption = 'Lainnya';

  final _formKey = GlobalKey<FormState>();
  final ImagePicker _imagePicker = ImagePicker();

  late final TextEditingController _codeController;
  late final TextEditingController _nameController;
  late final TextEditingController _customBrandController;
  late final TextEditingController _sizeController;
  late final TextEditingController _colorController;
  late final TextEditingController _conditionController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _purchasePriceController;
  late final TextEditingController _sellingPriceController;

  late String _selectedBrandOption;
  late String _selectedCategory;
  late ProductStatus _selectedStatus;
  String? _selectedImagePath;
  Uint8List? _pendingImageBytes;
  String? _pendingImageFileName;
  String? _pendingImageContentType;
  bool _hasNewImagePicked = false;

  bool _isPickingImage = false;
  bool _isMigratingLegacyImage = false;
  bool _isSaving = false;
  String? _errorMessage;

  bool get _hasLegacyLocalImage =>
      !widget.productService.isLocalStorage &&
      !_hasNewImagePicked &&
      ProductImageHelper.isNonPersistentImagePath(_selectedImagePath);

  bool get _canEditPurchasePrice =>
      widget.currentUser.role.canEditPurchasePrice;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingProduct;

    _codeController = TextEditingController(text: existing?.productCode ?? '');
    _nameController = TextEditingController(text: existing?.productName ?? '');
    _sizeController = TextEditingController(text: existing?.size ?? '');
    _colorController = TextEditingController(text: existing?.color ?? '');
    _conditionController = TextEditingController(
      text: existing?.condition ?? '',
    );
    _descriptionController = TextEditingController(
      text: existing?.description ?? '',
    );
    _purchasePriceController = TextEditingController(
      text: (_canEditPurchasePrice && existing != null)
          ? existing.purchasePrice.toString()
          : '',
    );
    _sellingPriceController = TextEditingController(
      text: existing != null ? existing.sellingPrice.toString() : '',
    );
    _selectedImagePath = existing?.imagePath;

    final defaultBrandNames = Brand.defaults.map((b) => b.name).toList();
    if (existing != null) {
      final matchedBrand = defaultBrandNames.where(
        (name) => name.toLowerCase() == existing.brand.toLowerCase(),
      );
      if (matchedBrand.isNotEmpty) {
        _selectedBrandOption = matchedBrand.first;
        _customBrandController = TextEditingController();
      } else {
        _selectedBrandOption = _otherBrandOption;
        _customBrandController = TextEditingController(text: existing.brand);
      }
    } else {
      _selectedBrandOption = Brand.defaults.first.name;
      _customBrandController = TextEditingController();
    }

    final defaultCategories = Category.defaults.map((c) => c.name).toList();
    if (existing != null && defaultCategories.contains(existing.category)) {
      _selectedCategory = existing.category;
    } else {
      _selectedCategory = Category.defaults.first.name;
    }

    _selectedStatus = existing?.status ?? ProductStatus.available;
  }

  @override
  void dispose() {
    _codeController.dispose();
    _nameController.dispose();
    _customBrandController.dispose();
    _sizeController.dispose();
    _colorController.dispose();
    _conditionController.dispose();
    _descriptionController.dispose();
    _purchasePriceController.dispose();
    _sellingPriceController.dispose();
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

  Future<void> _pickImageFromGallery() async {
    if (_isSaving || _isPickingImage) return;

    setState(() {
      _isPickingImage = true;
    });

    try {
      String? pickedPath;
      Uint8List? pickedBytes;
      String? pickedName;
      String? pickedMime;

      if (widget.onPickGalleryImage != null) {
        pickedPath = await widget.onPickGalleryImage!();
        pickedName = pickedPath;
      } else {
        final pickedFile = await _imagePicker.pickImage(
          source: ImageSource.gallery,
          imageQuality: 85,
        );
        if (pickedFile != null) {
          pickedPath = pickedFile.path;
          pickedName = pickedFile.name.isNotEmpty
              ? pickedFile.name
              : pickedFile.path;
          pickedMime =
              pickedFile.mimeType ??
              ProductImageHelper.detectContentType(pickedName);
          pickedBytes = await pickedFile.readAsBytes();
        }
      }

      if (!mounted) return;

      if (pickedPath == null || pickedPath.trim().isEmpty) {
        _showSnackBar('Pemilihan foto dibatalkan.');
        return;
      }

      setState(() {
        _selectedImagePath = pickedPath!.trim();
        _pendingImageBytes = pickedBytes;
        _pendingImageFileName = pickedName;
        _pendingImageContentType =
            pickedMime ?? ProductImageHelper.detectContentType(pickedName);
        _hasNewImagePicked = true;
        _errorMessage = null;
      });
    } on PlatformException {
      if (!mounted) return;
      _showSnackBar(
        'Gagal mengakses galeri. Periksa izin penyimpanan perangkat Anda.',
      );
    } catch (_) {
      if (!mounted) return;
      _showSnackBar('Terjadi kesalahan saat membaca foto dari galeri.');
    } finally {
      if (mounted) {
        setState(() {
          _isPickingImage = false;
        });
      }
    }
  }

  void _removeSelectedImage() {
    if (_isSaving || _isPickingImage || _isMigratingLegacyImage) return;
    setState(() {
      _selectedImagePath = null;
      _pendingImageBytes = null;
      _pendingImageFileName = null;
      _pendingImageContentType = null;
      _hasNewImagePicked = false;
    });
    _showSnackBar('Foto produk dihapus dari form.');
  }

  Future<void> _migrateLegacyLocalImage() async {
    final existing = widget.existingProduct;
    final legacyPath = _selectedImagePath;
    if (existing == null ||
        legacyPath == null ||
        !_hasLegacyLocalImage ||
        _isSaving ||
        _isMigratingLegacyImage) {
      return;
    }

    setState(() {
      _isMigratingLegacyImage = true;
      _errorMessage = null;
    });

    try {
      final bytes = await ProductImageHelper.readLocalFileBytes(legacyPath);
      if (bytes == null || bytes.isEmpty) {
        throw const ProductException(
          'File foto lama tidak ditemukan di perangkat ini. Silakan pilih foto baru dari galeri.',
        );
      }

      final contentType =
          ProductImageHelper.detectContentType(legacyPath) ?? 'image/jpeg';
      final objectKey = await widget.productService.uploadProductImage(
        productId: existing.id,
        bytes: bytes,
        fileName: legacyPath,
        contentType: contentType,
      );

      final updatedProduct = existing.copyWith(imagePath: objectKey);
      try {
        await widget.productService.updateProduct(
          updatedProduct,
          actorRole: widget.currentUser.role,
        );
      } catch (e) {
        // Jangan tinggalkan objek yatim bila update DB gagal.
        await widget.productService.deleteProductImage(objectKey);
        rethrow;
      }

      if (!mounted) return;
      setState(() {
        _selectedImagePath = objectKey;
        _pendingImageBytes = null;
        _pendingImageFileName = null;
        _pendingImageContentType = null;
        _hasNewImagePicked = false;
      });
      _showSnackBar('Foto lama berhasil diunggah ke server.');
    } on ProductException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Gagal mengunggah foto lama ke server.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _isMigratingLegacyImage = false;
        });
      }
    }
  }

  String? _validateRequired(String? value, String fieldLabel) {
    if (value == null || value.trim().isEmpty) {
      return '$fieldLabel wajib diisi.';
    }
    return null;
  }

  String? _validateProductCode(String? value) {
    final code = value?.trim() ?? '';
    if (code.isEmpty) {
      return 'Kode produk wajib diisi.';
    }
    if (widget.productService.isProductCodeTaken(
      code,
      excludeProductId: widget.existingProduct?.id,
    )) {
      return 'Kode produk "$code" sudah digunakan. Gunakan kode unik.';
    }
    return null;
  }

  String? _validatePurchasePrice(String? value) {
    if (!_canEditPurchasePrice) return null;
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) {
      return 'Harga modal wajib diisi.';
    }
    final parsed = int.tryParse(raw);
    if (parsed == null) {
      return 'Harga modal harus berupa angka bulat yang valid.';
    }
    if (parsed < 0) {
      return 'Harga modal tidak boleh negatif.';
    }
    return null;
  }

  String? _validateSellingPrice(String? value) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) {
      return 'Harga jual wajib diisi.';
    }
    final parsed = int.tryParse(raw);
    if (parsed == null) {
      return 'Harga jual harus berupa angka bulat yang valid.';
    }
    if (parsed <= 0) {
      return 'Harga jual harus lebih besar dari nol.';
    }
    return null;
  }

  String get _resolvedBrandName {
    if (_selectedBrandOption == _otherBrandOption) {
      return _customBrandController.text.trim();
    }
    return _selectedBrandOption;
  }

  Future<void> _handleSave() async {
    FocusScope.of(context).unfocus();

    final existing = widget.existingProduct;

    if (existing?.isArchived == true) {
      setState(() {
        _errorMessage =
            'Produk arsip tidak dapat diedit. Pulihkan produk terlebih dahulu.';
      });
      return;
    }

    setState(() {
      _errorMessage = null;
    });

    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });
    String? newlyUploadedObjectKey;
    try {
      final resolvedPurchasePrice = _canEditPurchasePrice
          ? int.parse(_purchasePriceController.text.trim())
          : (existing?.purchasePrice ?? 0);

      String? imagePathToSave = _selectedImagePath;

      // Pada backend Supabase, foto baru WAJIB diunggah ke Storage terlebih
      // dahulu dan database hanya menyimpan object key (bukan path lokal).
      if (!widget.productService.isLocalStorage) {
        if (_hasNewImagePicked) {
          Uint8List? bytesToUpload = _pendingImageBytes;
          if ((bytesToUpload == null || bytesToUpload.isEmpty) &&
              !kIsWeb &&
              _selectedImagePath != null &&
              ProductImageHelper.localFileExists(_selectedImagePath)) {
            bytesToUpload = await ProductImageHelper.readLocalFileBytes(
              _selectedImagePath,
            );
          }

          if (bytesToUpload == null || bytesToUpload.isEmpty) {
            throw const ProductException(
              'Gagal membaca file foto yang dipilih. Silakan pilih ulang foto dari galeri.',
            );
          }

          final uploadFolderId = (existing != null && existing.id.isNotEmpty)
              ? existing.id
              : _codeController.text.trim();

          newlyUploadedObjectKey = await widget.productService
              .uploadProductImage(
                productId: uploadFolderId,
                bytes: bytesToUpload,
                fileName: _pendingImageFileName ?? _selectedImagePath ?? 'photo.jpg',
                contentType: _pendingImageContentType,
              );
          imagePathToSave = newlyUploadedObjectKey;
        } else if (imagePathToSave != null &&
            ProductImageHelper.isNonPersistentImagePath(imagePathToSave)) {
          throw const ProductException(
            'Foto produk masih berupa URL sementara (blob:) atau path lokal perangkat. Unggah foto lama ke server atau pilih foto baru dari galeri terlebih dahulu.',
          );
        }
      }

      final productData = Product(
        id: existing?.id ?? '',
        productCode: _codeController.text.trim(),
        productName: _nameController.text.trim(),
        brand: _resolvedBrandName,
        category: _selectedCategory,
        size: _sizeController.text.trim(),
        color: _colorController.text.trim(),
        condition: _conditionController.text.trim(),
        description: _descriptionController.text.trim(),
        purchasePrice: resolvedPurchasePrice,
        sellingPrice: int.parse(_sellingPriceController.text.trim()),
        imagePath: imagePathToSave,
        status: _selectedStatus,
        isArchived: existing?.isArchived ?? false,
        archivedAt: existing?.archivedAt,
        archivedBy: existing?.archivedBy,
        createdAt: existing?.createdAt ?? DateTime.now(),
      );

      final savedProduct = widget.isEditMode
          ? await widget.productService.updateProduct(
              productData,
              actorRole: widget.currentUser.role,
            )
          : await widget.productService.addProduct(
              productData,
              actorRole: widget.currentUser.role,
            );

      if (!mounted) return;
      Navigator.of(context).pop(savedProduct);
    } on ProductException catch (e) {
      if (newlyUploadedObjectKey != null) {
        try {
          await widget.productService.deleteProductImage(
            newlyUploadedObjectKey,
          );
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      if (newlyUploadedObjectKey != null) {
        try {
          await widget.productService.deleteProductImage(
            newlyUploadedObjectKey,
          );
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Terjadi kesalahan saat menyimpan data produk.';
      });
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
    final title = widget.isEditMode ? 'Edit Produk' : 'Tambah Produk';

    return Scaffold(
      appBar: AppBar(title: Text(title)),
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
                child: SingleChildScrollView(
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
                          Text(
                            widget.isEditMode
                                ? 'Perbarui informasi barang thrift di bawah ini.'
                                : 'Isi data barang thrift unik dengan lengkap.',
                            style: AppStyles.bodySmall,
                          ),
                          const SizedBox(height: 16),
                          if (_errorMessage != null) ...[
                            _buildErrorBanner(_errorMessage!),
                            const SizedBox(height: 14),
                          ],
                          _buildImagePickerSection(),
                          const SizedBox(height: 16),
                          TextFormField(
                            key: const Key('form_product_code'),
                            controller: _codeController,
                            enabled: !_isSaving,
                            textCapitalization: TextCapitalization.characters,
                            validator: _validateProductCode,
                            decoration: AppStyles.inputDecoration(
                              label: 'Kode Produk *',
                              hint: 'Contoh: TF-BJ-007',
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('form_product_name'),
                            controller: _nameController,
                            enabled: !_isSaving,
                            validator: (v) =>
                                _validateRequired(v, 'Nama produk'),
                            decoration: AppStyles.inputDecoration(
                              label: 'Nama Produk *',
                              hint: 'Contoh: Jaket Denim Uniqlo',
                            ),
                          ),
                          const SizedBox(height: 14),
                          DropdownButtonFormField<String>(
                            key: const Key('form_product_brand'),
                            initialValue: _selectedBrandOption,
                            isExpanded: true,
                            decoration: AppStyles.inputDecoration(
                              label: 'Brand *',
                            ),
                            items: [
                              ...Brand.defaults.map(
                                (brand) => DropdownMenuItem<String>(
                                  value: brand.name,
                                  child: Text(
                                    brand.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              const DropdownMenuItem<String>(
                                value: _otherBrandOption,
                                child: Text(
                                  'Lainnya (isi manual)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            onChanged: _isSaving
                                ? null
                                : (value) {
                                    if (value == null) return;
                                    setState(() {
                                      _selectedBrandOption = value;
                                    });
                                  },
                          ),
                          if (_selectedBrandOption == _otherBrandOption) ...[
                            const SizedBox(height: 14),
                            TextFormField(
                              key: const Key('form_custom_brand'),
                              controller: _customBrandController,
                              enabled: !_isSaving,
                              validator: (v) =>
                                  _validateRequired(v, 'Nama brand'),
                              decoration: AppStyles.inputDecoration(
                                label: 'Nama Brand *',
                                hint: 'Masukkan nama brand',
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  key: const Key('form_product_category'),
                                  initialValue: _selectedCategory,
                                  isExpanded: true,
                                  decoration: AppStyles.inputDecoration(
                                    label: 'Kategori *',
                                  ),
                                  items: Category.defaults
                                      .map(
                                        (cat) => DropdownMenuItem<String>(
                                          value: cat.name,
                                          child: Text(
                                            cat.name,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: _isSaving
                                      ? null
                                      : (value) {
                                          if (value == null) return;
                                          setState(() {
                                            _selectedCategory = value;
                                          });
                                        },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<ProductStatus>(
                                  key: const Key('form_product_status'),
                                  initialValue: _selectedStatus,
                                  isExpanded: true,
                                  decoration: AppStyles.inputDecoration(
                                    label: 'Status *',
                                  ),
                                  items: ProductStatus.values
                                      .map(
                                        (status) =>
                                            DropdownMenuItem<ProductStatus>(
                                              value: status,
                                              child: Text(
                                                status.label,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                      )
                                      .toList(),
                                  onChanged: _isSaving
                                      ? null
                                      : (value) {
                                          if (value == null) return;
                                          setState(() {
                                            _selectedStatus = value;
                                          });
                                        },
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  key: const Key('form_product_size'),
                                  controller: _sizeController,
                                  enabled: !_isSaving,
                                  validator: (v) =>
                                      _validateRequired(v, 'Ukuran'),
                                  decoration: AppStyles.inputDecoration(
                                    label: 'Ukuran *',
                                    hint: 'Misal: L / 32',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextFormField(
                                  key: const Key('form_product_color'),
                                  controller: _colorController,
                                  enabled: !_isSaving,
                                  validator: (v) =>
                                      _validateRequired(v, 'Warna'),
                                  decoration: AppStyles.inputDecoration(
                                    label: 'Warna *',
                                    hint: 'Misal: Navy',
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('form_product_condition'),
                            controller: _conditionController,
                            enabled: !_isSaving,
                            validator: (v) => _validateRequired(v, 'Kondisi'),
                            decoration: AppStyles.inputDecoration(
                              label: 'Kondisi *',
                              hint: 'Contoh: 9/10 - Mulus',
                            ),
                          ),
                          const SizedBox(height: 14),
                          _buildPriceSection(),
                          const SizedBox(height: 14),
                          TextFormField(
                            key: const Key('form_product_description'),
                            controller: _descriptionController,
                            enabled: !_isSaving,
                            maxLines: 3,
                            validator: (v) => _validateRequired(v, 'Deskripsi'),
                            decoration: AppStyles.inputDecoration(
                              label: 'Deskripsi *',
                              hint: 'Jelaskan detail bahan, minus/kelebihan produk',
                            ),
                          ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  key: const Key('form_cancel_button'),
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
                                  key: const Key('form_save_button'),
                                  onPressed: _isSaving ? null : _handleSave,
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
                                      : Text(
                                          widget.isEditMode
                                              ? 'Simpan Perubahan'
                                              : 'Simpan',
                                        ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildImagePickerSection() {
    final hasImage =
        (_pendingImageBytes != null && _pendingImageBytes!.isNotEmpty) ||
        (_selectedImagePath != null && _selectedImagePath!.trim().isNotEmpty);
    final legacyFileExists =
        _hasLegacyLocalImage &&
        ProductImageHelper.localFileExists(_selectedImagePath);

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.offWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.warmBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Expanded(
                child: Text(
                  'Foto Produk',
                  style: AppStyles.titleMedium,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _hasNewImagePicked
                    ? 'Siap diunggah'
                    : (hasImage ? 'Foto dipilih' : 'Opsional'),
                style: AppStyles.bodySmall,
              ),
            ],
          ),
          const SizedBox(height: 10),
          ProductImageView(
            key: const Key('form_image_preview'),
            imagePath: _selectedImagePath,
            previewBytes: _pendingImageBytes,
            categoryLabel: _selectedCategory,
            imageUrlResolver: widget.productService.resolveProductImageUrl,
            width: double.infinity,
            height: 170,
            borderRadius: 14,
            placeholderIconSize: 42,
            showPlaceholderLabel: true,
          ),
          if (_hasLegacyLocalImage) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.cream,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.peach),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    legacyFileExists
                        ? 'Foto lama masih tersimpan sebagai path lokal perangkat ini. Unggah ke server agar tampil di semua perangkat.'
                        : ProductImageHelper.isBlobUrl(_selectedImagePath)
                        ? 'Foto produk ini tersimpan sebagai URL sementara browser (blob:) dan tidak dapat diakses dari perangkat lain. Pilih ulang foto dari galeri untuk mengunggahnya ke Supabase Storage.'
                        : 'Foto lama hanya tersimpan di perangkat sebelumnya dan tidak ditemukan di perangkat ini. Pilih foto baru dari galeri untuk memperbarui.',
                    style: AppStyles.bodySmall.copyWith(
                      color: AppColors.darkBrown,
                    ),
                  ),
                  if (legacyFileExists) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('migrate_legacy_image_button'),
                      onPressed: (_isSaving || _isMigratingLegacyImage)
                          ? null
                          : _migrateLegacyLocalImage,
                      icon: _isMigratingLegacyImage
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.coralRedDark,
                              ),
                            )
                          : const Icon(Icons.cloud_upload_outlined, size: 18),
                      label: const Text('Unggah Foto Lama ke Server'),
                      style: AppStyles.secondaryButtonStyle(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (!hasImage)
            OutlinedButton.icon(
              key: const Key('pick_image_button'),
              onPressed: (_isSaving || _isPickingImage)
                  ? null
                  : _pickImageFromGallery,
              icon: _isPickingImage
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.coralRedDark,
                      ),
                    )
                  : const Icon(Icons.photo_library_outlined),
              label: const Text('Pilih Foto dari Galeri'),
              style: AppStyles.secondaryButtonStyle(),
            )
          else
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('change_image_button'),
                    onPressed: (_isSaving || _isPickingImage)
                        ? null
                        : _pickImageFromGallery,
                    icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                    label: const Text('Ganti Foto'),
                    style: AppStyles.secondaryButtonStyle(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    key: const Key('remove_image_button'),
                    onPressed: (_isSaving || _isPickingImage)
                        ? null
                        : _removeSelectedImage,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppColors.coralRedDark,
                    ),
                    label: const Text('Hapus Foto'),
                    style:
                        AppStyles.secondaryButtonStyle(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 12,
                          ),
                        ).copyWith(
                          foregroundColor: const WidgetStatePropertyAll(
                            AppColors.coralRedDark,
                          ),
                          side: const WidgetStatePropertyAll(
                            BorderSide(color: AppColors.coralRed, width: 1.2),
                          ),
                        ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildPriceSection() {
    if (!_canEditPurchasePrice) {
      return TextFormField(
        key: const Key('form_selling_price'),
        controller: _sellingPriceController,
        enabled: !_isSaving,
        keyboardType: const TextInputType.numberWithOptions(signed: true),
        validator: _validateSellingPrice,
        decoration: AppStyles.inputDecoration(
          label: 'Harga Jual (Rp) *',
          hint: 'Contoh: 120000',
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: TextFormField(
            key: const Key('form_purchase_price'),
            controller: _purchasePriceController,
            enabled: !_isSaving,
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            validator: _validatePurchasePrice,
            decoration: AppStyles.inputDecoration(
              label: 'Harga Modal (Rp) *',
              hint: 'Contoh: 50000',
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: TextFormField(
            key: const Key('form_selling_price'),
            controller: _sellingPriceController,
            enabled: !_isSaving,
            keyboardType: const TextInputType.numberWithOptions(signed: true),
            validator: _validateSellingPrice,
            decoration: AppStyles.inputDecoration(
              label: 'Harga Jual (Rp) *',
              hint: 'Contoh: 120000',
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner(String message) {
    return Container(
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
