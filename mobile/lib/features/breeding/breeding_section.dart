import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/animal.dart';
import '../../data/models/breeding.dart';
import '../../data/reproduction.dart';
import 'breeding_providers.dart';

/// Births (livestock) or clutches (birds) for a female animal, with
/// averages and the expected date of the current pregnancy / clutch.
class BreedingSection extends ConsumerWidget {
  const BreedingSection({super.key, required this.animal});
  final Animal animal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final birds = animal.category.repro?.kind == BreedingKind.clutch;
    final title = context.tr(birds ? 'clutches_title' : 'births_title');

    if (!animal.isFemale && animal.sex != AnimalSex.mixed) {
      return const SizedBox.shrink();
    }
    if (animal.sex == AnimalSex.mixed) {
      // Pairs/groups: records belong to an individual female.
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Text(context.tr('breeding_needs_female'), style: Theme.of(context).textTheme.bodySmall),
      );
    }

    final async = ref.watch(breedingSummaryProvider(animal.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
            TextButton.icon(
              onPressed: () => context.push(Routes.addBreeding(animal.id)),
              icon: const Icon(Icons.add, size: 18),
              label: Text(context.tr(birds ? 'add_clutch' : 'add_cross')),
            ),
          ],
        ),
        async.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (_, __) => AppCard(
            onTap: () => ref.invalidate(breedingSummaryProvider(animal.id)),
            child: Text(context.tr('error_message')),
          ),
          data: (s) => _Body(animal: animal, summary: s),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.animal, required this.summary});
  final Animal animal;
  final BreedingSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary.stats;
    final clutch = summary.kind == BreedingKind.clutch;
    final repro = summary.repro;
    String avg(double? v) => v == null ? '–' : (v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            _Stat(value: '${s.completed}', label: context.tr(clutch ? 'stat_hatched' : 'stat_births')),
            const SizedBox(width: 8),
            _Stat(value: avg(s.avgYoung), label: context.tr(clutch ? 'stat_avg_chicks' : 'stat_avg_young')),
            const SizedBox(width: 8),
            if (clutch)
              _Stat(value: avg(s.avgEggs), label: context.tr('stat_avg_eggs'))
            else
              _Stat(value: '${s.totalYoung}', label: context.tr('stat_total_young')),
            if (clutch && s.hatchRate != null) ...[
              const SizedBox(width: 8),
              _Stat(value: '${s.hatchRate}%', label: context.tr('stat_hatch_rate')),
            ],
          ],
        ),
        if (repro != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              context.trf(clutch ? 'repro_info_clutch' : 'repro_info_birth', {
                'days': '${repro.days}',
                'min': '${repro.min}',
                'max': '${repro.max}',
                'ymin': '${repro.youngMin}',
                'ymax': '${repro.youngMax}',
              }),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        const SizedBox(height: 8),
        if (summary.records.isEmpty)
          AppCard(
            onTap: () => context.push(Routes.addBreeding(animal.id)),
            child: Text(context.tr(clutch ? 'no_clutches' : 'no_births'),
                style: const TextStyle(color: AppColors.textMuted)),
          )
        else
          for (var i = 0; i < summary.records.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: BreedingTile(
                record: summary.records[i],
                number: summary.records.length - i,
                onTap: () => context.push(Routes.editBreeding(animal.id), extra: summary.records[i]),
              ),
            ),
      ],
    );
  }
}

class BreedingTile extends StatelessWidget {
  const BreedingTile({super.key, required this.record, required this.number, this.onTap, this.animalName});
  final BreedingRecord record;
  final int number;
  final VoidCallback? onTap;
  final String? animalName;

  @override
  Widget build(BuildContext context) {
    final r = record;
    final clutch = r.kind == BreedingKind.clutch;
    final left = r.daysLeft();
    final headline = number > 0
        ? context.trf(clutch ? 'clutch_n' : 'birth_n', {'n': '$number'})
        : context.tr(clutch ? 'clutch_generic' : 'pregnancy_generic');
    final String detail;
    Color tone = AppColors.forestDark;

    switch (r.status) {
      case BreedingStatus.expecting:
        if (r.expectedDate == null) {
          detail = context.tr('expecting');
        } else if (left != null && left < 0) {
          tone = AppColors.error;
          detail = context.trf('overdue_by', {'n': '${-left}', 'date': Fmt.date(r.expectedDate!)});
        } else {
          tone = AppColors.warning;
          detail = context.trf(clutch ? 'hatch_expected' : 'delivery_expected',
              {'date': Fmt.date(r.expectedDate!), 'n': '${left ?? 0}'});
        }
      case BreedingStatus.done:
        detail = clutch
            ? context.trf('hatched_of', {'young': '${r.youngCount ?? 0}', 'eggs': '${r.eggs ?? '?'}'})
            : context.trf('young_born', {'n': '${r.youngCount ?? 0}'});
      case BreedingStatus.failed:
        tone = AppColors.textMuted;
        detail = context.tr(clutch ? 'clutch_failed' : 'birth_failed');
    }

    final sire = [
      if (r.method == BreedingMethod.ai) context.tr('method_ai'),
      if (r.sireName != null) r.sireName!,
      if (r.sireBreed != null) r.sireBreed!,
      if (r.semenCode != null) r.semenCode!,
    ].join(' · ');

    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          if (r.photos.isNotEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: AnimalAvatar(emoji: clutch ? '🥚' : '🍼', seed: r.id, photo: r.photos.first, size: 56, radius: 10, emojiSize: 24),
            )
          else
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: CircleAvatar(
                backgroundColor: AppColors.sage,
                child: Text(clutch ? '🥚' : (r.status == BreedingStatus.expecting ? '🤰' : '🍼')),
              ),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(animalName == null ? headline : '$animalName · $headline',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 2),
                Text(detail, style: TextStyle(color: tone, fontWeight: FontWeight.w600)),
                Text(
                  [
                    context.trf(clutch ? 'laid_on' : 'crossed_on', {'date': Fmt.date(r.startDate)}),
                    if (!clutch && sire.isNotEmpty) sire,
                  ].join('  •  '),
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          if (onTap != null) const Icon(Icons.chevron_right, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(color: AppColors.sage, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Column(
          children: [
            Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.forestDark)),
            Text(label, textAlign: TextAlign.center, maxLines: 2, style: const TextStyle(fontSize: 11.5)),
          ],
        ),
      ),
    );
  }
}
