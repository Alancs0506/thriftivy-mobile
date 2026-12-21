import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/product_image_helper.dart';

/// Komponen reusable untuk menampilkan foto produk dari Supabase Storage
/// (object key -> public URL), preview bytes lokal sebelum upload, asset
/// project, maupun file lokal lama bila masih tersedia di perangkat asal.
class ProductImageView extends StatelessWidget {
  final String? imagePath;
  final Uint8List? previewBytes;
  final String categoryLabel;
  final double? width;
  final double height;
  final double borderRadius;
  final double placeholderIconSize;
  final bool showPlaceholderLabel;
  final String? Function(String? imagePath)? imageUrlResolver;

  const ProductImageView({
    super.key,
    required this.imagePath,
    required this.categoryLabel,
    this.previewBytes,
    this.width,
    this.height = 160,
    this.borderRadius = 16,
    this.placeholderIconSize = 40,
    this.showPlaceholderLabel = true,
    this.imageUrlResolver,
  });

  @override
  Widget build(BuildContext context) {
    final path = imagePath?.trim();
    final hasBytes = previewBytes != null && previewBytes!.isNotEmpty;
    final hasPath = path != null && path.isNotEmpty;

    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.peach),
      ),
      clipBehavior: Clip.antiAlias,
      child: hasBytes
          ? Image.memory(
              previewBytes!,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _buildPlaceholder(isError: true),
            )
          : (hasPath ? _buildImage(path) : _buildPlaceholder()),
    );
  }

  Widget _buildImage(String path) {
    if (ProductImageHelper.isAssetPath(path)) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildPlaceholder(isError: true),
      );
    }

    if (ProductImageHelper.isRemoteUrl(path)) {
      return _buildNetworkImage(path);
    }

    if (ProductImageHelper.isBlobUrl(path)) {
      return _buildPlaceholder(isError: true, isLegacyMissing: true);
    }

    if (ProductImageHelper.isLocalFilePath(path)) {
      if (kIsWeb || !ProductImageHelper.localFileExists(path)) {
        return _buildPlaceholder(isError: true, isLegacyMissing: true);
      }
      final filePath = path.toLowerCase().startsWith('file://')
          ? Uri.parse(path).toFilePath()
          : path;
      return Image.file(
        File(filePath),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildPlaceholder(isError: true),
      );
    }

    // Object key Supabase Storage (`products/{id}/{file}.jpg`, dll.)
    final resolver = imageUrlResolver ?? ProductImageHelper.resolveProductImageUrl;
    final resolvedUrl = resolver(path);
    if (resolvedUrl != null && resolvedUrl.isNotEmpty) {
      return _buildNetworkImage(resolvedUrl);
    }

    // Fallback untuk mode lokal/simulasi jika test memakai path relatif lokal.
    if (!kIsWeb) {
      final file = File(path);
      if (file.existsSync()) {
        return Image.file(
          file,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => _buildPlaceholder(isError: true),
        );
      }
    }

    return _buildPlaceholder(isError: true);
  }

  Widget _buildNetworkImage(String url) {
    return Image.network(
      url,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return const Center(
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.coralRed,
            ),
          ),
        );
      },
      errorBuilder: (_, _, _) => _buildPlaceholder(isError: true),
    );
  }

  Widget _buildPlaceholder({
    bool isError = false,
    bool isLegacyMissing = false,
  }) {
    final isPants = categoryLabel.toLowerCase() == 'celana';
    final label = isLegacyMissing
        ? 'Foto belum diunggah ke server'
        : (isError ? 'Foto tidak dapat dimuat' : 'Foto Produk ($categoryLabel)');
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isError
                  ? Icons.broken_image_outlined
                  : (isPants
                        ? Icons.straighten_rounded
                        : Icons.checkroom_rounded),
              color: AppColors.coralRed,
              size: placeholderIconSize,
            ),
            if (showPlaceholderLabel) ...[
              const SizedBox(height: 4),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppStyles.labelBadge.copyWith(
                  fontSize: 10.5,
                  color: AppColors.brownMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
