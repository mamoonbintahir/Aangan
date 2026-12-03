import '../../core/widgets/animal_avatar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/providers.dart';
import 'planner_providers.dart';

class SavedDesignsScreen extends ConsumerWidget {
  const SavedDesignsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(savedDesignsProvider);
    final lang = context.lang;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('saved_designs'))),
      body: async.when(
        loading: () => const LoadingView(),
        error: (_, __) => ErrorView(onRetry: () => ref.invalidate(savedDesignsProvider)),
        data: (list) {
          if (list.isEmpty) {
            return EmptyView(
              title: context.tr('no_designs'),
              message: context.tr('no_designs_sub'),
              actionLabel: context.tr('space_planner'),
              onAction: () => context.push(Routes.planner()),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (_, i) {
              final d = list[i];
              return AppCard(
                padding: const EdgeInsets.all(12),
                onTap: () => context.push(Routes.design(d.id)),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.sage,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: AnimalAvatar(
                        label: d.input.category.label(lang),
                        asset: d.input.category.imageAsset,
                        seed: d.input.category.id,
                        size: 56,
                        radius: AppRadius.sm,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(d.title(lang), style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text('${d.input.city} · ${Fmt.date(d.createdAt)}',
                              style: Theme.of(context).textTheme.bodySmall),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('delete'),
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () async {
                        final ok = await showConfirmDialog(context,
                            title: context.tr('delete_design'),
                            message: context.tr('delete_design_msg'),
                            confirmLabel: context.tr('delete'),
                            destructive: true);
                        if (!ok) return;
                        await ref.read(plannerRepositoryProvider).delete(d.id);
                        ref.invalidate(savedDesignsProvider);
                      },
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
