import 'package:flutter/material.dart';

import '../models/product.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/currency_formatter.dart';
import 'product_image_view.dart';
import 'product_status_badge.dart';

/// Kartu tampilan ringkas satu produk pada daftar produk Thriftivy.
class ProductCard extends StatelessWidget {
  final Product product;
  final VoidCallback onTap;
  final bool showPurchaseInfo;

  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    this.showPurchaseInfo = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('product_card_${product.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppStyles.cardRadius),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: AppStyles.cardDecoration(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ProductImageView(
                imagePath: product.imagePath,
                categoryLabel: product.category,
                width: 78,
                height: 88,
                borderRadius: 14,
                placeholderIconSize: 28,
                showPlaceholderLabel: true,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            product.productCode,
                            style: AppStyles.labelBadge.copyWith(
                              color: AppColors.coralRedDark,
                            ),
                          ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              if (product.isArchived)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.cream,
                                    borderRadius: BorderRadius.circular(
                                      AppStyles.badgeRadius,
                                    ),
                                    border: Border.all(
                                      color: AppColors.warmBorder,
                                    ),
                                  ),
                                  child: Text(
                                    'Diarsipkan',
                                    style: AppStyles.labelBadge.copyWith(
                                      color: AppColors.brownMuted,
                                      fontSize: 10,
                                    ),
                                  ),
                                ),
                              ProductStatusBadge(status: product.status),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      product.productName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppStyles.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _buildMetaChip(product.brand),
                        _buildMetaChip(product.category),
                        _buildMetaChip('Size ${product.size}'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                CurrencyFormatter.formatRupiah(
                                  product.sellingPrice,
                                ),
                                style: AppStyles.titleMedium.copyWith(
                                  fontSize: 16,
                                  color: AppColors.coralRedDark,
                                ),
                              ),
                              if (showPurchaseInfo) ...[
                                const SizedBox(height: 2),
                                Text(
                                  'Modal: ${CurrencyFormatter.formatRupiah(product.purchasePrice)} • '
                                  'Laba: ${CurrencyFormatter.formatRupiah(product.profitMargin)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppStyles.bodySmall.copyWith(
                                    fontSize: 11.5,
                                    color: AppColors.brownMuted,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.brownMuted,
                          size: 20,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMetaChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: AppStyles.bodySmall.copyWith(
          fontSize: 11.5,
          color: AppColors.darkBrown,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
