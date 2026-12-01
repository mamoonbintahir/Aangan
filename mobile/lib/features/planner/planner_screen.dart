import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/state_views.dart';
import '../../data/catalog.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/space_design.dart';
import '../../data/models/weather.dart';
import '../../data/providers.dart';
import '../auth/session_controller.dart';
import '../home/weather_providers.dart';
import 'planner_providers.dart';

/// Smart Space Planner input form. Kept deliberately short.
class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key, this.initialCategoryId});

  final String? initialCategoryId;

  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  final _form = GlobalKey<FormState>();
  final _length = TextEditingController();
  final _width = TextEditingController();
  final _height = TextEditingController();
  final _notes = TextEditingController();
  String? _categoryId;
  bool _indoor = true;
  String? _city;
  bool _categoryError = false;
  bool _generating = false;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.initialCategoryId;
    _city = ref.read(sessionProvider).user?.city;
    if (_categoryId != null && Catalog.byId(_categoryId!).group == AnimalGroup.livestock) {
      _indoor = false;
    }
  }

  @override
  void dispose() {
    for (final c in [_length, _width, _height, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _generate() async {
    final ok = _form.currentState!.validate();
    setState(() => _categoryError = _categoryId == null);
    if (!ok || _categoryId == null || _city == null) return;
    FocusScope.of(context).unfocus();
    setState(() => _generating = true);
    final input = SpaceInput(
      categoryId: _categoryId!,
      lengthFt: double.parse(_length.text.trim()),
      widthFt: double.parse(_width.text.trim()),
      heightFt: _height.text.trim().isEmpty ? null : double.parse(_height.text.trim()),
      indoor: _indoor,
      city: _city!,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
    // Weather is optional context — planning still works without it.
    WeatherInfo? weather;
    try {
      weather = await ref.read(weatherForCityProvider(_city!).future);
    } catch (_) {
      // Ignore: the plan is generated without weather context.
    }
    try {
      final plan = await ref
          .read(plannerRepositoryProvider)
          .generate(input, lang: ref.read(langProvider), weather: weather);
      if (!mounted) return;
      ref.read(currentDesignProvider.notifier).state =
          SpaceDesign(id: MockIds.next('d'), input: input, plan: plan, createdAt: DateTime.now());
      context.push(Routes.plannerResult);
    } catch (_) {
      if (mounted) showSnack(context, context.tr('err_ai_unavailable'), error: true);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final dims = [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')), LengthLimitingTextInputFormatter(6)];
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('space_planner')),
        actions: [
          TextButton.icon(
            onPressed: () => context.push(Routes.savedDesigns),
            icon: const Icon(Icons.bookmarks_outlined),
            label: Text(context.tr('saved')),
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(context.tr('planner_intro'), style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 16),
              Text(context.tr('animal_type'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in Catalog.categories)
                    ChoiceChip(
                      label: Text('${c.emoji} ${c.label(lang)}'),
                      selected: _categoryId == c.id,
                      onSelected: (_) => setState(() {
                        _categoryId = c.id;
                        _categoryError = false;
                      }),
                    ),
                ],
              ),
              if (_categoryError)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(context.tr('v_category'), style: const TextStyle(color: AppColors.error)),
                ),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      label: context.tr('length_ft'),
                      controller: _length,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: dims,
                      validatorKey: Validators.dimension,
                      suffixText: 'ft',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AppTextField(
                      label: context.tr('width_ft'),
                      controller: _width,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: dims,
                      validatorKey: Validators.dimension,
                      suffixText: 'ft',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: context.tr('height_optional'),
                controller: _height,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: dims,
                validatorKey: Validators.optionalDimension,
                suffixText: 'ft',
              ),
              const SizedBox(height: 16),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(value: true, icon: const Icon(Icons.house_outlined), label: Text(context.tr('indoor'))),
                  ButtonSegment(value: false, icon: const Icon(Icons.park_outlined), label: Text(context.tr('outdoor'))),
                ],
                selected: {_indoor},
                onSelectionChanged: (s) => setState(() => _indoor = s.first),
              ),
              const SizedBox(height: 16),
              CityField(city: _city, onChanged: (c) => setState(() => _city = c)),
              const SizedBox(height: 16),
              AppTextField(
                label: context.tr('extra_requirements'),
                controller: _notes,
                hint: context.tr('extra_requirements_hint'),
                maxLines: 2,
                maxLength: 300,
              ),
              const SizedBox(height: 8),
              AppButton(
                label: context.tr('generate_plan'),
                icon: Icons.auto_awesome,
                loading: _generating,
                onPressed: _generate,
              ),
              const SizedBox(height: 12),
              AppCard(
                color: AppColors.mutedBlue,
                borderColor: AppColors.mutedBlue,
                child: Text(context.tr('planner_disclaimer'), style: Theme.of(context).textTheme.bodySmall),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
