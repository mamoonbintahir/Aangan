import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Placeholder brand mark (courtyard arch + leaf) until the final logo asset.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 72, this.onDark = false});

  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Aangan',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: onDark ? AppColors.cream : AppColors.forest,
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        alignment: Alignment.center,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(Icons.home_outlined,
                size: size * 0.62, color: onDark ? AppColors.forest : AppColors.cream),
            Padding(
              padding: EdgeInsets.only(top: size * 0.14),
              child: Icon(Icons.eco,
                  size: size * 0.26, color: onDark ? AppColors.forest : AppColors.sage),
            ),
          ],
        ),
      ),
    );
  }
}
