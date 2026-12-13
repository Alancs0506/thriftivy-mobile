import 'package:flutter/material.dart';

import '../models/booking.dart';
import '../models/product.dart';
import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import 'booking_status_badge.dart';
import 'product_image_view.dart';

/// Kartu tampilan satu data booking beserta ringkasan produk terkait.
/// Menangani kondisi bila data produk sudah tidak tersedia secara aman.
class BookingCard extends StatelessWidget {
  final Booking booking;
  final Product? product;
  final VoidCallback? onTap;

  const BookingCard({
    super.key,
    required this.booking,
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
    final productCode =
        product?.productCode ?? 'ID produk: ${booking.productId}';
    final categoryLabel = product?.category ?? 'Thrift';
    final isProductMissing = product == null;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('booking_card_${booking.id}'),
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
                      booking.bookingCode,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppStyles.labelBadge.copyWith(
                        fontSize: 12,
                        color: AppColors.coralRedDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  BookingStatusBadge(status: booking.status),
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
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _buildSourceChip(booking.source),
                            _buildMetaChip(
                              Icons.calendar_today_outlined,
                              _formatDate(booking.bookingDate),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              Wrap(
                spacing: 14,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.person_outline_rounded,
                        size: 16,
                        color: AppColors.brownMuted,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          booking.customerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppStyles.bodyMedium.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.chat_outlined,
                        size: 15,
                        color: AppColors.coralRedDark,
                      ),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          booking.customerPhone,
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
              if (booking.notes != null &&
                  booking.notes!.trim().isNotEmpty) ...[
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
                    'Catatan: ${booking.notes!}',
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

  Widget _buildSourceChip(BookingSource source) {
    final isLive = source == BookingSource.tiktokLive;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.peachLight,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isLive ? Icons.live_tv_rounded : Icons.chat_bubble_outline_rounded,
            size: 13,
            color: AppColors.coralRedDark,
          ),
          const SizedBox(width: 5),
          Text(
            source.label,
            style: AppStyles.bodySmall.copyWith(
              fontSize: 11.5,
              color: AppColors.darkBrown,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaChip(IconData icon, String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12.5, color: AppColors.brownMuted),
          const SizedBox(width: 5),
          Text(
            label,
            style: AppStyles.bodySmall.copyWith(
              fontSize: 11.5,
              color: AppColors.darkBrown,
            ),
          ),
        ],
      ),
    );
  }
}
