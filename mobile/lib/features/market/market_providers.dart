import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/catalog.dart';
import '../../data/models/app_user.dart';
import '../../data/models/listing.dart';
import '../../data/providers.dart';
import '../auth/session_controller.dart';

final listingQueryProvider = StateProvider<ListingQuery>((ref) => const ListingQuery());

class MarketFeedState {
  const MarketFeedState({
    this.items = const [],
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.page = 0,
    this.error,
  });

  final List<Listing> items;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final int page;
  final Object? error;
}

/// Paginated marketplace feed. Re-fetches whenever the query changes and
/// ignores stale responses.
class MarketFeedController extends Notifier<MarketFeedState> {
  static const pageSize = 10;
  int _request = 0;

  @override
  MarketFeedState build() {
    final query = ref.watch(listingQueryProvider);
    _loadFirst(query);
    return const MarketFeedState(loading: true);
  }

  Future<void> _loadFirst(ListingQuery query) async {
    final req = ++_request;
    try {
      final res = await ref.read(listingRepositoryProvider).search(query, pageSize: pageSize);
      if (req != _request) return;
      state = MarketFeedState(items: res.items, hasMore: res.hasMore);
    } catch (e) {
      if (req != _request) return;
      state = MarketFeedState(error: e);
    }
  }

  Future<void> refresh() => _loadFirst(ref.read(listingQueryProvider));

  Future<void> loadMore() async {
    final s = state;
    if (s.loading || s.loadingMore || !s.hasMore) return;
    final req = _request;
    state = MarketFeedState(items: s.items, hasMore: s.hasMore, page: s.page, loadingMore: true);
    try {
      final res = await ref
          .read(listingRepositoryProvider)
          .search(ref.read(listingQueryProvider), page: s.page + 1, pageSize: pageSize);
      if (req != _request) return;
      state = MarketFeedState(
        items: [...s.items, ...res.items],
        hasMore: res.hasMore,
        page: s.page + 1,
      );
    } catch (_) {
      if (req != _request) return;
      // Keep what we have; user can scroll again to retry.
      state = MarketFeedState(items: s.items, hasMore: s.hasMore, page: s.page);
    }
  }
}

final marketFeedProvider =
    NotifierProvider<MarketFeedController, MarketFeedState>(MarketFeedController.new);

final listingDetailProvider =
    FutureProvider.autoDispose.family<Listing?, String>((ref, id) {
  return ref.watch(listingRepositoryProvider).getById(id);
});

final myListingsProvider = FutureProvider.autoDispose<List<Listing>>((ref) {
  return ref.watch(listingRepositoryProvider).myListings();
});

final savedListingsProvider = FutureProvider.autoDispose<List<Listing>>((ref) {
  ref.watch(savedIdsProvider); // refresh when saves change
  return ref.watch(listingRepositoryProvider).savedListings();
});

final recommendedListingsProvider = FutureProvider.autoDispose<List<Listing>>((ref) {
  final user = ref.watch(sessionProvider).user;
  final group = switch (user?.interest) {
    Interest.birds => AnimalGroup.birds,
    Interest.livestock => AnimalGroup.livestock,
    _ => null,
  };
  return ref.watch(listingRepositoryProvider).recommended(group: group, city: user?.city);
});

class SavedIdsController extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    _load();
    return const {};
  }

  Future<void> _load() async {
    try {
      state = await ref.read(listingRepositoryProvider).savedIds();
    } catch (_) {/* keep empty; non-critical */}
  }

  /// Returns the new saved state.
  Future<bool> toggle(String id) async {
    // Optimistic update, reverted on failure.
    final before = state;
    final willSave = !before.contains(id);
    state = willSave ? {...before, id} : ({...before}..remove(id));
    try {
      final saved = await ref.read(listingRepositoryProvider).toggleSaved(id);
      state = saved ? {...state, id} : ({...state}..remove(id));
      return saved;
    } catch (_) {
      state = before;
      rethrow;
    }
  }
}

final savedIdsProvider = NotifierProvider<SavedIdsController, Set<String>>(SavedIdsController.new);

/// Call after creating/editing/deleting a listing so every list refreshes.
void invalidateListings(WidgetRef ref) {
  ref.invalidate(marketFeedProvider);
  ref.invalidate(myListingsProvider);
  ref.invalidate(recommendedListingsProvider);
  ref.invalidate(savedListingsProvider);
  ref.invalidate(listingDetailProvider);
}
