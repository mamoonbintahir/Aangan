import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/state_views.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/space_design.dart';
import '../../data/providers.dart';
import '../auth/session_controller.dart';
import 'planner_providers.dart';

/// Shows a freshly generated design (no [designId]) or a saved one.
class PlannerResultScreen extends ConsumerWidget {
  const PlannerResultScreen({super.key, this.designId});

  final String? designId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (designId == null) {
      final current = ref.watch(currentDesignProvider);
      if (current == null) {
        return Scaffold(
          appBar: AppBar(),
          body: EmptyView(
            emoji: '🏡',
            title: context.tr('no_plan'),
            actionLabel: context.tr('space_planner'),
            onAction: () => context.pushReplacement(Routes.planner()),
          ),
        );
      }
      return _Result(design: current, saved: false);
    }
    final async = ref.watch(designProvider(designId!));
    return async.when(
      loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
      error: (_, __) => Scaffold(appBar: AppBar(), body: ErrorView(onRetry: () => ref.invalidate(designProvider(designId!)))),
      data: (d) => d == null
          ? Scaffold(appBar: AppBar(), body: EmptyView(emoji: '🫥', title: context.tr('not_found')))
          : _Result(design: d, saved: true),
    );
  }
}

class _Result extends ConsumerStatefulWidget {
  const _Result({required this.design, required this.saved});
  final SpaceDesign design;
  final bool saved;

  @override
  ConsumerState<_Result> createState() => _ResultState();
}

class _ResultState extends ConsumerState<_Result> {
  late SpaceDesign _design = widget.design;
  late bool _saved = widget.saved;
  bool _saving = false;
  bool _regenerating = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final stored = await ref.read(plannerRepositoryProvider).save(_design);
      ref.invalidate(savedDesignsProvider);
      if (!mounted) return;
      setState(() {
        _design = stored;
        _saved = true;
      });
      showSnack(context, context.tr('design_saved'));
    } catch (_) {
      if (mounted) showSnack(context, context.tr('error_message'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _regenerate() async {
    setState(() => _regenerating = true);
    try {
      final plan = await ref
          .read(plannerRepositoryProvider)
          .generate(_design.input, lang: ref.read(langProvider));
      if (!mounted) return;
      setState(() {
        // A regenerated plan is a new, unsaved design.
        _design = SpaceDesign(id: MockIds.next('d'), input: _design.input, plan: plan, createdAt: DateTime.now());
        _saved = false;
      });
      ref.read(currentDesignProvider.notifier).state = _design;
    } catch (_) {
      if (mounted) showSnack(context, context.tr('err_ai_unavailable'), error: true);
    } finally {
      if (mounted) setState(() => _regenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final d = _design;
    final p = d.plan;
    return Scaffold(
      appBar: AppBar(title: Text(d.title(lang))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (p.isDemo) ...[
            NoticeBanner(text: context.tr('demo_plan')),
            const SizedBox(height: 12),
          ],
          Text(context.tr('concept_layout'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          _LayoutDiagram(input: d.input, zones: p.zones),
          const SizedBox(height: 8),
          Text(
            '${d.input.category.emoji} ${d.input.category.label(lang)} · '
            '${context.tr(d.input.indoor ? 'indoor' : 'outdoor')} · ${d.input.city} · '
            '${d.input.areaSqFt.toStringAsFixed(0)} sq ft',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          _Section(icon: Icons.air, titleKey: 'ventilation', items: p.ventilation),
          _Section(icon: Icons.wb_shade, titleKey: 'shade_shelter', items: p.shade),
          _Section(icon: Icons.thermostat, titleKey: 'weather_considerations', items: p.weather),
          _Section(icon: Icons.favorite_border, titleKey: 'welfare', items: p.welfare),
          _Section(icon: Icons.lightbulb_outline, titleKey: 'improvements', items: p.improvements),
          const SizedBox(height: 16),
          NoticeBanner(text: context.tr('planner_disclaimer'), kind: NoticeKind.warning),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: AppButton(
                  label: context.tr('regenerate'),
                  icon: Icons.refresh,
                  variant: AppButtonVariant.secondary,
                  loading: _regenerating,
                  onPressed: _regenerate,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: context.tr(_saved ? 'saved' : 'save'),
                  icon: _saved ? Icons.check : Icons.bookmark_add_outlined,
                  loading: _saving,
                  onPressed: _saved ? null : _save,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Proportional, conceptual floor diagram of the suggested zones.
class _LayoutDiagram extends StatelessWidget {
  const _LayoutDiagram({required this.input, required this.zones});
  final SpaceInput input;
  final List<PlanZone> zones;

  static const _colors = [AppColors.sage, AppColors.mutedBlue, Color(0xFFF1E4D3), Color(0xFFE8E1F0)];

  @override
  Widget build(BuildContext context) {
    // Keep the real proportions, within sensible display limits.
    final ratio = (input.lengthFt / input.widthFt).clamp(0.6, 2.6);
    return Semantics(
      label: zones.map((z) => context.tr(z.key)).join(', '),
      child: AspectRatio(
        aspectRatio: ratio,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: AppColors.charcoal, width: 2),
            borderRadius: BorderRadius.circular(6),
          ),
          clipBehavior: Clip.antiAlias,
          child: Row(
            children: [
              for (var i = 0; i < zones.length; i++)
                Expanded(
                  flex: (zones[i].share * 100).round(),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _colors[i % _colors.length],
                      border: BorderDirectional(
                        end: i == zones.length - 1
                            ? BorderSide.none
                            : const BorderSide(color: AppColors.charcoal, width: 1, style: BorderStyle.solid),
                      ),
                    ),
                    padding: const EdgeInsets.all(6),
                    alignment: Alignment.center,
                    child: Text(
                      context.tr(zones[i].key),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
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

class _Section extends StatelessWidget {
  const _Section({required this.icon, required this.titleKey, required this.items});
  final IconData icon;
  final String titleKey;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.forest),
                const SizedBox(width: 8),
                Text(context.tr(titleKey), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
              ],
            ),
            const SizedBox(height: 8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.only(top: 7),
                      child: Icon(Icons.circle, size: 6, color: AppColors.forest),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(item, style: Theme.of(context).textTheme.bodyMedium)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
