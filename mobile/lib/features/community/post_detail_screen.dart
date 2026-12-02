import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/post.dart';
import '../../data/providers.dart';
import 'community_providers.dart';
import 'post_card.dart';

final _postProvider = FutureProvider.autoDispose.family<Post?, String>((ref, id) {
  return ref.watch(feedRepositoryProvider).post(id);
});

final _commentsProvider = FutureProvider.autoDispose.family<List<PostComment>, String>((ref, id) {
  return ref.watch(feedRepositoryProvider).comments(id);
});

class PostDetailScreen extends ConsumerStatefulWidget {
  const PostDetailScreen({super.key, required this.postId});
  final String postId;

  @override
  ConsumerState<PostDetailScreen> createState() => _PostDetailScreenState();
}

class _PostDetailScreenState extends ConsumerState<PostDetailScreen> {
  final _comment = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _send(Post post) async {
    final text = _comment.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref.read(feedRepositoryProvider).addComment(post.id, text);
      _comment.clear();
      ref.invalidate(_commentsProvider(post.id));
      ref.read(feedProvider.notifier).replace(post.copyWith(commentCount: post.commentCount + 1));
      if (mounted) FocusScope.of(context).unfocus();
    } catch (e) {
      if (mounted) showSnack(context, context.trError(e), error: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _deleteComment(Post post, PostComment c) async {
    try {
      await ref.read(feedRepositoryProvider).deleteComment(c.id);
      ref.invalidate(_commentsProvider(post.id));
      ref.read(feedProvider.notifier).replace(post.copyWith(commentCount: (post.commentCount - 1).clamp(0, 1 << 30)));
    } catch (_) {
      if (mounted) showSnack(context, context.tr('error_message'), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Prefer the live copy from the feed (keeps likes in sync).
    final fromFeed = ref.watch(feedProvider.select((s) => s.items.where((p) => p.id == widget.postId).firstOrNull));
    final async = ref.watch(_postProvider(widget.postId));
    final post = fromFeed ?? async.valueOrNull;

    if (post == null) {
      return Scaffold(
        appBar: AppBar(),
        body: async.isLoading
            ? const LoadingView()
            : async.hasError
                ? ErrorView(onRetry: () => ref.invalidate(_postProvider(widget.postId)))
                : EmptyView(emoji: '🫥', title: context.tr('not_found')),
      );
    }
    final comments = ref.watch(_commentsProvider(post.id));

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('post'))),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
                PostCard(post: post, inDetail: true),
                const SizedBox(height: 16),
                Text(context.tr('comments'), style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                comments.when(
                  loading: () => const Center(child: Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator())),
                  error: (_, __) => TextButton(
                    onPressed: () => ref.invalidate(_commentsProvider(post.id)),
                    child: Text(context.tr('retry')),
                  ),
                  data: (list) => list.isEmpty
                      ? Text(context.tr('no_comments'), style: const TextStyle(color: AppColors.textMuted))
                      : Column(
                          children: [
                            for (final c in list)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: AppColors.sage,
                                  child: Text(c.authorName.isEmpty ? '?' : c.authorName[0].toUpperCase()),
                                ),
                                title: Text('${c.authorName} · ${Fmt.relative(c.createdAt)}',
                                    style: Theme.of(context).textTheme.bodySmall),
                                subtitle: Text(c.text, style: Theme.of(context).textTheme.bodyLarge),
                                trailing: c.mine
                                    ? IconButton(
                                        tooltip: context.tr('delete'),
                                        icon: const Icon(Icons.delete_outline, size: 20),
                                        onPressed: () => _deleteComment(post, c),
                                      )
                                    : null,
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _comment,
                      maxLength: 1000,
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(hintText: context.tr('write_comment'), counterText: ''),
                    ),
                  ),
                  IconButton(
                    tooltip: context.tr('send'),
                    onPressed: _sending ? null : () => _send(post),
                    icon: _sending
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.send, color: AppColors.forest),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
