import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/animal_avatar.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/state_views.dart';
import '../../data/models/animal.dart';
import '../../data/providers.dart';
import '../my_animals/animal_providers.dart';
import 'community_providers.dart';

/// Write a post: text, up to 6 photos and optionally one animal from
/// your collection (shared as a snapshot: breed, sex, age, births).
class ComposePostScreen extends ConsumerStatefulWidget {
  const ComposePostScreen({super.key, this.animalId});
  final String? animalId;

  @override
  ConsumerState<ComposePostScreen> createState() => _ComposePostScreenState();
}

class _ComposePostScreenState extends ConsumerState<ComposePostScreen> {
  final _text = TextEditingController();
  final List<String> _photos = [];
  String? _animalId;
  bool _posting = false;

  @override
  void initState() {
    super.initState();
    _animalId = widget.animalId;
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _addPhotos() async {
    try {
      final files = await ImagePicker().pickMultiImage(maxWidth: 1600, imageQuality: 80);
      if (!mounted || files.isEmpty) return;
      setState(() {
        _photos.addAll(files.map((f) => f.path));
        while (_photos.length > 6) {
          _photos.removeLast();
        }
      });
    } catch (_) {
      if (mounted) showSnack(context, context.tr('err_photo_permission'), error: true);
    }
  }

  bool get _canPost => _text.text.trim().isNotEmpty || _photos.isNotEmpty || _animalId != null;

  Future<void> _post() async {
    if (!_canPost) return;
    setState(() => _posting = true);
    try {
      final p = await ref.read(feedRepositoryProvider).create(
            text: _text.text.trim(),
            photos: List.of(_photos),
            animalId: _animalId,
          );
      ref.read(feedProvider.notifier).prepend(p);
      if (!mounted) return;
      showSnack(context, context.tr('post_done'));
      context.pop();
    } catch (e) {
      if (mounted) showSnack(context, context.trError(e), error: true);
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final animals = ref.watch(animalsProvider).valueOrNull ?? const <Animal>[];

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('new_post'))),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextField(
              controller: _text,
              maxLines: 6,
              minLines: 4,
              maxLength: 2000,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(hintText: context.tr('post_hint')),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in _photos)
                  Stack(
                    children: [
                      AnimalAvatar(emoji: '📷', seed: p, photo: p, size: 86, radius: 10, emojiSize: 24),
                      PositionedDirectional(
                        top: 0,
                        end: 0,
                        child: InkWell(
                          onTap: () => setState(() => _photos.remove(p)),
                          child: const CircleAvatar(
                            radius: 12,
                            backgroundColor: Colors.black54,
                            child: Icon(Icons.close, size: 14, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                if (_photos.length < 6)
                  OutlinedButton.icon(
                    onPressed: _addPhotos,
                    icon: const Icon(Icons.add_photo_alternate_outlined),
                    label: Text(context.tr('add_photos')),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            Text(context.tr('share_animal_optional'), style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            if (animals.isEmpty)
              Text(context.tr('no_animals_to_share'), style: Theme.of(context).textTheme.bodySmall)
            else
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final a in animals)
                    ChoiceChip(
                      avatar: Text(a.category.emoji),
                      label: Text(a.displayName(lang)),
                      selected: _animalId == a.id,
                      onSelected: (sel) => setState(() => _animalId = sel ? a.id : null),
                    ),
                ],
              ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.mutedBlue, borderRadius: BorderRadius.circular(AppRadius.sm)),
              child: Text(context.tr('community_rules'), style: Theme.of(context).textTheme.bodySmall),
            ),
            const SizedBox(height: 16),
            AppButton(label: context.tr('post_btn'), loading: _posting, onPressed: _canPost ? _post : null),
          ],
        ),
      ),
    );
  }
}
