import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/animal.dart';
import 'animal_providers.dart';

class AnimalsScreen extends ConsumerWidget {
  const AnimalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(animalsProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('nav_animals')),
        actions: [
          IconButton(
            tooltip: context.tr('reminders'),
            icon: const Icon(Icons.notifications_none),
            onPressed: () => context.push(Routes.reminders()),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.addAnimal),
        icon: const Icon(Icons.add),
        label: Text(context.tr('add_animal')),
      ),
      body: async.when(
        loading: () => const LoadingView(),
        error: (_, __) => ErrorView(onRetry: () => ref.invalidate(animalsProvider)),
        data: (list) {
          if (list.isEmpty) {
            return EmptyView(
              emoji: '🐾',
              title: context.tr('no_animals'),
              message: context.tr('no_animals_sub'),
              actionLabel: context.tr('add_animal'),
              onAction: () => context.push(Routes.addAnimal),
            );
          }
          return RefreshIndicator(
            onRefresh: () => ref.refresh(animalsProvider.future),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
              children: [
                Row(
                  children: [
                    const Icon(Icons.lock_outline, size: 16, color: AppColors.textMuted),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(context.tr('private_note'), style: Theme.of(context).textTheme.bodySmall),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: list.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.82 / MediaQuery.textScalerOf(context).scale(1),
                  ),
                  itemBuilder: (_, i) => _AnimalCard(animal: list[i]),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AnimalCard extends StatelessWidget {
  const _AnimalCard({required this.animal});
  final Animal animal;

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final a = animal;
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.animal(a.id)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: AnimalAvatar(
                  emoji: a.category.emoji,
                  seed: a.id,
                  photo: a.photo,
                  radius: 0,
                  emojiSize: 56,
                  semanticLabel: a.displayName(lang),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(a.displayName(lang),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                  Text(
                    [a.breed ?? a.category.label(lang), if (a.isGroup) '× ${a.quantity}'].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
