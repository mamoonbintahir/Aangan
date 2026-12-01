import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../../core/config/app_config.dart';
import '../../data/providers.dart';
import '../auth/session_controller.dart';
import 'setup_progress.dart';

/// Optional location step. Declining is always fine — the city chosen
/// earlier is used instead.
///
/// "Allow" asks the OS for location once and picks the nearest supported city.
class LocationScreen extends ConsumerStatefulWidget {
  const LocationScreen({super.key});

  @override
  ConsumerState<LocationScreen> createState() => _LocationScreenState();
}

class _LocationScreenState extends ConsumerState<LocationScreen> {
  bool _saving = false;

  Future<void> _finish({required bool allow}) async {
    final user = ref.read(sessionProvider).user;
    if (user == null) return;
    setState(() => _saving = true);
    var city = user.city;
    var allowed = allow;
    if (allow && !AppConfig.useMocks) {
      try {
        city = await ref.read(locationServiceProvider).nearestCity();
        if (mounted) showSnack(context, context.trf('location_set', {'city': city}));
      } catch (e) {
        allowed = false;
        if (mounted) showSnack(context, context.trError(e), error: true);
      }
    }
    try {
      await ref.read(sessionProvider.notifier).updateUser(
            user.copyWith(locationAllowed: allowed, onboardingDone: true, city: city),
          );
      // Router redirect takes the user to Home.
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, context.tr('error_message'), error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final city = ref.watch(sessionProvider).user?.city ?? '';
    return Scaffold(
      appBar: AppBar(title: const SetupProgress(step: 3)),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(
                child: ExcludeSemantics(child: Text('📍', style: TextStyle(fontSize: 64))),
              ),
              const SizedBox(height: AppSpace.lg),
              Text(context.tr('location_title'), style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: AppSpace.sm),
              Text(context.tr('location_why'), style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: AppSpace.lg),
              NoticeBanner(text: context.trf('location_fallback', {'city': city})),
              const Spacer(),
              AppButton(
                label: context.tr('allow_location'),
                icon: Icons.my_location,
                loading: _saving,
                onPressed: () => _finish(allow: true),
              ),
              const SizedBox(height: AppSpace.sm),
              AppButton(
                label: context.tr('not_now'),
                variant: AppButtonVariant.text,
                onPressed: _saving ? null : () => _finish(allow: false),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
