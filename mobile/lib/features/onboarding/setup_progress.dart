import 'package:flutter/material.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';

/// "Step 1 of 3" with a thin progress bar.
class SetupProgress extends StatelessWidget {
  const SetupProgress({super.key, required this.step, this.total = 3});

  final int step;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(context.trf('step_of', {'n': '$step', 'total': '$total'}),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        const SizedBox(width: AppSpace.md),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: step / total,
              minHeight: 6,
              backgroundColor: AppColors.border,
            ),
          ),
        ),
      ],
    );
  }
}
