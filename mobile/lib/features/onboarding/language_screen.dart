import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/form_widgets.dart';
import '../auth/session_controller.dart';

class LanguageScreen extends ConsumerWidget {
  const LanguageScreen({super.key, this.fromSettings = false});

  final bool fromSettings;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(langProvider);
    final controller = ref.read(sessionProvider.notifier);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('language'))),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('choose_language'),
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: AppSpace.xl),
              SelectTile(
                emoji: '🇵🇰',
                title: 'اردو',
                subtitle: 'Urdu',
                selected: lang == 'ur',
                onTap: () => controller.setLanguage('ur'),
              ),
              const SizedBox(height: AppSpace.md),
              SelectTile(
                emoji: '🔤',
                title: 'English',
                subtitle: 'انگریزی',
                selected: lang == 'en',
                onTap: () => controller.setLanguage('en'),
              ),
              const Spacer(),
              AppButton(
                label: context.tr(fromSettings ? 'done' : 'continue'),
                onPressed: () async {
                  await controller.setLanguage(lang); // marks as chosen
                  if (!context.mounted) return;
                  if (fromSettings) {
                    context.pop();
                  } else {
                    context.push(Routes.login);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
