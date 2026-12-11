import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/age_label.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/catalog.dart';
import '../../data/models/post.dart';
import '../../data/providers.dart';
import '../market/report_sheet.dart';
import 'community_providers.dart';

class PostCard extends ConsumerWidget {
  const PostCard({super.key, required this.post, this.inDetail = false});
  final Post post;
  final bool inDetail;

  Future<void> _menu(BuildContext context, WidgetRef ref, String action) async {
    final feed = ref.read(feedProvider.notifier);
    switch (action) {
      case 'delete':
        final ok = await showConfirmDialog(context,
            title: context.tr('delete_post'),
            message: context.tr('delete_post_msg'),
            confirmLabel: context.tr('delete'),
            destructive: true);
        if (!ok) return;
        try {
          await ref.read(feedRepositoryProvider).delete(post.id);
          feed.remove(post.id);
          if (context.mounted) {
            showSnack(context, context.tr('deleted'));
            if (inDetail) context.pop();
          }
        } catch (_) {
          if (context.mounted) showSnack(context, context.tr('error_message'), error: true);
        }
      case 'report':
        await showReportSheet(context, ref, postId: post.id);
      case 'block':
        final ok = await showConfirmDialog(context,
            title: context.trf('block_user', {'name': post.authorName}),
            message: context.tr('block_user_msg'),
            confirmLabel: context.tr('block'),
            destructive: true);
        if (!ok) return;
        try {
          await ref.read(feedRepositoryProvider).blockUser(post.authorId);
          feed.removeAuthor(post.authorId);
          if (context.mounted) {
            showSnack(context, context.tr('user_blocked'));
            if (inDetail) context.pop();
          }
        } catch (_) {
          if (context.mounted) showSnack(context, context.tr('error_message'), error: true);
        }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = post;
    final initial = p.authorName.trim().isEmpty ? '?' : p.authorName.trim()[0].toUpperCase();

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: inDetail ? null : () => context.push(Routes.post(p.id)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 0, 4),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.sage,
                  child: Text(initial, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.forestDark)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.authorName, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        [if (p.authorCity != null) p.authorCity!, Fmt.relative(p.createdAt)].join(' · '),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  tooltip: context.tr('more'),
                  onSelected: (a) => _menu(context, ref, a),
                  itemBuilder: (_) => [
                    if (p.mine) PopupMenuItem(value: 'delete', child: Text(context.tr('delete'))),
                    if (!p.mine) PopupMenuItem(value: 'report', child: Text(context.tr('report_post'))),
                    if (!p.mine)
                      PopupMenuItem(value: 'block', child: Text(context.trf('block_user', {'name': p.authorName}))),
                  ],
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Text(context.tr('more'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
          if (p.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Text(
                p.text,
                maxLines: inDetail ? null : 6,
                overflow: inDetail ? null : TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
          if (p.photos.isNotEmpty) _Photos(photos: p.photos, seed: p.id),
          if (p.animal != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: SharedAnimalCard(animal: p.animal!),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => ref.read(feedProvider.notifier).toggleLike(p),
                  child: Text(
                    '${context.tr(p.likedByMe ? 'liked' : 'like')} · ${p.likeCount}',
                    style: TextStyle(
                      color: p.likedByMe ? AppColors.error : AppColors.charcoal,
                      fontWeight: p.likedByMe ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: inDetail ? null : () => context.push(Routes.post(p.id)),
                  child: Text('${context.tr('comments')} · ${p.commentCount}', style: const TextStyle(color: AppColors.charcoal)),
                ),
                const Spacer(),
                TextButton(onPressed: () => Share.share(
                    '${p.authorName}: ${p.text}\n${context.tr('shared_from_aangan')}',
                  ), child: Text(context.tr('share'))),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Photos extends StatefulWidget {
  const _Photos({required this.photos, required this.seed});
  final List<String> photos;
  final String seed;

  @override
  State<_Photos> createState() => _PhotosState();
}

class _PhotosState extends State<_Photos> {
  int _page = 0;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 4 / 3,
      child: Stack(
        children: [
          PageView.builder(
            itemCount: widget.photos.length,
            onPageChanged: (i) => setState(() => _page = i),
            itemBuilder: (_, i) => AnimalAvatar(
              seed: '${widget.seed}$i',
              photo: widget.photos[i],
              radius: 0,
            ),
          ),
          if (widget.photos.length > 1)
            PositionedDirectional(
              top: 8,
              end: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
                child: Text('${_page + 1}/${widget.photos.length}', style: const TextStyle(color: Colors.white)),
              ),
            ),
        ],
      ),
    );
  }
}

/// Compact card for an animal shared from someone's collection.
class SharedAnimalCard extends StatelessWidget {
  const SharedAnimalCard({super.key, required this.animal});
  final SharedAnimal animal;

  @override
  Widget build(BuildContext context) {
    final a = animal;
    final cat = Catalog.byId(a.categoryId);
    final lang = context.lang;
    final b = a.birthDate;
    int? months;
    if (b != null) {
      final n = DateTime.now();
      months = (n.year - b.year) * 12 + n.month - b.month - (n.day < b.day ? 1 : 0);
      if (months < 0) months = 0;
    }
    final clutch = a.kind == 'clutch';
    final facts = [
      if (a.breed != null) a.breed!,
      if (a.sex != null && a.sex != 'unknown') context.tr('sex_${a.sex}'),
      if (months != null) ageLabel(context, months),
      if (a.quantity > 1) '× ${a.quantity}',
    ];

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: AppColors.cream, borderRadius: BorderRadius.circular(AppRadius.sm)),
      child: Row(
        children: [
          AnimalAvatar(label: cat.label(lang), asset: cat.imageAsset, seed: a.categoryId, photo: a.photo, size: 52, radius: 10),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(a.name ?? cat.label(lang), style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(facts.join(' · '), style: Theme.of(context).textTheme.bodySmall),
                if (a.births > 0)
                  Text(
                    context.trf(clutch ? 'shared_clutches' : 'shared_births', {
                      'n': '${a.births}',
                      'avg': a.avgYoung == null ? '–' : a.avgYoung!.toStringAsFixed(1),
                    }),
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.forestDark),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
