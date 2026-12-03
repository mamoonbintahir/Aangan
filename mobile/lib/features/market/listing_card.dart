import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/listing.dart';
import 'market_providers.dart';

/// Grid / carousel card: image, title, PKR price, city, category or breed.
class ListingCard extends ConsumerWidget {
  const ListingCard({super.key, required this.listing, this.width});

  final Listing listing;
  final double? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = context.lang;
    final saved = ref.watch(savedIdsProvider.select((s) => s.contains(listing.id)));
    final subtitle = listing.breed ?? listing.category.label(lang);

    return SizedBox(
      width: width,
      child: Material(
        color: AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: const BorderSide(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push(Routes.listing(listing.id)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The image takes the remaining height, so the card never overflows
              // whatever the screen width or the user's font size.
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimalAvatar(
                      label: listing.category.label(context.lang),
 asset: listing.category.imageAsset,
                      seed: listing.id,
                      photo: listing.photos.isEmpty ? null : listing.photos.first,
                      radius: 0,
                      semanticLabel: listing.title,
                    ),
                    if (listing.type == ListingType.wanted)
                      PositionedDirectional(
                        top: 8,
                        start: 8,
                        child: _Badge(text: context.tr('wanted')),
                      ),
                    PositionedDirectional(
                      top: 4,
                      end: 4,
                      child: _SaveButton(listingId: listing.id, saved: saved),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      Fmt.pkr(listing.price),
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.forest),
                    ),
                    const SizedBox(height: 2),
                    Text(listing.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 14, color: AppColors.textMuted),
                        const SizedBox(width: 2),
                        Expanded(
                          child: Text(listing.city,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall),
                        ),
                        Text(Fmt.relative(listing.createdAt),
                            style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.charcoal,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text,
          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
    );
  }
}

class _SaveButton extends ConsumerWidget {
  const _SaveButton({required this.listingId, required this.saved});
  final String listingId;
  final bool saved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return IconButton(
      tooltip: context.tr(saved ? 'unsave' : 'save'),
      style: IconButton.styleFrom(backgroundColor: Colors.white.withValues(alpha: 0.92)),
      icon: Icon(saved ? Icons.favorite : Icons.favorite_border,
          color: saved ? AppColors.error : AppColors.charcoal, size: 20),
      onPressed: () async {
        try {
          await ref.read(savedIdsProvider.notifier).toggle(listingId);
        } catch (_) {
          if (context.mounted) showSnack(context, context.tr('error_message'), error: true);
        }
      },
    );
  }
}
