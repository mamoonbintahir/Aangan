import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/listing.dart';
import '../../data/providers.dart';
import 'market_providers.dart';
import 'report_sheet.dart';

class ListingDetailScreen extends ConsumerWidget {
  const ListingDetailScreen({super.key, required this.listingId});

  final String listingId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(listingDetailProvider(listingId));
    return async.when(
      loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
      error: (_, __) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(onRetry: () => ref.invalidate(listingDetailProvider(listingId))),
      ),
      data: (listing) => listing == null
          ? Scaffold(
              appBar: AppBar(),
              body: EmptyView(emoji: '🫥', title: context.tr('listing_not_found')),
            )
          : _ListingDetail(listing: listing),
    );
  }
}

class _ListingDetail extends ConsumerStatefulWidget {
  const _ListingDetail({required this.listing});
  final Listing listing;

  @override
  ConsumerState<_ListingDetail> createState() => _ListingDetailState();
}

class _ListingDetailState extends ConsumerState<_ListingDetail> {
  int _photoIndex = 0;

  Listing get l => widget.listing;
  // Phase 4: compare with the signed-in user's backend id.
  bool get _isOwn => l.sellerId == MockIds.currentUser;

  Future<void> _call() async {
    final ok = await launchUrl(Uri(scheme: 'tel', path: l.sellerPhone));
    if (!ok && mounted) showSnack(context, context.tr('err_cannot_open'), error: true);
  }

  Future<void> _whatsapp() async {
    final msg = context.trf('whatsapp_msg', {'title': l.title});
    final uri = Uri.parse(
        'https://wa.me/${PkPhone.whatsappDigits(l.sellerPhone)}?text=${Uri.encodeComponent(msg)}');
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) showSnack(context, context.tr('err_cannot_open'), error: true);
  }

  void _share() {
    Share.share('${l.title} — ${Fmt.pkr(l.price)} · ${l.city}\n${context.tr('shared_from_aangan')}');
  }

  Future<void> _blockSeller() async {
    final ok = await showConfirmDialog(
      context,
      title: context.tr('block_seller'),
      message: context.tr('block_seller_msg'),
      confirmLabel: context.tr('block'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    try {
      await ref.read(listingRepositoryProvider).blockSeller(l.sellerId);
      if (!mounted) return;
      invalidateListings(ref);
      showSnack(context, context.tr('seller_blocked'));
      context.pop();
    } catch (_) {
      if (mounted) showSnack(context, context.tr('error_message'), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final saved = ref.watch(savedIdsProvider.select((s) => s.contains(l.id)));
    final photos = l.photos;

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(tooltip: context.tr('share'), icon: const Icon(Icons.share_outlined), onPressed: _share),
          IconButton(
            tooltip: context.tr(saved ? 'unsave' : 'save'),
            icon: Icon(saved ? Icons.favorite : Icons.favorite_border,
                color: saved ? AppColors.error : null),
            onPressed: () async {
              try {
                final nowSaved = await ref.read(savedIdsProvider.notifier).toggle(l.id);
                if (context.mounted) showSnack(context, context.tr(nowSaved ? 'saved_ok' : 'removed_ok'));
              } catch (_) {
                if (context.mounted) showSnack(context, context.tr('error_message'), error: true);
              }
            },
          ),
          if (!_isOwn)
            PopupMenuButton<String>(
              onSelected: (v) {
                if (v == 'report') showReportSheet(context, ref, listingId: l.id);
                if (v == 'block') _blockSeller();
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'report', child: Text(context.tr('report_listing'))),
                PopupMenuItem(value: 'block', child: Text(context.tr('block_seller'))),
              ],
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          // Photos
          AspectRatio(
            aspectRatio: 4 / 3,
            child: photos.isEmpty
                ? AnimalAvatar(emoji: l.category.emoji, seed: l.id, radius: 0, emojiSize: 96, semanticLabel: l.title)
                : Stack(
                    children: [
                      PageView.builder(
                        itemCount: photos.length,
                        onPageChanged: (i) => setState(() => _photoIndex = i),
                        itemBuilder: (_, i) => AnimalAvatar(
                          emoji: l.category.emoji,
                          seed: l.id,
                          photo: photos[i],
                          radius: 0,
                          semanticLabel: '${l.title} ${i + 1}/${photos.length}',
                        ),
                      ),
                      if (photos.length > 1)
                        PositionedDirectional(
                          bottom: 10,
                          end: 12,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text('${_photoIndex + 1}/${photos.length}',
                                style: const TextStyle(color: Colors.white, fontSize: 12.5)),
                          ),
                        ),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (l.status == ListingStatus.sold)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: NoticeBanner(text: context.tr('listing_sold'), icon: Icons.sell_outlined),
                  ),
                Text(Fmt.pkr(l.price),
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.forest)),
                const SizedBox(height: 4),
                Text(l.title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(label: Text('${l.category.emoji} ${l.category.label(lang)}')),
                    if (l.breed != null) Chip(label: Text(l.breed!)),
                    if (l.type == ListingType.wanted) Chip(label: Text(context.tr('wanted'))),
                  ],
                ),
                const SizedBox(height: 12),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _InfoRow(icon: Icons.location_on_outlined, label: context.tr('city'), value: l.city),
                      if (l.age != null) _InfoRow(icon: Icons.cake_outlined, label: context.tr('age'), value: l.age!),
                      _InfoRow(icon: Icons.numbers, label: context.tr('quantity'), value: '${l.quantity}'),
                      _InfoRow(icon: Icons.schedule, label: context.tr('posted'), value: Fmt.date(l.createdAt)),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                NoticeBanner(text: context.tr('seller_provided_note')),
                if (l.description.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(context.tr('description'), style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 6),
                  Text(l.description, style: Theme.of(context).textTheme.bodyLarge),
                ],
                const SizedBox(height: 16),
                Text(context.tr('seller'), style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                AppCard(
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: AppColors.sage,
                        child: Text(l.sellerName.isEmpty ? '?' : l.sellerName[0],
                            style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.forestDark)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.sellerName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                            if (l.sellerSince != null)
                              Text(context.trf('member_since', {'date': Fmt.date(l.sellerSince!)}),
                                  style: Theme.of(context).textTheme.bodySmall),
                            // Honest status: no verification programme exists in V1.
                            Text(context.tr('seller_not_verified'), style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                NoticeBanner(text: context.tr('safety_tips'), kind: NoticeKind.warning, icon: Icons.shield_outlined),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: _isOwn
              ? Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: context.tr('edit'),
                        icon: Icons.edit_outlined,
                        variant: AppButtonVariant.secondary,
                        onPressed: () => context.push(Routes.editListing(l.id)),
                      ),
                    ),
                  ],
                )
              : l.status == ListingStatus.sold
                  ? const SizedBox.shrink()
                  : Row(
                      children: [
                        Expanded(
                          child: AppButton(
                            label: context.tr('call'),
                            icon: Icons.call_outlined,
                            variant: AppButtonVariant.secondary,
                            onPressed: _call,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: AppButton(
                            label: 'WhatsApp',
                            icon: Icons.chat_outlined,
                            onPressed: _whatsapp,
                          ),
                        ),
                      ],
                    ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.icon, required this.label, required this.value});
  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.textMuted),
          const SizedBox(width: 10),
          Text(label, style: const TextStyle(color: AppColors.textMuted)),
          const Spacer(),
          Flexible(
            child: Text(value,
                textAlign: TextAlign.end,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
