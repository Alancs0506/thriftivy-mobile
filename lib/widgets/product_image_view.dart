import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_styles.dart';

/// Komponen reusable untuk menampilkan foto produk dari file lokal galeri,
/// asset project, maupun placeholder aman jika foto belum ada atau gagal dibaca.
class ProductImageView extends StatelessWidget {
  final String? imagePath;
  final String categoryLabel;
  final double? width;
  final double height;
  final double borderRadius;
  final double placeholderIconSize;
  final bool showPlaceholderLabel;

  const ProductImageView({
    super.key,
    required this.imagePath,
    required this.categoryLabel,
    this.width,
    this.height = 160,
    this.borderRadius = 16,
    this.placeholderIconSize = 40,
    this.showPlaceholderLabel = true,
  });

  @override
  Widget build(BuildContext context) {
    final path = imagePath?.trim();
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
      child: hasPath ? _buildImage(path) : _buildPlaceholder(),
    );
  }

  Widget _buildImage(String path) {
    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildPlaceholder(isError: true),
      );
    }

    if (kIsWeb) {
      return Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildPlaceholder(isError: true),
      );
    }

    final file = File(path);
    if (!file.existsSync()) {
      return _buildPlaceholder(isError: true);
    }

    return Image.file(
      file,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => _buildPlaceholder(isError: true),
    );
  }

  Widget _buildPlaceholder({bool isError = false}) {
    final isPants = categoryLabel.toLowerCase() == 'celana';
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
                isError
                    ? 'Foto tidak dapat dibaca'
                    : 'Foto Produk ($categoryLabel)',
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
