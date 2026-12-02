import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/weather.dart';
import 'weather_providers.dart';

/// 7-day forecast with livestock heat stress (THI), bird comfort and
/// season-specific care advice for the user's city.
class WeatherScreen extends ConsumerWidget {
  const WeatherScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(myWeatherProvider);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('weather_title'))),
      body: async.when(
        loading: () => const LoadingView(),
        error: (_, __) => ErrorView(onRetry: () => ref.invalidate(myWeatherProvider)),
        data: (w) => w == null
            ? EmptyView(
                emoji: '📍',
                title: context.tr('weather_no_city'),
                actionLabel: context.tr('edit_profile'),
                onAction: () => context.push(Routes.editProfile),
              )
            : RefreshIndicator(
                onRefresh: () async => ref.invalidate(myWeatherProvider),
                child: _Body(info: w),
              ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.info});
  final WeatherInfo info;

  @override
  Widget build(BuildContext context) {
    final w = info;
    final stress = w.heatStress;
    final bird = w.birdComfort;
    final (stressColor, stressBg) = switch (stress) {
      HeatStress.none => (AppColors.success, AppColors.sage),
      HeatStress.mild => (AppColors.forestDark, AppColors.sage),
      HeatStress.moderate => (AppColors.warning, AppColors.warningBg),
      HeatStress.severe || HeatStress.danger => (AppColors.error, AppColors.errorBg),
    };
    final seasonEmoji = switch (w.season) {
      Season.summer => '☀️',
      Season.monsoon => '🌧️',
      Season.autumn => '🍂',
      Season.winter => '❄️',
    };

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        AppCard(
          color: AppColors.mutedBlue,
          borderColor: AppColors.mutedBlue,
          child: Row(
            children: [
              Text(w.condition.emoji, style: const TextStyle(fontSize: 48)),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(w.city, style: Theme.of(context).textTheme.titleMedium),
                    Text('${w.tempC}°C', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800)),
                    Text('${context.tr(w.condition.l10nKey)} · ${context.trf('humidity_pct', {'n': '${w.humidity}'})}'),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (w.isDemo)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(context.tr('weather_demo_note'), style: Theme.of(context).textTheme.bodySmall),
          ),
        const SizedBox(height: 12),

        // Season
        AppCard(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(seasonEmoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr('season_${w.season.name}'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(context.tr('season_${w.season.name}_tip')),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Livestock heat stress
        AppCard(
          color: stressBg,
          borderColor: stressBg,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('🐄', style: TextStyle(fontSize: 24)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.tr('livestock_heat'), style: const TextStyle(fontWeight: FontWeight.w700))),
                  Text('THI ${w.thiToday.toStringAsFixed(0)}',
                      style: TextStyle(fontWeight: FontWeight.w800, color: stressColor)),
                ],
              ),
              const SizedBox(height: 4),
              Text(context.tr('hs_${stress.name}'), style: TextStyle(fontWeight: FontWeight.w700, color: stressColor)),
              const SizedBox(height: 2),
              Text(context.tr('hs_${stress.name}_tip')),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // Birds
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('🦜', style: TextStyle(fontSize: 24)),
                  const SizedBox(width: 8),
                  Expanded(child: Text(context.tr('bird_comfort'), style: const TextStyle(fontWeight: FontWeight.w700))),
                ],
              ),
              const SizedBox(height: 4),
              Text(context.tr('bc_${bird.name}'), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(context.tr('bc_${bird.name}_tip')),
            ],
          ),
        ),
        const SizedBox(height: 20),

        Text(context.tr('forecast_7'), style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (final d in w.days)
                ListTile(
                  leading: Text(d.condition.emoji, style: const TextStyle(fontSize: 24)),
                  title: Text('${Fmt.weekday(d.date)} · ${Fmt.date(d.date)}'),
                  subtitle: Text([
                    context.tr(d.condition.l10nKey),
                    if (d.rhMean != null) context.trf('humidity_pct', {'n': '${d.rhMean}'}),
                    if (d.thiMax != null) 'THI ${d.thiMax!.toStringAsFixed(0)}',
                  ].join(' · ')),
                  trailing: Text('${d.maxC}° / ${d.minC}°', style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text(context.tr('thi_explain'), style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
