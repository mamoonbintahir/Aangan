import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/app_user.dart';
import '../auth/session_controller.dart';
import 'setup_progress.dart';

class InterestScreen extends ConsumerStatefulWidget {
  const InterestScreen({super.key});

  @override
  ConsumerState<InterestScreen> createState() => _InterestScreenState();
}

class _InterestScreenState extends ConsumerState<InterestScreen> {
  Interest? _selected;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selected = ref.read(sessionProvider).user?.interest;
  }

  Future<void> _next() async {
    final user = ref.read(sessionProvider).user;
    if (_selected == null || user == null) return;
    setState(() => _saving = true);
    try {
      await ref.read(sessionProvider.notifier).updateUser(user.copyWith(interest: _selected));
      if (mounted) context.push(Routes.location);
    } catch (_) {
      if (mounted) showSnack(context, context.tr('error_message'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final options = [
      (Interest.birds, '🦜', context.tr('birds'), context.tr('interest_birds_sub')),
      (Interest.livestock, '🐐', context.tr('livestock'), context.tr('interest_livestock_sub')),
      (Interest.both, '🏡', context.tr('both'), context.tr('interest_both_sub')),
    ];
    return Scaffold(
      appBar: AppBar(title: const SetupProgress(step: 2)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(AppSpace.xl),
          children: [
            Text(context.tr('interest_title'), style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: AppSpace.xl),
            for (final o in options) ...[
              SelectTile(
                emoji: o.$2,
                title: o.$3,
                subtitle: o.$4,
                selected: _selected == o.$1,
                onTap: () => setState(() => _selected = o.$1),
              ),
              const SizedBox(height: AppSpace.md),
            ],
            const SizedBox(height: AppSpace.xl),
            AppButton(
              label: context.tr('continue'),
              loading: _saving,
              onPressed: _selected == null ? null : _next,
            ),
          ],
        ),
      ),
    );
  }
}
