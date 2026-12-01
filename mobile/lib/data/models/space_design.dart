import '../catalog.dart';

class SpaceInput {
  const SpaceInput({
    required this.categoryId,
    required this.lengthFt,
    required this.widthFt,
    required this.indoor,
    required this.city,
    this.heightFt,
    this.notes,
    this.quantity,
  });

  final String categoryId;
  final double lengthFt;
  final double widthFt;
  final double? heightFt;
  final bool indoor;
  final String city;
  final String? notes;
  final int? quantity;

  AnimalCategory get category => Catalog.byId(categoryId);
  double get areaSqFt => lengthFt * widthFt;
}

class PlanZone {
  const PlanZone({required this.key, required this.share});

  /// l10n key, e.g. `zone_shelter`.
  final String key;

  /// Fraction of the floor shown in the conceptual layout (sums to 1).
  final double share;
}

class SpacePlan {
  const SpacePlan({
    required this.zones,
    required this.ventilation,
    required this.shade,
    required this.weather,
    required this.welfare,
    required this.improvements,
    this.isDemo = false,
  });

  final List<PlanZone> zones;
  final List<String> ventilation;
  final List<String> shade;
  final List<String> weather;
  final List<String> welfare;
  final List<String> improvements;
  final bool isDemo;
}

class SpaceDesign {
  const SpaceDesign({
    required this.id,
    required this.input,
    required this.plan,
    required this.createdAt,
  });

  final String id;
  final SpaceInput input;
  final SpacePlan plan;
  final DateTime createdAt;

  String title(String lang) =>
      '${input.category.label(lang)} · ${_n(input.lengthFt)}×${_n(input.widthFt)} ft';

  static String _n(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}
