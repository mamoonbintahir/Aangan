import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/listing.dart';
import '../../data/providers.dart';
import 'market_providers.dart';

class MyListingsScreen extends ConsumerWidget {
  const MyListingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myListingsProvider);
    final tabs = [ListingStatus.active, ListingStatus.draft, ListingStatus.sold];
    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.tr('my_listings')),
          bottom: TabBar(
            labelColor: AppColors.forest,
            indicatorColor: AppColors.forest,
            tabs: [for (final t in tabs) Tab(text: context.tr('status_${t.name}'))],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => context.push(Routes.postListing),
          label: Text(context.tr('post_listing')),
        ),
        body: async.when(
          loading: () => const LoadingView(),
          error: (_, __) => ErrorView(onRetry: () => ref.invalidate(myListingsProvider)),
          data: (all) => TabBarView(
            children: [
              for (final t in tabs)
                _StatusList(
                  items: all.where((l) => l.status == t).toList(),
                  status: t,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusList extends ConsumerWidget {
  const _StatusList({required this.items, required this.status});
  final List<Listing> items;
  final ListingStatus status;

  Future<void> _markSold(BuildContext context, WidgetRef ref, Listing l) async {
    final ok = await showConfirmDialog(context,
        title: context.tr('mark_sold'), message: context.tr('mark_sold_msg'), confirmLabel: context.tr('mark_sold'));
    if (!ok) return;
    try {
      await ref.read(listingRepositoryProvider).markSold(l.id);
      invalidateListings(ref);
      if (context.mounted) showSnack(context, context.tr('marked_sold'));
    } catch (_) {
      if (context.mounted) showSnack(context, context.tr('error_message'), error: true);
    }
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Listing l) async {
    final ok = await showConfirmDialog(context,
        title: context.tr('delete_listing'),
        message: context.tr('delete_listing_msg'),
        confirmLabel: context.tr('delete'),
        destructive: true);
    if (!ok) return;
    try {
      await ref.read(listingRepositoryProvider).delete(l.id);
      invalidateListings(ref);
      if (context.mounted) showSnack(context, context.tr('deleted'));
    } catch (_) {
      if (context.mounted) showSnack(context, context.tr('error_message'), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (items.isEmpty) {
      return EmptyView(
        title: context.tr('no_${status.name}_listings'),
        actionLabel: status == ListingStatus.active ? context.tr('post_listing') : null,
        onAction: () => context.push(Routes.postListing),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, i) {
        final l = items[i];
        return AppCard(
          padding: const EdgeInsets.all(10),
          onTap: () => status == ListingStatus.draft
              ? context.push(Routes.editListing(l.id))
              : context.push(Routes.listing(l.id)),
          child: Row(
            children: [
              AnimalAvatar(
                label: l.category.label(context.lang),
 asset: l.category.imageAsset,
                seed: l.id,
                photo: l.photos.isEmpty ? null : l.photos.first,
                size: 72,
                radius: AppRadius.sm,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(Fmt.pkr(l.price), style: const TextStyle(color: AppColors.forest, fontWeight: FontWeight.w700)),
                    Text('${l.city} · ${Fmt.date(l.createdAt)}', style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: context.tr('more'),
                onSelected: (v) {
                  switch (v) {
                    case 'edit':
                      context.push(Routes.editListing(l.id));
                    case 'sold':
                      _markSold(context, ref, l);
                    case 'delete':
                      _delete(context, ref, l);
                  }
                },
                itemBuilder: (_) => [
                  if (status != ListingStatus.sold)
                    PopupMenuItem(value: 'edit', child: Text(context.tr('edit'))),
                  if (status == ListingStatus.active)
                    PopupMenuItem(value: 'sold', child: Text(context.tr('mark_sold'))),
                  PopupMenuItem(value: 'delete', child: Text(context.tr('delete'))),
                ],
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text(context.tr('more'), style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
