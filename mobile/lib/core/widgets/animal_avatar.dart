import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Shows a local/remote photo, or an emoji on a soft tint when there is none.
/// Remote URLs are supported now so Phase 4 (Cloudinary) needs no UI change.
class AnimalAvatar extends StatelessWidget {
  const AnimalAvatar({
    super.key,
    required this.emoji,
    required this.seed,
    this.photo,
    this.size,
    this.radius = AppRadius.md,
    this.emojiSize = 40,
    this.semanticLabel,
  });

  final String emoji;
  final String seed;
  final String? photo;
  final double? size;
  final double radius;
  final double emojiSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    Widget placeholder() => Container(
          color: AppColors.tintFor(seed),
          alignment: Alignment.center,
          child: ExcludeSemantics(
            child: Text(emoji, style: TextStyle(fontSize: emojiSize)),
          ),
        );

    Widget content;
    final p = photo;
    if (p == null || p.isEmpty) {
      content = placeholder();
    } else if (p.startsWith('http')) {
      content = Image.network(
        p,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => placeholder(),
        loadingBuilder: (ctx, child, progress) =>
            progress == null ? child : Container(color: AppColors.tintFor(seed)),
      );
    } else {
      content = Image.file(
        File(p),
        fit: BoxFit.cover,
        cacheWidth: 800,
        errorBuilder: (_, __, ___) => placeholder(),
      );
    }

    return Semantics(
      image: true,
      label: semanticLabel,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: SizedBox(width: size, height: size, child: content),
      ),
    );
  }
}
