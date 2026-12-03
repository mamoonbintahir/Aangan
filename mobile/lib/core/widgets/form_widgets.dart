import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/catalog.dart';
import '../../data/pk_cities.dart';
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

/// Large selectable text tile. Used for categories,
/// interests, language and other single-choice pickers.
class SelectTile extends StatelessWidget {
  const SelectTile({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.icon,
    this.subtitle,
    this.compact = false,
  });

  final String title;
  final String? subtitle;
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
                if (icon != null) Icon(icon, size: 28, color: AppColors.forest),
                if (icon != null) const SizedBox(width: AppSpace.md),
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
    final lang = context.lang;
    final q = _query.trim().toLowerCase();
    final rows = <Widget>[];

    Widget tile(PkCity c, {bool showProvince = false}) {
      final isSel = c.name == widget.selected;
      final p = pkProvinces[c.province];
      return ListTile(
        title: Text(c.name),
        subtitle: showProvince && p != null ? Text(lang == 'ur' ? p.$2 : p.$1) : null,
        trailing: isSel ? const Icon(Icons.check, color: AppColors.forest) : null,
        selected: isSel,
        onTap: () => Navigator.of(context).pop(c.name),
      );
    }

    Widget header(String text) => Container(
          color: AppColors.cream,
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.forestDark)),
        );

    if (q.isEmpty) {
      rows.add(header(context.tr('major_cities')));
      for (final n in Catalog.majorCities) {
        final c = Catalog.city(n);
        if (c != null) rows.add(tile(c, showProvince: true));
      }
      for (final entry in pkProvinces.entries) {
        final list = pkCities.where((c) => c.province == entry.key).toList()
          ..sort((x, y) => x.name.compareTo(y.name));
        rows.add(header(lang == 'ur' ? entry.value.$2 : entry.value.$1));
        rows.addAll(list.map((c) => tile(c)));
      }
    } else {
      final hits = pkCities.where((c) => c.name.toLowerCase().contains(q)).toList()
        ..sort((x, y) {
          // Names starting with the query first, then A–Z.
          final sx = x.name.toLowerCase().startsWith(q) ? 0 : 1;
          final sy = y.name.toLowerCase().startsWith(q) ? 0 : 1;
          return sx != sy ? sx - sy : x.name.compareTo(y.name);
        });
      rows.addAll(hits.map((c) => tile(c, showProvince: true)));
      final typed = _query.trim().replaceAll(RegExp(r'\s+'), ' ');
      final exact = hits.any((c) => c.name.toLowerCase() == q);
      if (!exact && Catalog.isValidCustomCity(typed)) {
        rows.add(ListTile(
          key: const Key('custom_city'),
          leading: const Icon(Icons.add_location_alt_outlined, color: AppColors.forest),
          title: Text(context.trf('use_custom_city', {'city': typed})),
          subtitle: Text(context.tr('custom_city_help')),
          onTap: () => Navigator.of(context).pop(typed),
        ));
      }
    }

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.85,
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
            child: rows.isEmpty
                ? Center(child: Text(context.tr('no_results')))
                : ListView(children: rows),
          ),
        ],
      ),
    );
  }
}
