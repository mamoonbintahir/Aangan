import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/router/routes.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/form_widgets.dart';
import '../../core/widgets/state_views.dart';
import '../../data/catalog.dart';
import '../../data/mock/mock_data.dart';
import '../../data/models/listing.dart';
import '../../data/providers.dart';
import '../../data/repositories/repositories.dart';
import '../auth/session_controller.dart';
import 'market_providers.dart';

/// Post / edit listing. Steps: group → type → photos → details →
/// price & city → description → preview.
class PostListingScreen extends ConsumerStatefulWidget {
  const PostListingScreen({super.key, this.editId});

  final String? editId;

  @override
  ConsumerState<PostListingScreen> createState() => _PostListingScreenState();
}

class _PostListingScreenState extends ConsumerState<PostListingScreen> {
  static const _steps = 7;
  static const _maxPhotos = 6;

  int _step = 0;
  bool _loadingExisting = false;
  bool _saving = false;
  bool _aiBusy = false;
  bool _dirty = false;
  Listing? _existing;

  AnimalGroup? _group;
  String? _categoryId;
  final List<String> _photos = [];
  ListingType _type = ListingType.sale;
  String? _city;
  String? _cityError;

  final _detailsForm = GlobalKey<FormState>();
  final _priceForm = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _breed = TextEditingController();
  final _age = TextEditingController();
  final _qty = TextEditingController(text: '1');
  final _price = TextEditingController();
  final _desc = TextEditingController();

  @override
  void initState() {
    super.initState();
    _city = ref.read(sessionProvider).user?.city;
    if (widget.editId != null) _loadExisting(widget.editId!);
  }

  Future<void> _loadExisting(String id) async {
    setState(() => _loadingExisting = true);
    final l = await ref.read(listingRepositoryProvider).getById(id);
    if (!mounted) return;
    setState(() {
      _loadingExisting = false;
      if (l == null) return;
      _existing = l;
      _group = l.category.group;
      _categoryId = l.categoryId;
      _photos.addAll(l.photos);
      _type = l.type;
      _city = l.city;
      _title.text = l.title;
      _breed.text = l.breed ?? '';
      _age.text = l.age ?? '';
      _qty.text = '${l.quantity}';
      _price.text = '${l.price}';
      _desc.text = l.description;
      _step = 2;
    });
  }

  @override
  void dispose() {
    for (final c in [_title, _breed, _age, _qty, _price, _desc]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _textLooksRestricted =>
      Catalog.isRestricted('${_title.text} ${_breed.text} ${_desc.text}');

  bool _validateStep() {
    switch (_step) {
      case 0:
        return _group != null;
      case 1:
        return _categoryId != null;
      case 2:
        if (_photos.isEmpty) {
          showSnack(context, context.tr('v_photo'), error: true);
          return false;
        }
        return true;
      case 3:
        if (!_detailsForm.currentState!.validate()) return false;
        if (_textLooksRestricted) {
          showSnack(context, context.tr('err_restricted_species'), error: true);
          return false;
        }
        return true;
      case 4:
        final ok = _priceForm.currentState!.validate();
        setState(() => _cityError = _city == null ? context.tr('v_city') : null);
        return ok && _city != null;
      case 5:
        if (_textLooksRestricted) {
          showSnack(context, context.tr('err_restricted_species'), error: true);
          return false;
        }
        return true;
      default:
        return true;
    }
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (!_validateStep()) return;
    if (_step < _steps - 1) setState(() => _step++);
  }

  void _back() {
    if (_step > 0) {
      setState(() => _step--);
    } else {
      _confirmExit();
    }
  }

  Future<void> _confirmExit() async {
    if (!_dirty) {
      context.pop();
      return;
    }
    final leave = await showConfirmDialog(
      context,
      title: context.tr('discard_title'),
      message: context.tr('discard_msg'),
      confirmLabel: context.tr('discard'),
      destructive: true,
    );
    if (leave && mounted) context.pop();
  }

  Listing _build(ListingStatus status) {
    final user = ref.read(sessionProvider).user!;
    final base = _existing;
    return Listing(
      id: base?.id ?? MockIds.next('l'),
      title: _title.text.trim().isEmpty ? Catalog.byId(_categoryId!).en : _title.text.trim(),
      categoryId: _categoryId!,
      breed: _breed.text.trim().isEmpty ? null : _breed.text.trim(),
      age: _age.text.trim().isEmpty ? null : _age.text.trim(),
      quantity: int.tryParse(_qty.text.trim()) ?? 1,
      price: Fmt.parsePrice(_price.text) ?? 0,
      city: _city ?? user.city ?? '',
      description: _desc.text.trim(),
      photos: List.of(_photos),
      status: status,
      type: _type,
      sellerId: base?.sellerId ?? MockIds.currentUser,
      sellerName: user.name,
      sellerPhone: user.phone,
      sellerSince: user.createdAt,
      createdAt: base?.createdAt ?? DateTime.now(),
    );
  }

  Future<void> _save(ListingStatus status) async {
    if (_categoryId == null) {
      showSnack(context, context.tr('v_category_first'), error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      await ref.read(listingRepositoryProvider).save(_build(status));
      if (!mounted) return;
      invalidateListings(ref);
      showSnack(context, context.tr(status == ListingStatus.draft ? 'draft_saved' : 'listing_published'));
      if (status == ListingStatus.draft) {
        context.pop();
      } else {
        context.pushReplacement(Routes.myListings);
      }
    } on AppException catch (e) {
      if (mounted) showSnack(context, context.tr('err_${e.code}'), error: true);
    } catch (_) {
      if (mounted) showSnack(context, context.tr('error_message'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickPhotos(ImageSource source) async {
    final picker = ImagePicker();
    try {
      final remaining = _maxPhotos - _photos.length;
      if (remaining <= 0) return;
      final List<XFile> files;
      if (source == ImageSource.camera) {
        final f = await picker.pickImage(source: source, maxWidth: 1600, imageQuality: 80);
        files = f == null ? [] : [f];
      } else {
        files = await picker.pickMultiImage(maxWidth: 1600, imageQuality: 80);
      }
      if (!mounted || files.isEmpty) return;
      setState(() {
        _photos.addAll(files.take(remaining).map((f) => f.path));
        _dirty = true;
      });
      if (files.length > remaining) showSnack(context, context.tr('max_photos'));
    } catch (_) {
      if (mounted) showSnack(context, context.tr('err_photo_permission'), error: true);
    }
  }

  Future<void> _improveWithAi({bool translate = false}) async {
    if (_categoryId == null) return;
    final lang = context.lang;
    final target = translate ? (lang == 'ur' ? 'en' : 'ur') : lang;
    setState(() => _aiBusy = true);
    try {
      final text = await ref.read(aiRepositoryProvider).improveListingDescription(
            categoryId: _categoryId!,
            title: _title.text.trim(),
            breed: _breed.text.trim(),
            age: _age.text.trim(),
            quantity: int.tryParse(_qty.text) ?? 1,
            description: _desc.text,
            lang: target,
          );
      if (!mounted) return;
      final use = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(ctx.tr('ai_suggestion')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text),
                const SizedBox(height: 12),
                NoticeBanner(text: ctx.tr('ai_listing_note'), kind: NoticeKind.warning),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(ctx.tr('cancel'))),
            TextButton(onPressed: () => Navigator.of(ctx).pop(true), child: Text(ctx.tr('use_this'))),
          ],
        ),
      );
      if (use == true) setState(() => _desc.text = text);
    } catch (_) {
      if (mounted) showSnack(context, context.tr('err_ai_unavailable'), error: true);
    } finally {
      if (mounted) setState(() => _aiBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingExisting) {
      return Scaffold(appBar: AppBar(), body: const LoadingView());
    }
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: context.tr('back'),
            icon: Icon(_step == 0 ? Icons.close : Icons.arrow_back),
            onPressed: _back,
          ),
          title: Text(context.tr(widget.editId == null ? 'post_listing' : 'edit_listing')),
          actions: [
            if (_categoryId != null)
              TextButton(
                onPressed: _saving ? null : () => _save(ListingStatus.draft),
                child: Text(context.tr('save_draft')),
              ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(6),
            child: LinearProgressIndicator(
              value: (_step + 1) / _steps,
              minHeight: 4,
              backgroundColor: AppColors.border,
            ),
          ),
        ),
        body: SafeArea(child: _stepBody(context)),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: _step == _steps - 1
                ? AppButton(
                    label: context.tr(_existing?.status == ListingStatus.active ? 'save_changes' : 'publish'),
                    icon: Icons.check,
                    loading: _saving,
                    onPressed: () => _save(ListingStatus.active),
                  )
                : AppButton(
                    label: context.tr('next'),
                    onPressed: (_step == 0 && _group == null) || (_step == 1 && _categoryId == null)
                        ? null
                        : _next,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _stepBody(BuildContext context) {
    final lang = context.lang;
    Widget title(String key, [String? subKey]) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpace.lg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr(key), style: Theme.of(context).textTheme.titleLarge),
              if (subKey != null) ...[
                const SizedBox(height: 4),
                Text(context.tr(subKey), style: Theme.of(context).textTheme.bodyMedium),
              ],
            ],
          ),
        );

    switch (_step) {
      case 0:
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            title('step_group'),
            SelectTile(
              emoji: '🦜',
              title: context.tr('birds'),
              selected: _group == AnimalGroup.birds,
              onTap: () => setState(() {
                if (_group != AnimalGroup.birds) _categoryId = null;
                _group = AnimalGroup.birds;
                _dirty = true;
              }),
            ),
            const SizedBox(height: 12),
            SelectTile(
              emoji: '🐐',
              title: context.tr('livestock'),
              selected: _group == AnimalGroup.livestock,
              onTap: () => setState(() {
                if (_group != AnimalGroup.livestock) _categoryId = null;
                _group = AnimalGroup.livestock;
                _dirty = true;
              }),
            ),
            const SizedBox(height: 12),
            SelectTile(
              icon: Icons.search,
              title: context.tr('type_wanted'),
              subtitle: context.tr('wanted_sub'),
              selected: _type == ListingType.wanted,
              compact: true,
              onTap: () => setState(() => _type =
                  _type == ListingType.wanted ? ListingType.sale : ListingType.wanted),
            ),
          ],
        );
      case 1:
        final cats = Catalog.ofGroup(_group ?? AnimalGroup.birds);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            title('step_type'),
            for (final c in cats) ...[
              SelectTile(
                emoji: c.emoji,
                title: c.label(lang),
                compact: true,
                selected: _categoryId == c.id,
                onTap: () => setState(() {
                  _categoryId = c.id;
                  _dirty = true;
                }),
              ),
              const SizedBox(height: 10),
            ],
            const SizedBox(height: 8),
            NoticeBanner(text: context.tr('protected_species_note'), kind: NoticeKind.warning),
          ],
        );
      case 2:
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            title('step_photos', 'step_photos_sub'),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                for (var i = 0; i < _photos.length; i++)
                  Stack(
                    fit: StackFit.expand,
                    children: [
                      AnimalAvatar(emoji: '📷', seed: _photos[i], photo: _photos[i], radius: AppRadius.sm),
                      PositionedDirectional(
                        top: 2,
                        end: 2,
                        child: IconButton(
                          tooltip: context.tr('remove'),
                          style: IconButton.styleFrom(backgroundColor: Colors.black54),
                          icon: const Icon(Icons.close, color: Colors.white, size: 18),
                          onPressed: () => setState(() => _photos.removeAt(i)),
                        ),
                      ),
                      if (i == 0)
                        PositionedDirectional(
                          bottom: 4,
                          start: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                            color: Colors.black54,
                            child: Text(context.tr('cover'),
                                style: const TextStyle(color: Colors.white, fontSize: 11)),
                          ),
                        ),
                    ],
                  ),
                if (_photos.length < _maxPhotos)
                  _AddPhotoTile(
                    onGallery: () => _pickPhotos(ImageSource.gallery),
                    onCamera: () => _pickPhotos(ImageSource.camera),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(context.trf('photos_count', {'n': '${_photos.length}', 'max': '$_maxPhotos'}),
                style: Theme.of(context).textTheme.bodySmall),
          ],
        );
      case 3:
        final breeds = Catalog.byId(_categoryId!).breeds;
        return Form(
          key: _detailsForm,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              title('step_details'),
              AppTextField(
                label: context.tr('listing_title'),
                controller: _title,
                hint: context.tr('listing_title_hint'),
                validatorKey: Validators.listingTitle,
                maxLength: 70,
                onChanged: (_) => _dirty = true,
              ),
              const SizedBox(height: 8),
              AppTextField(
                label: context.tr('breed_optional'),
                controller: _breed,
                onChanged: (_) => setState(() {}),
              ),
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
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: AppTextField(
                      label: context.tr('age_optional'),
                      controller: _age,
                      hint: context.tr('age_hint'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 110,
                    child: AppTextField(
                      label: context.tr('quantity'),
                      controller: _qty,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      validatorKey: Validators.quantity,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      case 4:
        return Form(
          key: _priceForm,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              title('step_price'),
              AppTextField(
                label: context.tr(_type == ListingType.wanted ? 'budget' : 'price'),
                controller: _price,
                prefixText: 'Rs ',
                keyboardType: TextInputType.number,
                textDirection: TextDirection.ltr,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)],
                validatorKey: Validators.price,
                onChanged: (_) => setState(() => _dirty = true),
              ),
              if (Fmt.parsePrice(_price.text) != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(Fmt.pkrCompact(Fmt.parsePrice(_price.text)!),
                      style: const TextStyle(color: AppColors.forest, fontWeight: FontWeight.w600)),
                ),
              const SizedBox(height: 20),
              CityField(
                city: _city,
                errorText: _cityError,
                onChanged: (c) => setState(() {
                  _city = c;
                  _cityError = null;
                }),
              ),
            ],
          ),
        );
      case 5:
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            title('step_description', 'step_description_sub'),
            AppTextField(
              label: context.tr('description'),
              controller: _desc,
              maxLines: 6,
              maxLength: 1000,
              hint: context.tr('description_hint'),
              onChanged: (_) => _dirty = true,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: AppButton(
                    label: context.tr('improve_with_ai'),
                    icon: Icons.auto_awesome,
                    variant: AppButtonVariant.secondary,
                    loading: _aiBusy,
                    onPressed: () => _improveWithAi(),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: AppButton(
                    label: context.tr('translate'),
                    icon: Icons.translate,
                    variant: AppButtonVariant.secondary,
                    onPressed: _aiBusy ? null : () => _improveWithAi(translate: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            NoticeBanner(text: context.tr('ai_listing_note')),
          ],
        );
      default:
        final preview = _build(ListingStatus.active);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            title('step_preview', 'step_preview_sub'),
            AppCard(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AspectRatio(
                    aspectRatio: 4 / 3,
                    child: AnimalAvatar(
                      emoji: preview.category.emoji,
                      seed: preview.id,
                      photo: preview.photos.isEmpty ? null : preview.photos.first,
                      radius: 0,
                      emojiSize: 80,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(Fmt.pkr(preview.price),
                            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.forest)),
                        Text(preview.title, style: Theme.of(context).textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text([
                          '${preview.category.emoji} ${preview.category.label(lang)}',
                          if (preview.breed != null) preview.breed!,
                          if (preview.age != null) preview.age!,
                          '× ${preview.quantity}',
                          preview.city,
                        ].join(' · ')),
                        if (preview.description.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(preview.description, style: Theme.of(context).textTheme.bodyMedium),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            for (final (i, label) in [
              (2, 'edit_photos'),
              (3, 'edit_details'),
              (4, 'edit_price_city'),
              (5, 'edit_description'),
            ])
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(context.tr(label)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => setState(() => _step = i),
              ),
            const SizedBox(height: 8),
            NoticeBanner(text: context.tr('publish_terms')),
          ],
        );
    }
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.onGallery, required this.onCamera});
  final VoidCallback onGallery;
  final VoidCallback onCamera;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        side: const BorderSide(color: AppColors.forest, width: 1.2),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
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
                    onGallery();
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.photo_camera_outlined),
                  title: Text(ctx.tr('take_photo')),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    onCamera();
                  },
                ),
              ],
            ),
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add_a_photo_outlined, color: AppColors.forest, size: 28),
            const SizedBox(height: 4),
            Text(context.tr('add_photo'),
                style: const TextStyle(color: AppColors.forest, fontWeight: FontWeight.w600, fontSize: 12.5)),
          ],
        ),
      ),
    );
  }
}
