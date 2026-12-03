import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/post.dart';
import '../../data/providers.dart';

class FeedState {
  const FeedState({
    this.items = const [],
    this.loading = false,
    this.loadingMore = false,
    this.hasMore = false,
    this.page = 0,
    this.error = false,
  });
  final List<Post> items;
  final bool loading;
  final bool loadingMore;
  final bool hasMore;
  final int page;
  final bool error;

  FeedState copyWith({List<Post>? items, bool? loading, bool? loadingMore, bool? hasMore, int? page, bool? error}) =>
      FeedState(
        items: items ?? this.items,
        loading: loading ?? this.loading,
        loadingMore: loadingMore ?? this.loadingMore,
        hasMore: hasMore ?? this.hasMore,
        page: page ?? this.page,
        error: error ?? this.error,
      );
}

class FeedController extends Notifier<FeedState> {
  @override
  FeedState build() {
    Future.microtask(refresh);
    return const FeedState(loading: true);
  }

  Future<void> refresh() async {
    state = state.copyWith(loading: true, error: false);
    try {
      final res = await ref.read(feedRepositoryProvider).feed();
      state = FeedState(items: res.items, hasMore: res.hasMore);
    } catch (_) {
      state = state.copyWith(loading: false, error: true);
    }
  }

  Future<void> loadMore() async {
    final s = state;
    if (s.loading || s.loadingMore || !s.hasMore) return;
    state = s.copyWith(loadingMore: true);
    try {
      final res = await ref.read(feedRepositoryProvider).feed(page: s.page + 1);
      state = s.copyWith(items: [...s.items, ...res.items], hasMore: res.hasMore, page: s.page + 1, loadingMore: false);
    } catch (_) {
      state = s.copyWith(loadingMore: false);
    }
  }

  void prepend(Post p) => state = state.copyWith(items: [p, ...state.items]);
  void replace(Post p) => state = state.copyWith(items: [for (final x in state.items) x.id == p.id ? p : x]);
  void remove(String id) => state = state.copyWith(items: state.items.where((p) => p.id != id).toList());
  void removeAuthor(String userId) =>
      state = state.copyWith(items: state.items.where((p) => p.authorId != userId).toList());

  /// Optimistic like toggle; reverts if the server call fails.
  Future<void> toggleLike(Post p) async {
    final liked = !p.likedByMe;
    replace(p.copyWith(likedByMe: liked, likeCount: p.likeCount + (liked ? 1 : -1)));
    try {
      final count = await ref.read(feedRepositoryProvider).setLiked(p.id, liked);
      final cur = state.items.where((x) => x.id == p.id).firstOrNull;
      if (cur != null) replace(cur.copyWith(likeCount: count, likedByMe: liked));
    } catch (_) {
      replace(p);
    }
  }
}

final feedProvider = NotifierProvider<FeedController, FeedState>(FeedController.new);
