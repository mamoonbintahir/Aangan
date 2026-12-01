import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_button.dart';
import 'brand_mark.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final features = [
      ('🛒', context.tr('welcome_f1')),
      ('🐐', context.tr('welcome_f2')),
      ('🎙️', context.tr('welcome_f3')),
      ('🏡', context.tr('welcome_f4')),
    ];
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: AppSpace.xl),
              const BrandMark(size: 64),
              const SizedBox(height: AppSpace.xl),
              Text(context.tr('welcome_title'),
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppSpace.sm),
              Text(context.tr('tagline'),
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge
                      ?.copyWith(color: AppColors.textMuted)),
              const SizedBox(height: AppSpace.xl),
              for (final f in features)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.md),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppColors.sage,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                        ),
                        child: ExcludeSemantics(
                            child: Text(f.$1, style: const TextStyle(fontSize: 24))),
                      ),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                          child: Text(f.$2, style: Theme.of(context).textTheme.bodyLarge)),
                    ],
                  ),
                ),
            ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.md),
              AppButton(
                label: context.tr('get_started'),
                icon: Icons.arrow_forward,
                onPressed: () => context.push(Routes.language),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
