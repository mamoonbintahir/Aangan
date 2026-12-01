import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_button.dart';
import '../../core/widgets/form_widgets.dart';
import '../../data/catalog.dart';
import '../../data/models/listing.dart';
import 'market_providers.dart';

Future<void> showFilterSheet(BuildContext context, WidgetRef ref) async {
  final result = await showModalBottomSheet<ListingQuery>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _FilterSheet(initial: ref.read(listingQueryProvider)),
  );
  if (result != null) ref.read(listingQueryProvider.notifier).state = result;
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial});
  final ListingQuery initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late AnimalGroup? _group = widget.initial.group;
  late String? _categoryId = widget.initial.categoryId;
  late String? _city = widget.initial.city;
  late ListingType? _type = widget.initial.type;
  late final _min = TextEditingController(text: widget.initial.minPrice?.toString() ?? '');
  late final _max = TextEditingController(text: widget.initial.maxPrice?.toString() ?? '');
  String? _priceError;

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  void _apply() {
    final min = _min.text.isEmpty ? null : Fmt.parsePrice(_min.text);
    final max = _max.text.isEmpty ? null : Fmt.parsePrice(_max.text);
    if (min != null && max != null && min > max) {
      setState(() => _priceError = context.tr('v_price_range'));
      return;
    }
    Navigator.of(context).pop(ListingQuery(
      text: widget.initial.text,
      sort: widget.initial.sort,
      group: _categoryId == null ? _group : null,
      categoryId: _categoryId,
      city: _city,
      minPrice: min,
      maxPrice: max,
      type: _type,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.lang;
    final categories = _group == null ? Catalog.categories : Catalog.ofGroup(_group!);
    final digits = [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(9)];

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.85,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(child: Text(context.tr('filters'), style: Theme.of(context).textTheme.titleLarge)),
                  TextButton(
                    onPressed: () => setState(() {
                      _group = null;
                      _categoryId = null;
                      _city = null;
                      _type = null;
                      _min.clear();
                      _max.clear();
                      _priceError = null;
                    }),
                    child: Text(context.tr('reset')),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _label(context.tr('category')),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final g in AnimalGroup.values)
                        ChoiceChip(
                          label: Text(context.tr(g.name)),
                          selected: _group == g,
                          onSelected: (sel) => setState(() {
                            _group = sel ? g : null;
                            _categoryId = null;
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final c in categories)
                        FilterChip(
                          label: Text('${c.emoji} ${c.label(lang)}'),
                          selected: _categoryId == c.id,
                          onSelected: (sel) => setState(() => _categoryId = sel ? c.id : null),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xl),
                  _label(context.tr('listing_type')),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final t in ListingType.values)
                        ChoiceChip(
                          label: Text(context.tr('type_${t.name}')),
                          selected: _type == t,
                          onSelected: (sel) => setState(() => _type = sel ? t : null),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xl),
                  _label(context.tr('price_range')),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _min,
                          keyboardType: TextInputType.number,
                          inputFormatters: digits,
                          decoration: InputDecoration(hintText: context.tr('min'), prefixText: 'Rs '),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          controller: _max,
                          keyboardType: TextInputType.number,
                          inputFormatters: digits,
                          decoration: InputDecoration(hintText: context.tr('max'), prefixText: 'Rs '),
                        ),
                      ),
                    ],
                  ),
                  if (_priceError != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(_priceError!, style: const TextStyle(color: AppColors.error)),
                    ),
                  const SizedBox(height: AppSpace.xl),
                  CityField(city: _city, onChanged: (c) => setState(() => _city = c)),
                  if (_city != null)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        onPressed: () => setState(() => _city = null),
                        child: Text(context.tr('all_cities')),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: AppButton(label: context.tr('show_results'), onPressed: _apply),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
      );
}
