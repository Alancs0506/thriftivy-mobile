import 'package:flutter/material.dart';
import '../models/product.dart';
import '../theme/app_styles.dart';

/// Badge status produk thrift (Available, Booked, Sold) yang reusable.
class ProductStatusBadge extends StatelessWidget {
  final ProductStatus status;

  const ProductStatusBadge({
    super.key,
    required this.status,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: status.backgroundColor,
        borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: status.textColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            status.label,
            style: AppStyles.labelBadge.copyWith(
              color: status.textColor,
            ),
          ),
        ],
      ),
    );
  }
}
