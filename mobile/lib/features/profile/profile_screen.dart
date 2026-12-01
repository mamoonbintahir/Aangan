import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../auth/session_controller.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(context,
        title: context.tr('logout'), message: context.tr('logout_msg'), confirmLabel: context.tr('logout'));
    if (!ok) return;
    try {
      await ref.read(sessionProvider.notifier).logout();
    } catch (_) {
      if (context.mounted) showSnack(context, context.tr('error_message'), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    final lang = ref.watch(langProvider);

    Widget group(List<Widget> tiles) => Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: AppCard(padding: EdgeInsets.zero, child: Column(children: tiles)),
        );

    Widget tile(IconData icon, String key, VoidCallback onTap, {String? trailing}) => ListTile(
          leading: Icon(icon),
          title: Text(context.tr(key)),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (trailing != null)
                Text(trailing, style: Theme.of(context).textTheme.bodySmall),
              const Icon(Icons.chevron_right, color: AppColors.textMuted),
            ],
          ),
          onTap: onTap,
        );

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('nav_profile'))),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
            child: AppCard(
              onTap: () => context.push(Routes.editProfile),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.sage,
                    child: Text(
                      (user?.name.isNotEmpty ?? false) ? user!.name[0].toUpperCase() : '?',
                      style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: AppColors.forestDark),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(user?.name ?? '', style: Theme.of(context).textTheme.titleLarge),
                        Text(
                          user == null ? '' : PkPhone.display(user.phone),
                          textDirection: TextDirection.ltr,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        if (user?.city != null)
                          Text('📍 ${user!.city}', style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ),
                  const Icon(Icons.edit_outlined, color: AppColors.forest),
                ],
              ),
            ),
          ),
          group([
            tile(Icons.inventory_2_outlined, 'my_listings', () => context.push(Routes.myListings)),
            tile(Icons.favorite_border, 'saved_listings', () => context.push(Routes.saved)),
            tile(Icons.bookmarks_outlined, 'saved_designs', () => context.push(Routes.savedDesigns)),
            tile(Icons.pets_outlined, 'nav_animals', () => context.go(Routes.animals)),
            tile(Icons.alarm, 'reminders', () => context.push(Routes.reminders())),
            tile(Icons.chat_bubble_outline, 'ai_history', () => context.push(Routes.ai)),
          ]),
          group([
            tile(Icons.translate, 'language', () => context.push(Routes.languageSettings),
                trailing: lang == 'ur' ? 'اردو' : 'English'),
            tile(Icons.location_on_outlined, 'city', () => context.push(Routes.editProfile),
                trailing: user?.city),
            tile(Icons.notifications_none, 'notifications', () => context.push(Routes.notifications)),
            tile(Icons.privacy_tip_outlined, 'privacy', () => context.push(Routes.privacy)),
          ]),
          group([
            tile(Icons.help_outline, 'help_support', () => context.push(Routes.help)),
            tile(Icons.info_outline, 'about', () => context.push(Routes.about)),
          ]),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.error,
                side: const BorderSide(color: AppColors.error),
              ),
              onPressed: () => _logout(context, ref),
              icon: const Icon(Icons.logout),
              label: Text(context.tr('logout')),
            ),
          ),
        ],
      ),
    );
  }
}
