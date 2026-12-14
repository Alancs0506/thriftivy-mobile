import 'package:flutter/material.dart';
import '../models/order.dart';
import '../theme/app_styles.dart';

/// Badge status Order yang menampilkan warna, ikon, dan teks status dengan jelas.
/// Pending: kuning, Completed: hijau, Cancelled: merah.
class OrderStatusBadge extends StatelessWidget {
  final OrderStatus status;

  const OrderStatusBadge({
    super.key,
    required this.status,
  });

  Color get _textColor => status.textColor;

  Color get _backgroundColor => status.backgroundColor;

  IconData get _icon {
    switch (status) {
      case OrderStatus.pending:
        return Icons.schedule_rounded;
      case OrderStatus.completed:
        return Icons.check_circle_outline_rounded;
      case OrderStatus.cancelled:
        return Icons.cancel_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _backgroundColor,
        borderRadius: BorderRadius.circular(AppStyles.badgeRadius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_icon, size: 13, color: _textColor),
          const SizedBox(width: 5),
          Text(
            status.label,
            style: AppStyles.labelBadge.copyWith(color: _textColor),
          ),
        ],
      ),
    );
  }
}
