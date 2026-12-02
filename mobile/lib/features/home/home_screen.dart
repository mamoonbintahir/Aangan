import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/app_card.dart';
import '../../data/models/weather.dart';
import '../../data/models/animal.dart';
import '../auth/session_controller.dart';
import '../breeding/breeding_providers.dart';
import '../breeding/breeding_section.dart';
import '../market/listing_card.dart';
import '../market/market_providers.dart';
import '../my_animals/animal_providers.dart';
import '../reminders/notification_sync.dart';
import '../reminders/reminder_providers.dart';
import 'weather_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  String _greetingKey() {
    final h = DateTime.now().hour;
    if (h < 12) return 'good_morning';
    if (h < 17) return 'good_afternoon';
    return 'good_evening';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(sessionProvider).user;
    final weather = ref.watch(myWeatherProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(myWeatherProvider);
            ref.invalidate(animalsProvider);
            ref.invalidate(remindersProvider);
            ref.invalidate(recommendedListingsProvider);
            ref.invalidate(upcomingBreedingProvider);
          },
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpace.xl),
            children: [
              // Greeting
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(context.tr(_greetingKey()),
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: AppColors.textMuted)),
                          Text(user?.firstName ?? '',
                              style: Theme.of(context).textTheme.headlineSmall),
                        ],
                      ),
                    ),
                    weather.maybeWhen(
                      data: (w) => w == null
                          ? const SizedBox.shrink()
                          : InkWell(
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                              onTap: () => context.push(Routes.weather),
                              child: _WeatherChip(info: w),
                            ),
                      orElse: () => const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),

              // Ask Aangan AI
              const Padding(
                padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: _AskAiCard(),
              ),

              // Shortcuts
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Row(
                  children: [
                    _Shortcut(emoji: '🛒', label: context.tr('nav_market'), onTap: () => context.go(Routes.market)),
                    _Shortcut(emoji: '🐐', label: context.tr('nav_animals'), onTap: () => context.go(Routes.animals)),
                    _Shortcut(emoji: '🏡', label: context.tr('space_planner_short'), onTap: () => context.push(Routes.planner())),
                    _Shortcut(emoji: '❤️', label: context.tr('saved'), onTap: () => context.push(Routes.saved)),
                  ],
                ),
              ),

              // Weather-aware suggestion (only when relevant)
              weather.maybeWhen(
                data: (w) => w?.tip == null
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                        child: _WeatherTipCard(info: w!),
                      ),
                orElse: () => const SizedBox.shrink(),
              ),

              const _NotificationBootstrap(),
              const _UpcomingBreeding(),
              const _AnimalsPreview(),
              const _RemindersPreview(),
              const _RecommendedListings(),
            ],
          ),
        ),
      ),
    );
  }
}

class _AskAiCard extends StatelessWidget {
  const _AskAiCard();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.forest,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(Routes.newChat()),
        child: Padding(
          padding: const EdgeInsets.all(AppSpace.lg),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('ask_ai'),
                        style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(context.tr('ask_ai_sub'),
                        style: const TextStyle(color: AppColors.sage, fontSize: 14, height: 1.4)),
                    const SizedBox(height: AppSpace.md),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.chat_bubble_outline, color: Colors.white, size: 18),
                          const SizedBox(width: 8),
                          Text(context.tr('type_question'),
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Semantics(
                button: true,
                label: context.tr('ask_by_voice'),
                child: Material(
                  color: AppColors.cream,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => context.push(Routes.newChat(voice: true)),
                    child: const Padding(
                      padding: EdgeInsets.all(18),
                      child: Icon(Icons.mic, color: AppColors.forest, size: 32),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Shortcut extends StatelessWidget {
  const _Shortcut({required this.emoji, required this.label, required this.onTap});
  final String emoji;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Column(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.white,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Text(emoji, style: const TextStyle(fontSize: 26)),
                ),
                const SizedBox(height: 6),
                Text(label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _WeatherChip extends StatelessWidget {
  const _WeatherChip({required this.info});
  final WeatherInfo info;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${info.city} ${info.tempC}°C ${context.tr(info.condition.l10nKey)}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppColors.mutedBlue,
          borderRadius: BorderRadius.circular(AppRadius.lg),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(info.condition.emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 6),
            Text('${info.tempC}°', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            const SizedBox(width: 6),
            Text(info.city, style: const TextStyle(fontSize: 13)),
          ],
        ),
      ),
    );
  }
}

class _WeatherTipCard extends StatelessWidget {
  const _WeatherTipCard({required this.info});
  final WeatherInfo info;

  @override
  Widget build(BuildContext context) {
    final tip = info.tip!;
    final (emoji, title, body) = switch (tip) {
      WeatherTip.heat => ('🌡️', 'tip_heat_title', 'tip_heat_body'),
      WeatherTip.rain => ('🌧️', 'tip_rain_title', 'tip_rain_body'),
      WeatherTip.cold => ('❄️', 'tip_cold_title', 'tip_cold_body'),
    };
    return AppCard(
      color: AppColors.warningBg,
      borderColor: AppColors.warningBg,
      onTap: () => context.push(Routes.newChat()),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(emoji, style: const TextStyle(fontSize: 28)),
          const SizedBox(width: AppSpace.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr(title), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const SizedBox(height: 2),
                Text(context.tr(body), style: Theme.of(context).textTheme.bodyMedium),
                if (info.isDemo)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(context.tr('demo_weather'), style: Theme.of(context).textTheme.bodySmall),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimalsPreview extends ConsumerWidget {
  const _AnimalsPreview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final animals = ref.watch(animalsProvider);
    final lang = context.lang;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: context.tr('nav_animals'),
          action: context.tr('see_all'),
          onAction: () => context.go(Routes.animals),
        ),
        SizedBox(
          // Room for the photo plus one line of (scalable) text.
          height: 110 + MediaQuery.textScalerOf(context).scale(36),
          child: animals.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(child: Text(context.tr('error_message'))),
            data: (list) => ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final a in list)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 12),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      onTap: () => context.push(Routes.animal(a.id)),
                      child: SizedBox(
                        width: 92,
                        child: Column(
                          children: [
                            AnimalAvatar(
                              emoji: a.category.emoji,
                              seed: a.id,
                              photo: a.photo,
                              size: 88,
                              emojiSize: 38,
                              semanticLabel: a.displayName(lang),
                            ),
                            const SizedBox(height: 6),
                            Text(a.displayName(lang),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ),
                    ),
                  ),
                // Add tile
                InkWell(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  onTap: () => context.push(Routes.addAnimal),
                  child: SizedBox(
                    width: 92,
                    child: Column(
                      children: [
                        Container(
                          width: 88,
                          height: 88,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                            border: Border.all(color: AppColors.forest, width: 1.4),
                          ),
                          child: const Icon(Icons.add, color: AppColors.forest, size: 32),
                        ),
                        const SizedBox(height: 6),
                        Text(context.tr('add'),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RemindersPreview extends ConsumerWidget {
  const _RemindersPreview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upcoming = ref.watch(upcomingRemindersProvider);
    final list = upcoming.valueOrNull ?? const [];
    if (list.isEmpty) return const SizedBox.shrink();
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: context.tr('reminders'),
          action: context.tr('see_all'),
          onAction: () => context.push(Routes.reminders()),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (final r in list.take(3))
                  ListTile(
                    leading: const Icon(Icons.notifications_active_outlined),
                    title: Text(r.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    subtitle: Text(Fmt.dateTime(r.nextOccurrence(now))),
                    onTap: () => context.push(Routes.reminders()),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _RecommendedListings extends ConsumerWidget {
  const _RecommendedListings();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listings = ref.watch(recommendedListingsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: context.tr('recommended'),
          action: context.tr('see_all'),
          onAction: () => context.go(Routes.market),
        ),
        SizedBox(
          height: 268,
          child: listings.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(
              child: TextButton(
                onPressed: () => ref.invalidate(recommendedListingsProvider),
                child: Text(context.tr('retry')),
              ),
            ),
            data: (list) => ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: list.length,
              separatorBuilder: (_, __) => const SizedBox(width: 12),
              itemBuilder: (_, i) => ListingCard(listing: list[i], width: 170),
            ),
          ),
        ),
      ],
    );
  }
}

/// Schedules on-device reminder/due-date alerts once per app start.
class _NotificationBootstrap extends ConsumerStatefulWidget {
  const _NotificationBootstrap();

  @override
  ConsumerState<_NotificationBootstrap> createState() => _NotificationBootstrapState();
}

class _NotificationBootstrapState extends ConsumerState<_NotificationBootstrap> {
  static bool _done = false;

  @override
  void initState() {
    super.initState();
    if (!_done) {
      _done = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) syncLocalNotifications(ref);
      });
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// Expected births / hatches in the next weeks.
class _UpcomingBreeding extends ConsumerWidget {
  const _UpcomingBreeding();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(upcomingBreedingProvider).valueOrNull ?? const [];
    if (list.isEmpty) return const SizedBox.shrink();
    final animals = ref.watch(animalsProvider).valueOrNull ?? const <Animal>[];
    final lang = context.lang;
    String? nameOf(String id) {
      for (final a in animals) {
        if (a.id == id) return a.displayName(lang);
      }
      return null;
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: context.tr('upcoming_births')),
          const SizedBox(height: 8),
          for (final r in list.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: BreedingTile(
                record: r,
                number: 0,
                animalName: nameOf(r.animalId),
                onTap: () => context.push(Routes.animal(r.animalId)),
              ),
            ),
        ],
      ),
    );
  }
}
