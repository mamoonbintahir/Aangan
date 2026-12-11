import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import 'brand_mark.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(const Duration(milliseconds: 1200), () {
      // The router redirect decides: welcome, setup or home.
      if (mounted) context.go(Routes.home);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.forest,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const BrandMark(size: 96, onDark: true),
            const SizedBox(height: AppSpace.lg),
            const Text('Aangan',
                style: TextStyle(
                    color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
            const Text('آنگن',
                style: TextStyle(color: AppColors.sage, fontSize: 22)),
            const SizedBox(height: AppSpace.md),
            Text(context.tr('tagline'),
                style: const TextStyle(color: AppColors.sage, fontSize: 14)),
          ],
        ),
      ),
    );
  }
}
