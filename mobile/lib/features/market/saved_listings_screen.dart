import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/widgets/state_views.dart';
import 'listing_card.dart';
import 'market_providers.dart';

class SavedListingsScreen extends ConsumerWidget {
  const SavedListingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(savedListingsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('saved_listings'))),
      body: async.when(
        loading: () => const LoadingView(),
        error: (_, __) => ErrorView(onRetry: () => ref.invalidate(savedListingsProvider)),
        data: (list) {
          if (list.isEmpty) {
            return EmptyView(
              emoji: '❤️',
              title: context.tr('no_saved'),
              message: context.tr('no_saved_sub'),
              actionLabel: context.tr('explore_market'),
              onAction: () => context.go(Routes.market),
            );
          }
          return LayoutBuilder(builder: (context, c) {
            final w = (c.maxWidth - 32 - 12) / 2;
            return GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                mainAxisExtent: w / 1.15 + MediaQuery.textScalerOf(context).scale(112),
              ),
              itemCount: list.length,
              itemBuilder: (_, i) => ListingCard(listing: list[i]),
            );
          });
        },
      ),
    );
  }
}
