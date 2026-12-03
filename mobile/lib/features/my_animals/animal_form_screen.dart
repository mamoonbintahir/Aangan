import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/state_views.dart';
import '../../data/catalog.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/animal.dart';
import '../../data/providers.dart';
import 'animal_providers.dart';

/// Add or edit an animal / group. Category, sex and age are required
/// (age drives expected breeding dates and AI advice).
class AnimalFormScreen extends ConsumerStatefulWidget {
  const AnimalFormScreen({super.key, this.animalId});

  final String? animalId;

  @override
  ConsumerState<AnimalFormScreen> createState() => _AnimalFormScreenState();
}

class _AnimalFormScreenState extends ConsumerState<AnimalFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _breed = TextEditingController();
  final _age = TextEditingController();
  final _qty = TextEditingController(text: '1');
  final _notes = TextEditingController();
  AnimalGroup _group = AnimalGroup.birds;
  String? _categoryId;
  String? _photo;
  DateTime? _acquiredOn;
  Animal? _existing;
  bool _loading = false;
  bool _saving = false;
  bool _categoryError = false;
  AnimalSex? _sex;
  bool _sexError = false;
  bool _ageInYears = true;
  DateTime? _dob; // exact date of birth when the owner knows it
  bool _ageError = false;

  @override
  void initState() {
    super.initState();
    if (widget.animalId != null) _load(widget.animalId!);
  }

  Future<void> _load(String id) async {
    setState(() => _loading = true);
    final a = await ref.read(animalRepositoryProvider).get(id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (a == null) return;
      _existing = a;
      _group = a.category.group;
      _categoryId = a.categoryId;
      _name.text = a.name ?? '';
      _breed.text = a.breed ?? '';
      _sex = a.sex;
      _dob = a.birthDate;
      final m = a.ageInMonths();
      if (m != null) {
        _ageInYears = m >= 24;
        _age.text = '${_ageInYears ? m ~/ 12 : m}';
      }
      _qty.text = '${a.quantity}';
      _notes.text = a.notes ?? '';
      _photo = a.photo;
      _acquiredOn = a.acquiredOn;
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _breed, _age, _qty, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final f = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 80);
      if (f != null && mounted) setState(() => _photo = f.path);
    } catch (_) {
      if (mounted) showSnack(context, context.tr('err_photo_permission'), error: true);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _acquiredOn ?? now,
      firstDate: DateTime(now.year - 30),
      lastDate: now,
    );
    if (d != null) setState(() => _acquiredOn = d);
  }

  String? _opt(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _pickDob() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _dob ?? now.subtract(const Duration(days: 365)),
      firstDate: DateTime(now.year - 40),
      lastDate: now,
      helpText: context.tr('dob'),
    );
    if (d == null) return;
    final m = (now.year - d.year) * 12 + now.month - d.month - (now.day < d.day ? 1 : 0);
    setState(() {
      _dob = d;
      _ageError = false;
      _ageInYears = m >= 24;
      _age.text = '${_ageInYears ? m ~/ 12 : (m < 0 ? 0 : m)}';
    });
  }

  /// Birth date from the exact date, or estimated from the age entered.
  DateTime? _birthDate() {
    if (_dob != null) return _dob;
    final n = int.tryParse(_age.text.trim());
    if (n == null || n < 0) return null;
    if (_ageInYears ? n > 40 : n > 480) return null;
    final now = DateTime.now();
    return _ageInYears ? DateTime(now.year - n, now.month, now.day) : DateTime(now.year, now.month - n, now.day);
  }

  Future<void> _save() async {
    final valid = _form.currentState!.validate();
    final birth = _birthDate();
    setState(() {
      _categoryError = _categoryId == null;
      _sexError = _sex == null;
      _ageError = birth == null;
    });
    if (!valid || _categoryId == null || _sex == null || birth == null) return;
    setState(() => _saving = true);
    final animal = Animal(
      id: _existing?.id ?? MockIds.next('a'),
      categoryId: _categoryId!,
      name: _opt(_name),
      breed: _opt(_breed),
      sex: _sex!,
      birthDate: birth,
      age: _existing?.age,
      quantity: int.tryParse(_qty.text.trim()) ?? 1,
      notes: _opt(_notes),
      photo: _photo,
      acquiredOn: _acquiredOn,
      createdAt: _existing?.createdAt ?? DateTime.now(),
    );
    try {
      await ref.read(animalRepositoryProvider).save(animal);
      ref.invalidate(animalsProvider);
      if (!mounted) return;
      showSnack(context, context.tr('saved_ok'));
      context.pop();
    } catch (_) {
      if (mounted) showSnack(context, context.tr('error_message'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    if (_loading) return Scaffold(appBar: AppBar(), body: const LoadingView());
    final cats = Catalog.ofGroup(_group);
    final breeds = _categoryId == null ? const <String>[] : Catalog.byId(_categoryId!).breeds;

    return Scaffold(
      appBar: AppBar(title: Text(context.tr(_existing == null ? 'add_animal' : 'edit_animal'))),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Photo
              Center(
                child: GestureDetector(
                  onTap: () => showModalBottomSheet<void>(
                    context: context,
                    builder: (ctx) => SafeArea(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ListTile(
                            leading: const Icon(Icons.photo_library_outlined),
                            title: Text(ctx.tr('from_gallery')),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              _pickPhoto(ImageSource.gallery);
                            },
                          ),
                          ListTile(
                            leading: const Icon(Icons.photo_camera_outlined),
                            title: Text(ctx.tr('take_photo')),
                            onTap: () {
                              Navigator.of(ctx).pop();
                              _pickPhoto(ImageSource.camera);
                            },
                          ),
                          if (_photo != null)
                            ListTile(
                              leading: const Icon(Icons.delete_outline, color: AppColors.error),
                              title: Text(ctx.tr('remove_photo')),
                              onTap: () {
                                Navigator.of(ctx).pop();
                                setState(() => _photo = null);
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                  child: Stack(
                    children: [
                      AnimalAvatar(
                        label: _categoryId == null ? null : Catalog.byId(_categoryId!).label(context.lang),
                        asset: _categoryId == null ? null : Catalog.byId(_categoryId!).imageAsset,
                        seed: _categoryId ?? 'new',
                        photo: _photo,
                        size: 120,
                        radius: 60,
                      ),
                      const PositionedDirectional(
                        bottom: 0,
                        end: 0,
                        child: CircleAvatar(
                          radius: 18,
                          backgroundColor: AppColors.forest,
                          child: Icon(Icons.camera_alt, color: Colors.white, size: 18),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(context.tr('category'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              SegmentedButton<AnimalGroup>(
                segments: [
                  ButtonSegment(value: AnimalGroup.birds, label: Text(context.tr('birds'))),
                  ButtonSegment(value: AnimalGroup.livestock, label: Text(context.tr('livestock'))),
                ],
                selected: {_group},
                onSelectionChanged: (s) => setState(() {
                  _group = s.first;
                  _categoryId = null;
                  _breed.clear();
                }),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in cats)
                    ChoiceChip(
                      label: Text('${c.label(lang)}'),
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
              AppTextField(
                label: context.tr('name_optional'),
                controller: _name,
                hint: context.tr('animal_name_hint'),
                maxLength: 40,
              ),
              const SizedBox(height: 8),
              AppTextField(
                label: context.tr('breed_optional'),
                controller: _breed,
                onChanged: (_) => setState(() {}),
              ),
              if (breeds.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    for (final b in breeds)
                      ChoiceChip(
                        label: Text(b),
                        selected: _breed.text == b,
                        onSelected: (_) => setState(() => _breed.text = b),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 120,
                    child: AppTextField(
                      label: context.tr('quantity'),
                      controller: _qty,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validatorKey: Validators.quantity,
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
              ),
              const SizedBox(height: 16),
              Text(context.tr('sex_required'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final s in AnimalSex.values)
                    ChoiceChip(
                      label: Text(context.tr('sex_${s.name}')),
                      selected: _sex == s,
                      onSelected: (_) => setState(() {
                        _sex = s;
                        _sexError = false;
                      }),
                    ),
                ],
              ),
              if (_sexError)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(context.tr('v_sex'), style: const TextStyle(color: AppColors.error)),
                ),
              const SizedBox(height: 16),
              Text(context.tr('age_required'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: TextField(
                      controller: _age,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                      decoration: InputDecoration(
                        hintText: '0',
                        errorText: _ageError ? context.tr('v_age') : null,
                        errorMaxLines: 3,
                      ),
                      onChanged: (_) => setState(() {
                        _dob = null; // typing an age replaces the exact date
                        _ageError = false;
                      }),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SegmentedButton<bool>(
                      segments: [
                        ButtonSegment(value: false, label: Text(context.tr('months'))),
                        ButtonSegment(value: true, label: Text(context.tr('years'))),
                      ],
                      selected: {_ageInYears},
                      onSelectionChanged: (s) => setState(() {
                        _ageInYears = s.first;
                        _dob = null;
                      }),
                    ),
                  ),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _pickDob,
                  icon: const Icon(Icons.cake_outlined),
                  label: Text(_dob == null
                      ? context.tr('dob_known')
                      : context.trf('born_on', {'date': Fmt.date(_dob!)})),
                ),
              ),
              const SizedBox(height: 16),
              Text(context.tr('acquired_optional'), style: const TextStyle(fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _pickDate,
                icon: const Icon(Icons.event),
                label: Text(_acquiredOn == null ? context.tr('select_date') : Fmt.date(_acquiredOn!)),
              ),
              const SizedBox(height: 16),
              AppTextField(
                label: context.tr('notes_optional'),
                controller: _notes,
                maxLines: 3,
                maxLength: 500,
              ),
              const SizedBox(height: 12),
              AppButton(label: context.tr('save'), loading: _saving, onPressed: _save),
            ],
          ),
        ),
      ),
    );
  }
}
