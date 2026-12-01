import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/catalog.dart';
import '../l10n/app_strings.dart';
import '../theme/app_colors.dart';

/// Text field with the label above it. [validatorKey] returns an l10n key.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hint,
    this.helper,
    this.validatorKey,
    this.keyboardType,
    this.inputFormatters,
    this.maxLines = 1,
    this.maxLength,
    this.prefixText,
    this.suffixText,
    this.textInputAction,
    this.onChanged,
    this.enabled = true,
    this.autofocus = false,
    this.textDirection,
  });

  final String label;
  final TextEditingController? controller;
  final String? hint;
  final String? helper;
  final String? Function(String?)? validatorKey;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int maxLines;
  final int? maxLength;
  final String? prefixText;
  final String? suffixText;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final bool autofocus;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
        const SizedBox(height: AppSpace.sm),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          maxLines: maxLines,
          maxLength: maxLength,
          enabled: enabled,
          autofocus: autofocus,
          textDirection: textDirection,
          textInputAction: textInputAction,
          onChanged: onChanged,
          validator: validatorKey == null
              ? null
              : (v) {
                  final key = validatorKey!(v);
                  return key == null ? null : context.tr(key);
                },
          decoration: InputDecoration(
            hintText: hint,
            helperText: helper,
            helperMaxLines: 2,
            prefixText: prefixText,
            suffixText: suffixText,
          ),
        ),
      ],
    );
  }
}

/// Large selectable tile with an emoji or icon. Used for categories,
/// interests, language and other single-choice pickers.
class SelectTile extends StatelessWidget {
  const SelectTile({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.emoji,
    this.icon,
    this.subtitle,
    this.compact = false,
  });

  final String title;
  final String? subtitle;
  final String? emoji;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppRadius.md);
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? AppColors.sage : AppColors.white,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? AppColors.forest : AppColors.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.all(compact ? AppSpace.md : AppSpace.lg),
            child: Row(
              children: [
                if (emoji != null)
                  ExcludeSemantics(
                    child: Text(emoji!, style: TextStyle(fontSize: compact ? 26 : 32)),
                  ),
                if (icon != null) Icon(icon, size: 28, color: AppColors.forest),
                if (emoji != null || icon != null) const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w600)),
                      if (subtitle != null)
                        Text(subtitle!,
                            style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
                // Status is shown with an icon too, never colour alone.
                Icon(
                  selected ? Icons.check_circle : Icons.circle_outlined,
                  color: selected ? AppColors.forest : AppColors.border,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Tappable field that opens the searchable city sheet.
class CityField extends StatelessWidget {
  const CityField({
    super.key,
    required this.city,
    required this.onChanged,
    this.errorText,
  });

  final String? city;
  final ValueChanged<String> onChanged;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(context.tr('city'),
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
        const SizedBox(height: AppSpace.sm),
        InkWell(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          onTap: () async {
            final picked = await showCityPicker(context, selected: city);
            if (picked != null) onChanged(picked);
          },
          child: InputDecorator(
            decoration: InputDecoration(
              errorText: errorText,
              suffixIcon: const Icon(Icons.expand_more),
              prefixIcon: const Icon(Icons.location_on_outlined),
            ),
            child: Text(
              city ?? context.tr('select_city'),
              style: TextStyle(
                fontSize: 16,
                color: city == null ? AppColors.textMuted : AppColors.charcoal,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

Future<String?> showCityPicker(BuildContext context, {String? selected}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => _CitySheet(selected: selected),
  );
}

class _CitySheet extends StatefulWidget {
  const _CitySheet({this.selected});
  final String? selected;

  @override
  State<_CitySheet> createState() => _CitySheetState();
}

class _CitySheetState extends State<_CitySheet> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final cities = Catalog.cities
        .where((c) => c.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.8,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: context.tr('search_city'),
              ),
            ),
          ),
          Expanded(
            child: cities.isEmpty
                ? Center(child: Text(context.tr('no_results')))
                : ListView.builder(
                    itemCount: cities.length,
                    itemBuilder: (ctx, i) {
                      final c = cities[i];
                      final isSel = c == widget.selected;
                      return ListTile(
                        title: Text(c),
                        trailing: isSel
                            ? const Icon(Icons.check, color: AppColors.forest)
                            : null,
                        selected: isSel,
                        onTap: () => Navigator.of(context).pop(c),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
