import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/age_label.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/animal.dart';
import '../../data/providers.dart';
import '../breeding/breeding_section.dart';
import '../reminders/reminder_providers.dart';
import 'animal_providers.dart';

class AnimalDetailScreen extends ConsumerWidget {
  const AnimalDetailScreen({super.key, required this.animalId});

  final String animalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(animalProvider(animalId));
    return async.when(
      loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
      error: (_, __) => Scaffold(
        appBar: AppBar(),
        body: ErrorView(onRetry: () => ref.invalidate(animalProvider(animalId))),
      ),
      data: (a) => a == null
          ? Scaffold(appBar: AppBar(), body: EmptyView(emoji: '🫥', title: context.tr('not_found')))
          : _AnimalDetail(animal: a),
    );
  }
}

class _AnimalDetail extends ConsumerWidget {
  const _AnimalDetail({required this.animal});
  final Animal animal;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final ok = await showConfirmDialog(context,
        title: context.tr('delete_animal'),
        message: context.tr('delete_animal_msg'),
        confirmLabel: context.tr('delete'),
        destructive: true);
    if (!ok) return;
    try {
      await ref.read(animalRepositoryProvider).delete(animal.id);
      ref.invalidate(animalsProvider);
      if (context.mounted) {
        showSnack(context, context.tr('deleted'));
        context.pop();
      }
    } catch (_) {
      if (context.mounted) showSnack(context, context.tr('error_message'), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = context.lang;
    final a = animal;
    final now = DateTime.now();
    final reminders = (ref.watch(remindersProvider).valueOrNull ?? const [])
        .where((r) => r.animalId == a.id && !r.isDone(now))
        .toList();

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            actions: [
              IconButton(
                tooltip: context.tr('share_to_community'),
                icon: const Icon(Icons.ios_share),
                onPressed: () => context.push(Routes.newPost(animalId: a.id)),
              ),
              IconButton(
                tooltip: context.tr('edit'),
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => context.push(Routes.editAnimal(a.id)),
              ),
              IconButton(
                tooltip: context.tr('delete'),
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _delete(context, ref),
              ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: AnimalAvatar(
                emoji: a.category.emoji,
                seed: a.id,
                photo: a.photo,
                radius: 0,
                emojiSize: 110,
                semanticLabel: a.displayName(lang),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: SliverList.list(
              children: [
                Row(
                  children: [
                    Expanded(child: Text(a.displayName(lang), style: Theme.of(context).textTheme.headlineSmall)),
                    const Icon(Icons.lock_outline, size: 16, color: AppColors.textMuted),
                    const SizedBox(width: 4),
                    Text(context.tr('private'), style: Theme.of(context).textTheme.bodySmall),
                  ],
                ),
                const SizedBox(height: 12),
                // Quick actions
                Row(
                  children: [
                    _Action(
                      icon: Icons.auto_awesome,
                      label: context.tr('ask_ai_about'),
                      onTap: () => context.push(Routes.newChat(animalId: a.id)),
                    ),
                    const SizedBox(width: 10),
                    _Action(
                      icon: Icons.home_work_outlined,
                      label: context.tr('plan_housing'),
                      onTap: () => context.push(Routes.planner(categoryId: a.categoryId)),
                    ),
                    const SizedBox(width: 10),
                    _Action(
                      icon: Icons.alarm_add_outlined,
                      label: context.tr('add_reminder'),
                      onTap: () => context.push(Routes.reminders(animalId: a.id)),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                AppCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      _Row(context.tr('category'), '${a.category.emoji} ${a.category.label(lang)}'),
                      if (a.breed != null) _Row(context.tr('breed'), a.breed!),
                      _Row(context.tr('quantity'), '${a.quantity}'),
                      _Row(context.tr('sex'), context.tr('sex_${a.sex.name}')),
                      if (a.ageInMonths() != null)
                        _Row(context.tr('age'), ageLabel(context, a.ageInMonths()!))
                      else if (a.age != null)
                        _Row(context.tr('age'), a.age!),
                      if (a.birthDate != null) _Row(context.tr('dob'), Fmt.date(a.birthDate!)),
                      if (a.acquiredOn != null) _Row(context.tr('acquired'), Fmt.date(a.acquiredOn!)),
                    ],
                  ),
                ),
                if (a.ageInMonths() == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: AppCard(
                      color: AppColors.warningBg,
                      borderColor: AppColors.warningBg,
                      onTap: () => context.push(Routes.editAnimal(a.id)),
                      child: Text(context.tr('add_age_prompt')),
                    ),
                  ),
                const SizedBox(height: 16),
                BreedingSection(animal: a),
                Text(context.tr('notes'), style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                AppCard(
                  onTap: () => context.push(Routes.editAnimal(a.id)),
                  child: Text(
                    a.notes ?? context.tr('no_notes'),
                    style: a.notes == null
                        ? Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted)
                        : Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(child: Text(context.tr('reminders'), style: Theme.of(context).textTheme.titleMedium)),
                    TextButton(
                      onPressed: () => context.push(Routes.reminders(animalId: a.id)),
                      child: Text(context.tr('manage')),
                    ),
                  ],
                ),
                if (reminders.isEmpty)
                  Text(context.tr('no_reminders_animal'), style: Theme.of(context).textTheme.bodyMedium)
                else
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: Column(
                      children: [
                        for (final r in reminders)
                          ListTile(
                            leading: const Icon(Icons.alarm),
                            title: Text(r.title),
                            subtitle: Text(Fmt.dateTime(r.nextOccurrence(now))),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            child: Column(
              children: [
                Icon(icon, color: AppColors.forestDark),
                const SizedBox(height: 6),
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.forestDark)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: AppColors.textMuted)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }
}
