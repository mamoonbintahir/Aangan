import 'dart:io';

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Shows a local/remote photo. With no photo it shows the optional bundled
/// [asset] image (e.g. assets/categories/goats.jpg) or, failing that, a short
/// text [label] on a soft tint — no emoji or clip-art.
/// Remote URLs are supported now so Phase 4 (Cloudinary) needs no UI change.
class AnimalAvatar extends StatelessWidget {
  const AnimalAvatar({
    super.key,
    this.label,
    this.asset,
    required this.seed,
    this.photo,
    this.size,
    this.radius = AppRadius.md,
    this.labelSize,
    this.semanticLabel,
  });

  final String? label;
  final String? asset;
  final String seed;
  final String? photo;
  final double? size;
  final double radius;
  final double? labelSize;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    Widget textTile() => Container(
          color: AppColors.tintFor(seed),
          alignment: Alignment.center,
          padding: const EdgeInsets.all(6),
          child: label == null || label!.isEmpty
              ? null
              : ExcludeSemantics(
                  child: Text(
                    label!,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: labelSize ?? (size == null ? 22 : (size! * 0.2).clamp(10, 22).toDouble()),
                      fontWeight: FontWeight.w700,
                      color: AppColors.forestDark,
                      height: 1.15,
                    ),
                  ),
                ),
        );
    Widget placeholder() => asset == null
        ? textTile()
        : Image.asset(asset!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => textTile());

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
