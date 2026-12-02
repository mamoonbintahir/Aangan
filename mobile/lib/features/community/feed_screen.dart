import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/widgets/state_views.dart';
import 'community_providers.dart';
import 'post_card.dart';

/// Community feed: keepers share their birds and livestock, tips and news.
class FeedScreen extends ConsumerStatefulWidget {
  const FeedScreen({super.key});

  @override
  ConsumerState<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends ConsumerState<FeedScreen> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 400) {
        ref.read(feedProvider.notifier).loadMore();
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(feedProvider);
    final ctrl = ref.read(feedProvider.notifier);

    Widget body;
    if (s.loading && s.items.isEmpty) {
      body = const LoadingView();
    } else if (s.error && s.items.isEmpty) {
      body = ErrorView(onRetry: ctrl.refresh);
    } else if (s.items.isEmpty) {
      body = EmptyView(
        emoji: '🐾',
        title: context.tr('feed_empty'),
        message: context.tr('feed_empty_sub'),
        actionLabel: context.tr('new_post'),
        onAction: () => context.push(Routes.newPost()),
      );
    } else {
      body = RefreshIndicator(
        onRefresh: ctrl.refresh,
        child: ListView.separated(
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 96),
          itemCount: s.items.length + (s.loadingMore ? 1 : 0),
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (_, i) => i >= s.items.length
              ? const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
              : PostCard(post: s.items[i]),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('community'))),
      body: body,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'new_post',
        onPressed: () => context.push(Routes.newPost()),
        icon: const Icon(Icons.edit_outlined),
        label: Text(context.tr('new_post')),
      ),
    );
  }
}
