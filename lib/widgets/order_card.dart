import 'package:flutter/material.dart';

import '../models/order.dart';
import '../models/product.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/currency_formatter.dart';
import 'order_status_badge.dart';
import 'payment_status_badge.dart';
import 'product_image_view.dart';

/// Kartu tampilan satu data Order beserta ringkasan produk terkait.
/// Menangani kondisi bila data produk sudah tidak tersedia secara aman.
class OrderCard extends StatelessWidget {
  final Order order;
  final Product? product;
  final VoidCallback? onTap;

  const OrderCard({
    super.key,
    required this.order,
    this.product,
    this.onTap,
  });

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day/$month/$year • $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final productName = product?.productName ?? 'Produk tidak ditemukan';
    final productCode = product?.productCode ?? 'ID produk: ${order.productId}';
    final categoryLabel = product?.category ?? 'Thrift';
    final isProductMissing = product == null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('order_card_${order.id}'),
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppStyles.cardRadius),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: AppStyles.cardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      order.orderCode,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppStyles.labelBadge.copyWith(
                        fontSize: 12,
                        color: AppColors.coralRedDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OrderStatusBadge(status: order.status),
                  const SizedBox(width: 6),
                  PaymentStatusBadge(status: order.paymentStatus),
                  if (onTap != null) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppColors.brownMuted,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProductImageView(
                    imagePath: product?.imagePath,
                    categoryLabel: categoryLabel,
                    width: 78,
                    height: 88,
                    borderRadius: 14,
                    placeholderIconSize: 28,
                    showPlaceholderLabel: true,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          productName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppStyles.titleMedium.copyWith(
                            color: isProductMissing
                                ? AppColors.coralRedDark
                                : AppColors.darkBrown,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          productCode,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppStyles.bodySmall.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (isProductMissing) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Data produk tidak tersedia di daftar lokal.',
                            style: AppStyles.bodySmall.copyWith(
                              color: AppColors.coralRedDark,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.cream,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.calendar_today_outlined,
                                size: 12.5,
                                color: AppColors.brownMuted,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _formatDate(order.orderDate),
                                style: AppStyles.bodySmall.copyWith(
                                  fontSize: 11.5,
                                  color: AppColors.darkBrown,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.person_outline_rounded,
                              size: 16,
                              color: AppColors.brownMuted,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                order.customerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppStyles.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(
                              Icons.chat_outlined,
                              size: 15,
                              color: AppColors.coralRedDark,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                order.customerPhone,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppStyles.bodySmall.copyWith(
                                  color: AppColors.darkBrown,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    CurrencyFormatter.formatRupiah(order.totalAmount),
                    style: AppStyles.titleLarge.copyWith(
                      fontSize: 16,
                      color: AppColors.coralRedDark,
                    ),
                  ),
                ],
              ),
              if (order.notes != null && order.notes!.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Catatan: ${order.notes!}',
                    style: AppStyles.bodySmall,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
