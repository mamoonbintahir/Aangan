import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/config/app_config.dart';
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
import 'layout_engine.dart';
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
          ? Scaffold(appBar: AppBar(), body: EmptyView(title: context.tr('not_found')))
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

  int _option = 0;
  int _seed = 1;

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final d = _design;
    final p = d.plan;
    final options = buildOptions(d.input, lang);
    final idx = _option.clamp(0, options.length - 1);
    final o = options[idx];
    final setup = SetupTypeX.fromKey(d.input.setupType) ?? setupsFor(d.input.categoryId).first;
    final h = d.input.heightFt;
    return Scaffold(
      appBar: AppBar(title: Text(d.title(lang))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (p.isDemo) ...[
            NoticeBanner(text: context.tr('demo_plan')),
            const SizedBox(height: 12),
          ],
          Text(
            [
              d.input.category.label(lang),
              if (d.input.breed != null) d.input.breed!,
              context.tr('setup_${setup.key}'),
              '${ftIn(d.input.lengthFt)} × ${ftIn(d.input.widthFt)}${h == null ? '' : ' × ${ftIn(h)}'}',
              '${d.input.areaSqFt.toStringAsFixed(0)} sq ft',
              context.tr(d.input.indoor ? 'indoor' : 'outdoor'),
              d.input.city,
            ].join(' · '),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          Text(context.tr('layout_options'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var k = 0; k < options.length; k++)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ChoiceChip(
                      label: Text('${k + 1}. ${options[k].title}'),
                      selected: k == idx,
                      onSelected: (_) => setState(() {
                        _option = k;
                        _seed = 1;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _SamplePicture(prompt: o.imagePrompt, seed: _seed + idx * 100, onAnother: () => setState(() => _seed++)),
          const SizedBox(height: 16),
          Text(o.title, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(o.summary, style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 12),
          AppCard(
            color: AppColors.sage,
            borderColor: AppColors.sage,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('capacity_guide'), style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text(o.capacity),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Text(context.tr('plan_to_scale'), style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          LayoutDrawing(lengthFt: d.input.lengthFt, widthFt: d.input.widthFt, zones: o.zones),
          if (o.items.isNotEmpty) ...[
            const SizedBox(height: 16),
            _Table(
              title: context.tr('what_to_build_list'),
              header: (context.tr('item'), context.tr('size'), context.tr('qty')),
              rows: [for (final it in o.items) (it.name, it.size, it.qty)],
            ),
          ],
          if (o.specs.isNotEmpty) ...[
            const SizedBox(height: 16),
            _Table(
              title: context.tr('specifications'),
              rows: [for (final sp in o.specs) (sp.$1, sp.$2, null)],
            ),
          ],
          if (o.pros.isNotEmpty || o.cons.isNotEmpty) ...[
            _Section(titleKey: 'good_points', items: o.pros),
            _Section(titleKey: 'watch_out', items: o.cons),
          ],
          const SizedBox(height: 8),
          _Section(titleKey: 'ventilation', items: p.ventilation),
          _Section(titleKey: 'shade_shelter', items: p.shade),
          _Section(titleKey: 'weather_considerations', items: p.weather),
          _Section(titleKey: 'welfare', items: p.welfare),
          _Section(titleKey: 'improvements', items: p.improvements),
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
                  variant: AppButtonVariant.secondary,
                  loading: _regenerating,
                  onPressed: _regenerate,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: context.tr(_saved ? 'saved' : 'save'),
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

/// URL of the AI sample picture: through our backend (so a free key can be
/// added later without an app update), or straight to the free service in demo mode.
String plannerImageUrl(String prompt, int seed) {
  if (AppConfig.useMocks) {
    return 'https://image.pollinations.ai/prompt/${Uri.encodeComponent(prompt)}'
        '?width=768&height=512&seed=$seed&nologo=true&model=flux';
  }
  return '${AppConfig.apiBaseUrl}/planner/image?prompt=${Uri.encodeQueryComponent(prompt)}&seed=$seed&w=768&h=512';
}

class _SamplePicture extends StatelessWidget {
  const _SamplePicture({required this.prompt, required this.seed, required this.onAnother});
  final String prompt;
  final int seed;
  final VoidCallback onAnother;

  @override
  Widget build(BuildContext context) {
    Widget message(String text) => Container(
          color: AppColors.cream,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(16),
          child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted)),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: AspectRatio(
            aspectRatio: 3 / 2,
            child: Image.network(
              plannerImageUrl(prompt, seed),
              key: ValueKey('$prompt#$seed'),
              fit: BoxFit.cover,
              loadingBuilder: (_, child, progress) => progress == null ? child : message(context.tr('picture_loading')),
              errorBuilder: (_, __, ___) => message(context.tr('picture_failed')),
            ),
          ),
        ),
        Row(
          children: [
            Expanded(
              child: Text(context.tr('ai_sample_note'), style: Theme.of(context).textTheme.bodySmall),
            ),
            TextButton(onPressed: onAnother, child: Text(context.tr('another_picture'))),
          ],
        ),
      ],
    );
  }
}

/// Plan view drawn to scale with the overall dimensions and each zone's size.
class LayoutDrawing extends StatelessWidget {
  const LayoutDrawing({super.key, required this.lengthFt, required this.widthFt, required this.zones});
  final double lengthFt;
  final double widthFt;
  final List<LayoutZone> zones;

  @override
  Widget build(BuildContext context) {
    final names = zones.map((z) => '${z.label} ${ftIn(z.w)} × ${ftIn(z.h)}').join(', ');
    return Semantics(
      label: '${ftIn(lengthFt)} × ${ftIn(widthFt)}: $names',
      child: LayoutBuilder(builder: (context, c) {
        const pad = 28.0;
        final avail = c.maxWidth - pad - 8;
        final scale = avail / lengthFt;
        final drawH = (widthFt * scale).clamp(80.0, 520.0);
        return SizedBox(
          width: c.maxWidth,
          height: drawH + pad + 8,
          child: CustomPaint(
            painter: _PlanPainter(
              lengthFt: lengthFt,
              widthFt: widthFt,
              zones: zones,
              textDirection: Directionality.of(context),
            ),
          ),
        );
      }),
    );
  }
}

class _PlanPainter extends CustomPainter {
  _PlanPainter({required this.lengthFt, required this.widthFt, required this.zones, required this.textDirection});
  final double lengthFt, widthFt;
  final List<LayoutZone> zones;
  final TextDirection textDirection;

  static const _tones = [
    Color(0xFFF7F4EC),
    Color(0xFFDCEBDD),
    Color(0xFFF1E4D3),
    Color(0xFFE3EAF3),
    Color(0xFFE8E1F0),
  ];

  void _text(Canvas canvas, String s, Offset center, double maxW, {double size = 11, FontWeight w = FontWeight.w600}) {
    final tp = TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontSize: size, fontWeight: w, color: AppColors.charcoal, height: 1.15)),
      textAlign: TextAlign.center,
      textDirection: textDirection,
      maxLines: 3,
      ellipsis: '…',
    )..layout(maxWidth: math.max(10, maxW));
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 28.0;
    final sx = (size.width - pad - 8) / lengthFt;
    final sy = (size.height - pad - 8) / widthFt;
    final origin = const Offset(pad, pad);
    final outline = Paint()
      ..color = AppColors.charcoal
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final thin = Paint()
      ..color = AppColors.charcoal.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    for (final z in zones) {
      final r = Rect.fromLTWH(origin.dx + z.x * sx, origin.dy + z.y * sy, z.w * sx, z.h * sy);
      canvas.drawRect(r, Paint()..color = _tones[z.tone % _tones.length]);
      canvas.drawRect(r, thin);
      final dims = '${ftIn(z.w)} × ${ftIn(z.h)}';
      if (r.width > 46 && r.height > 30) {
        _text(canvas, r.height > 44 ? '${z.label}\n$dims' : z.label, r.center, r.width - 6, size: r.width < 90 ? 9.5 : 11);
      }
    }
    final all = Rect.fromLTWH(origin.dx, origin.dy, lengthFt * sx, widthFt * sy);
    canvas.drawRect(all, outline);

    // Overall dimensions: length on top, width on the left.
    final dim = Paint()
      ..color = AppColors.forestDark
      ..strokeWidth = 1;
    canvas.drawLine(Offset(all.left, 12), Offset(all.right, 12), dim);
    canvas.drawLine(Offset(all.left, 6), Offset(all.left, 18), dim);
    canvas.drawLine(Offset(all.right, 6), Offset(all.right, 18), dim);
    _text(canvas, ftIn(lengthFt), Offset(all.center.dx, 12), 120, size: 11.5, w: FontWeight.w800);
    canvas.drawLine(Offset(12, all.top), Offset(12, all.bottom), dim);
    canvas.drawLine(Offset(6, all.top), Offset(18, all.top), dim);
    canvas.drawLine(Offset(6, all.bottom), Offset(18, all.bottom), dim);
    canvas.save();
    canvas.translate(12, all.center.dy);
    canvas.rotate(-math.pi / 2);
    _text(canvas, ftIn(widthFt), Offset.zero, 120, size: 11.5, w: FontWeight.w800);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PlanPainter old) =>
      old.zones != zones || old.lengthFt != lengthFt || old.widthFt != widthFt;
}

class _Table extends StatelessWidget {
  const _Table({required this.title, required this.rows, this.header});
  final String title;
  final (String, String, String?)? header;
  final List<(String, String, String?)> rows;

  @override
  Widget build(BuildContext context) {
    const head = TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: AppColors.textMuted);
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
          const SizedBox(height: 8),
          if (header != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(children: [
                Expanded(flex: 5, child: Text(header!.$1, style: head)),
                Expanded(flex: 5, child: Text(header!.$2, style: head)),
                if (header!.$3 != null) Expanded(flex: 2, child: Text(header!.$3!, style: head, textAlign: TextAlign.end)),
              ]),
            ),
          for (var k = 0; k < rows.length; k++)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                border: k == 0 ? null : const Border(top: BorderSide(color: AppColors.border)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: Text(rows[k].$1, style: const TextStyle(fontWeight: FontWeight.w600))),
                  const SizedBox(width: 8),
                  Expanded(flex: 5, child: Text(rows[k].$2)),
                  if (rows[k].$3 != null) ...[
                    const SizedBox(width: 8),
                    Expanded(flex: 2, child: Text(rows[k].$3!, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.titleKey, required this.items});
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
            Text(context.tr(titleKey), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5)),
            const SizedBox(height: 8),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Text('•  $item', style: Theme.of(context).textTheme.bodyMedium),
              ),
          ],
        ),
      ),
    );
  }
}
