import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/state_views.dart';
import '../../data/catalog.dart';
import '../../data/models/listing.dart';
import 'filter_sheet.dart';
import 'listing_card.dart';
import 'market_providers.dart';

class MarketScreen extends ConsumerStatefulWidget {
  const MarketScreen({super.key});

  @override
  ConsumerState<MarketScreen> createState() => _MarketScreenState();
}

class _MarketScreenState extends ConsumerState<MarketScreen> {
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _search.text = ref.read(listingQueryProvider).text;
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
        ref.read(marketFeedProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onSearchChanged(String v) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      final q = ref.read(listingQueryProvider);
      ref.read(listingQueryProvider.notifier).state = q.withText(v);
    });
  }

  void _setGroup(AnimalGroup? group) {
    final q = ref.read(listingQueryProvider);
    ref.read(listingQueryProvider.notifier).state = ListingQuery(
      text: q.text,
      group: group,
      city: q.city,
      minPrice: q.minPrice,
      maxPrice: q.maxPrice,
      type: q.type,
      sort: q.sort,
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(listingQueryProvider);
    final feed = ref.watch(marketFeedProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('nav_market')),
        actions: [
          IconButton(
            tooltip: context.tr('my_listings'),
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: () => context.push(Routes.myListings),
          ),
          IconButton(
            tooltip: context.tr('saved'),
            icon: const Icon(Icons.favorite_border),
            onPressed: () => context.push(Routes.saved),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push(Routes.postListing),
        icon: const Icon(Icons.add),
        label: Text(context.tr('post_listing')),
      ),
      body: Column(
        children: [
          // Search + filter
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    onChanged: (v) {
                      setState(() {}); // toggles the clear button
                      _onSearchChanged(v);
                    },
                    textInputAction: TextInputAction.search,
                    decoration: InputDecoration(
                      hintText: context.tr('search_hint'),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: context.tr('clear'),
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _search.clear();
                                _onSearchChanged('');
                                setState(() {});
                              },
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Badge(
                  isLabelVisible: query.activeFilterCount > 0,
                  label: Text('${query.activeFilterCount}'),
                  child: IconButton.filledTonal(
                    tooltip: context.tr('filters'),
                    iconSize: 26,
                    padding: const EdgeInsets.all(12),
                    icon: const Icon(Icons.tune),
                    onPressed: () => showFilterSheet(context, ref),
                  ),
                ),
              ],
            ),
          ),
          // Quick group chips + sort
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                _GroupChip(label: context.tr('all'), selected: query.group == null && query.categoryId == null, onTap: () => _setGroup(null)),
                _GroupChip(label: '🦜 ${context.tr('birds')}', selected: query.group == AnimalGroup.birds, onTap: () => _setGroup(AnimalGroup.birds)),
                _GroupChip(label: '🐐 ${context.tr('livestock')}', selected: query.group == AnimalGroup.livestock, onTap: () => _setGroup(AnimalGroup.livestock)),
                const SizedBox(width: 4),
                _SortButton(sort: query.sort),
              ],
            ),
          ),
          Expanded(child: _buildFeed(context, feed, query)),
        ],
      ),
    );
  }

  Widget _buildFeed(BuildContext context, MarketFeedState feed, ListingQuery query) {
    if (feed.loading) return const LoadingView();
    if (feed.error != null) {
      return ErrorView(onRetry: () => ref.read(marketFeedProvider.notifier).refresh());
    }
    if (feed.items.isEmpty) {
      return EmptyView(
        emoji: '🔍',
        title: context.tr('no_listings'),
        message: context.tr('no_listings_sub'),
        actionLabel: query.activeFilterCount > 0 ? context.tr('clear_filters') : null,
        onAction: () => ref.read(listingQueryProvider.notifier).state = query.cleared(),
      );
    }
    return RefreshIndicator(
      onRefresh: () => ref.read(marketFeedProvider.notifier).refresh(),
      child: LayoutBuilder(builder: (context, constraints) {
        const spacing = 12.0;
        final cols = constraints.maxWidth >= 600 ? 3 : 2;
        final w = (constraints.maxWidth - 32 - spacing * (cols - 1)) / cols;
        final textBlock = MediaQuery.textScalerOf(context).scale(112);
        return CustomScrollView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: spacing,
                  mainAxisSpacing: spacing,
                  mainAxisExtent: w / 1.15 + textBlock,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => ListingCard(listing: feed.items[i]),
                  childCount: feed.items.length,
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                child: Center(
                  child: feed.loadingMore
                      ? const CircularProgressIndicator()
                      : feed.hasMore
                          ? const SizedBox.shrink()
                          : Text(context.tr('end_of_results'),
                              style: Theme.of(context).textTheme.bodySmall),
                ),
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _GroupChip extends StatelessWidget {
  const _GroupChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        selectedColor: AppColors.sage,
      ),
    );
  }
}

class _SortButton extends ConsumerWidget {
  const _SortButton({required this.sort});
  final ListingSort sort;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final labels = {
      ListingSort.newest: context.tr('sort_newest'),
      ListingSort.priceLow: context.tr('sort_price_low'),
      ListingSort.priceHigh: context.tr('sort_price_high'),
    };
    return PopupMenuButton<ListingSort>(
      tooltip: context.tr('sort'),
      initialValue: sort,
      onSelected: (s) {
        final q = ref.read(listingQueryProvider);
        ref.read(listingQueryProvider.notifier).state = q.withSort(s);
      },
      itemBuilder: (_) => [
        for (final e in labels.entries)
          PopupMenuItem(value: e.key, child: Text(e.value)),
      ],
      child: Chip(
        avatar: const Icon(Icons.sort, size: 18),
        label: Text(labels[sort]!),
      ),
    );
  }
}
