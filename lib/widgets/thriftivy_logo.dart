import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_styles.dart';
import '../utils/app_constants.dart';

/// Menampilkan logo resmi Thriftivy dari asset project.
/// Jika file logo asli belum ditambahkan ke [AppConstants.logoAssetPath],
/// widget menampilkan frame placeholder sederhana tanpa membuat logo palsu.
class ThriftivyLogo extends StatelessWidget {
  final double size;

  const ThriftivyLogo({super.key, this.size = 48});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.peach, width: 1.2),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.asset(
        AppConstants.logoAssetPath,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stackTrace) {
          return Tooltip(
            message:
                'Logo asli belum ditambahkan ke ${AppConstants.logoAssetPath}',
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.image_outlined,
                        size: size * 0.42,
                        color: AppColors.coralRed,
                      ),
                      if (size >= 42) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Logo',
                          style: AppStyles.labelBadge.copyWith(
                            fontSize: 9,
                            color: AppColors.brownMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
