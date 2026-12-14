import 'package:flutter/material.dart';
import '../models/order.dart';
import '../theme/app_styles.dart';

/// Badge status pembayaran Order (Unpaid / Paid) yang terpisah dari status Order.
class PaymentStatusBadge extends StatelessWidget {
  final PaymentStatus status;

  const PaymentStatusBadge({
    super.key,
    required this.status,
  });

  IconData get _icon {
    switch (status) {
      case PaymentStatus.unpaid:
        return Icons.payments_outlined;
      case PaymentStatus.paid:
        return Icons.verified_outlined;
    }
  }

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
          Icon(_icon, size: 13, color: status.textColor),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: AppStyles.labelBadge.copyWith(color: status.textColor),
          ),
        ],
      ),
    );
  }
}
