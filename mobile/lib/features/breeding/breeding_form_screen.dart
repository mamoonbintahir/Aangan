import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/state_views.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/animal.dart';
import '../../data/models/breeding.dart';
import '../../data/providers.dart';
import '../../data/repositories/repositories.dart';
import '../../data/reproduction.dart';
import '../my_animals/animal_providers.dart';
import '../reminders/notification_sync.dart';
import 'breeding_providers.dart';

/// Add or edit one cross/insemination (livestock) or clutch (birds).
class BreedingFormScreen extends ConsumerWidget {
  const BreedingFormScreen({super.key, required this.animalId, this.record});
  final String animalId;
  final BreedingRecord? record;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(animalProvider(animalId));
    return async.when(
      loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
      error: (_, __) => Scaffold(appBar: AppBar(), body: ErrorView(onRetry: () => ref.invalidate(animalProvider(animalId)))),
      data: (a) => a == null
          ? Scaffold(appBar: AppBar(), body: EmptyView(title: context.tr('not_found')))
          : _Form(animal: a, record: record),
    );
  }
}

class _Form extends ConsumerStatefulWidget {
  const _Form({required this.animal, this.record});
  final Animal animal;
  final BreedingRecord? record;

  @override
  ConsumerState<_Form> createState() => _FormState();
}

class _FormState extends ConsumerState<_Form> {
  final _form = GlobalKey<FormState>();
  final _sireName = TextEditingController();
  final _sireBreed = TextEditingController();
  final _semen = TextEditingController();
  final _eggs = TextEditingController();
  final _young = TextEditingController();
  final _males = TextEditingController();
  final _females = TextEditingController();
  final _notes = TextEditingController();
  late DateTime _start;
  DateTime? _outcome;
  BreedingMethod _method = BreedingMethod.natural;
  BreedingStatus _status = BreedingStatus.expecting;
  List<String> _photos = [];
  bool _saving = false;

  Animal get animal => widget.animal;
  Repro? get _repro => animal.category.repro?.forBreed(animal.breed);
  bool get _clutch => (_repro?.kind ?? BreedingKind.birth) == BreedingKind.clutch;

  @override
  void initState() {
    super.initState();
    final r = widget.record;
    _start = r?.startDate ?? DateTime.now();
    if (r != null) {
      _method = r.method;
      _status = r.status;
      _outcome = r.outcomeDate;
      _photos = [...r.photos];
      _sireName.text = r.sireName ?? '';
      _sireBreed.text = r.sireBreed ?? '';
      _semen.text = r.semenCode ?? '';
      _eggs.text = r.eggs?.toString() ?? '';
      _young.text = r.youngCount?.toString() ?? '';
      _males.text = r.males?.toString() ?? '';
      _females.text = r.females?.toString() ?? '';
      _notes.text = r.notes ?? '';
    }
  }

  @override
  void dispose() {
    for (final c in [_sireName, _sireBreed, _semen, _eggs, _young, _males, _females, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
  int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  Future<DateTime?> _date(DateTime initial, DateTime first) => showDatePicker(
        context: context,
        initialDate: initial.isBefore(first) ? first : initial,
        firstDate: first,
        lastDate: DateTime.now(),
      );

  Future<void> _addPhotos() async {
    try {
      final files = await ImagePicker().pickMultiImage(maxWidth: 1600, imageQuality: 80);
      if (!mounted || files.isEmpty) return;
      setState(() => _photos = [..._photos, ...files.map((f) => f.path)].take(6).toList());
    } catch (_) {
      if (mounted) showSnack(context, context.tr('err_photo_permission'), error: true);
    }
  }

  String? _validateOutcome() {
    if (_status != BreedingStatus.done) return null;
    final young = _int(_young);
    if (_outcome == null) return context.tr('v_outcome_date');
    if (young == null) return context.tr(_clutch ? 'v_chicks' : 'v_young');
    final eggs = _int(_eggs);
    if (_clutch && eggs != null && young > eggs) return context.tr('v_hatched_le_eggs');
    if (!_clutch && (_int(_males) ?? 0) + (_int(_females) ?? 0) > young) return context.tr('v_sex_split');
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final err = _validateOutcome();
    if (err != null) {
      showSnack(context, err, error: true);
      return;
    }
    setState(() => _saving = true);
    final done = _status == BreedingStatus.done;
    final base = BreedingRecord(
      id: widget.record?.id ?? MockIds.next('b'),
      animalId: animal.id,
      kind: _clutch ? BreedingKind.clutch : BreedingKind.birth,
      startDate: _start,
      method: _clutch ? BreedingMethod.natural : _method,
      sireName: _method == BreedingMethod.ai ? null : _opt(_sireName),
      sireBreed: _opt(_sireBreed),
      semenCode: _method == BreedingMethod.ai ? _opt(_semen) : null,
      eggs: _clutch ? _int(_eggs) : null,
      status: _status,
      outcomeDate: _status == BreedingStatus.expecting ? null : (_outcome ?? DateTime.now()),
      youngCount: done ? _int(_young) : null,
      males: done && !_clutch ? _int(_males) : null,
      females: done && !_clutch ? _int(_females) : null,
      photos: _photos,
      notes: _opt(_notes),
    ).withExpected(_repro);
    try {
      await ref.read(breedingRepositoryProvider).save(base);
      ref.invalidate(breedingSummaryProvider(animal.id));
      ref.invalidate(upcomingBreedingProvider);
      syncLocalNotifications(ref);
      if (!mounted) return;
      showSnack(context, context.tr('saved_ok'));
      context.pop();
    } catch (e) {
      if (mounted) showSnack(context, e is AppException ? context.trError(e) : context.tr('error_message'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    final ok = await showConfirmDialog(context,
        title: context.tr('delete_record'),
        message: context.tr('delete_record_msg'),
        confirmLabel: context.tr('delete'),
        destructive: true);
    if (!ok || !mounted) return;
    try {
      await ref.read(breedingRepositoryProvider).delete(widget.record!.id);
      ref.invalidate(breedingSummaryProvider(animal.id));
      ref.invalidate(upcomingBreedingProvider);
      syncLocalNotifications(ref);
      if (mounted) context.pop();
    } catch (_) {
      if (mounted) showSnack(context, context.tr('error_message'), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final repro = _repro;
    final clutch = _clutch;
    final males = (ref.watch(animalsProvider).valueOrNull ?? const <Animal>[])
        .where((a) => a.categoryId == animal.categoryId && a.sex == AnimalSex.male)
        .toList();
    final breeds = animal.category.breeds;
    final expected = repro?.expected(_start);
    final daysLeft = expected == null
        ? null
        : DateTime(expected.year, expected.month, expected.day)
            .difference(DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day))
            .inDays;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr(widget.record == null
            ? (clutch ? 'add_clutch' : 'add_cross')
            : (clutch ? 'edit_clutch' : 'edit_cross'))),
        actions: [
          if (widget.record != null)
            TextButton(onPressed: _delete, child: Text(context.tr('delete'))),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text('${animal.displayName(lang)}${animal.breed == null ? '' : ' · ${animal.breed}'}',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 16),

              // Start date
              Text(context.tr(clutch ? 'laid_date' : 'cross_date'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: () async {
                  final d = await _date(_start, DateTime.now().subtract(const Duration(days: 3 * 365)));
                  if (d != null) setState(() => _start = d);
                },
                child: Text(Fmt.date(_start)),
              ),

              // Live expected date
              if (repro != null && expected != null) ...[
                const SizedBox(height: 12),
                AppCard(
                  color: AppColors.warningBg,
                  borderColor: AppColors.warningBg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr(clutch ? 'expected_hatch' : 'expected_delivery'),
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(Fmt.date(expected),
                          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.warning)),
                      Text(
                        context.trf('expected_range', {
                          'from': Fmt.date(repro.earliest(_start)),
                          'to': Fmt.date(repro.latest(_start)),
                          'days': '${repro.days}',
                        }),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      if (_status == BreedingStatus.expecting && daysLeft != null)
                        Text(
                          daysLeft >= 0
                              ? context.trf('days_to_go', {'n': '$daysLeft'})
                              : context.trf('days_overdue', {'n': '${-daysLeft}'}),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      const SizedBox(height: 4),
                      Text(context.tr('estimate_note'), style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),

              // Sire / semen (livestock) or eggs (birds)
              if (!clutch) ...[
                Text(context.tr('sire_title'), style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                SegmentedButton<BreedingMethod>(
                  segments: [
                    ButtonSegment(value: BreedingMethod.natural, label: Text(context.tr('method_natural'))),
                    ButtonSegment(value: BreedingMethod.ai, label: Text(context.tr('method_ai'))),
                  ],
                  selected: {_method},
                  onSelectionChanged: (s) => setState(() => _method = s.first),
                ),
                const SizedBox(height: 12),
              ] else ...[
                AppTextField(
                  label: context.tr('eggs_count'),
                  controller: _eggs,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                ),
                const SizedBox(height: 8),
              ],
              if (_method == BreedingMethod.natural || clutch) ...[
                if (males.isNotEmpty) ...[
                  Text(context.tr('pick_male'), style: Theme.of(context).textTheme.bodySmall),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final m in males)
                        ChoiceChip(
                          label: Text(m.displayName(lang)),
                          selected: _sireName.text == m.displayName(lang),
                          onSelected: (_) => setState(() {
                            _sireName.text = m.displayName(lang);
                            if (m.breed != null) _sireBreed.text = m.breed!;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                AppTextField(label: context.tr(clutch ? 'male_name_optional' : 'sire_name_optional'), controller: _sireName, maxLength: 60),
              ] else
                AppTextField(label: context.tr('semen_code_optional'), controller: _semen, hint: 'e.g. BT-2231', maxLength: 60),
              const SizedBox(height: 8),
              AppTextField(
                label: context.tr(clutch ? 'male_breed_optional' : 'sire_breed_optional'),
                controller: _sireBreed,
                onChanged: (_) => setState(() {}),
                maxLength: 60,
              ),
              if (breeds.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final b in breeds)
                      ChoiceChip(
                        label: Text(b),
                        selected: _sireBreed.text == b,
                        onSelected: (_) => setState(() => _sireBreed.text = b),
                      ),
                  ],
                ),
              const SizedBox(height: 20),

              // Outcome
              Text(context.tr('outcome'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              SegmentedButton<BreedingStatus>(
                segments: [
                  ButtonSegment(value: BreedingStatus.expecting, label: Text(context.tr(clutch ? 'status_incubating' : 'status_expecting'))),
                  ButtonSegment(value: BreedingStatus.done, label: Text(context.tr(clutch ? 'status_hatched' : 'status_born'))),
                  ButtonSegment(value: BreedingStatus.failed, label: Text(context.tr('status_failed'))),
                ],
                selected: {_status},
                onSelectionChanged: (s) => setState(() {
                  _status = s.first;
                  if (_status != BreedingStatus.expecting) _outcome ??= expected != null && expected.isBefore(DateTime.now()) ? expected : DateTime.now();
                }),
              ),
              if (_status != BreedingStatus.expecting) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () async {
                    final d = await _date(_outcome ?? DateTime.now(), _start);
                    if (d != null) setState(() => _outcome = d);
                  },
                  child: Text(context.trf(clutch ? 'hatched_on' : 'born_on_date', {'date': _outcome == null ? '–' : Fmt.date(_outcome!)})),
                ),
              ],
              if (_status == BreedingStatus.done) ...[
                const SizedBox(height: 12),
                AppTextField(
                  label: context.tr(clutch ? 'chicks_hatched' : 'young_count'),
                  controller: _young,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                ),
                if (!clutch) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          label: context.tr('males_optional'),
                          controller: _males,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppTextField(
                          label: context.tr('females_optional'),
                          controller: _females,
                          keyboardType: TextInputType.number,
                          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
              const SizedBox(height: 20),

              // Photos (optional)
              Text(context.tr(clutch ? 'hatch_photos' : 'birth_photos'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final p in _photos)
                    Stack(
                      children: [
                        AnimalAvatar(seed: p, photo: p, size: 80, radius: 10),
                        PositionedDirectional(
                          top: 0,
                          end: 0,
                          child: InkWell(
                            onTap: () => setState(() => _photos.remove(p)),
                            child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                            child: Text(context.tr('remove'), style: const TextStyle(color: Colors.white, fontSize: 11)),
                          ),
                          ),
                        ),
                      ],
                    ),
                  if (_photos.length < 6)
                    InkWell(
                      onTap: _addPhotos,
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          border: Border.all(color: AppColors.border),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.all(6),
                        alignment: Alignment.center,
                        child: Text(context.tr('add_photos'), textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              AppTextField(label: context.tr('notes_optional'), controller: _notes, maxLines: 3, maxLength: 500),
              const SizedBox(height: 12),
              AppButton(label: context.tr('save'), loading: _saving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
