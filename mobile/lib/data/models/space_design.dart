import '../catalog.dart';
import 'json_utils.dart';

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
    this.setupType,
    this.breed,
  });

  final String categoryId;
  final double lengthFt;
  final double widthFt;
  final double? heightFt;
  final bool indoor;
  final String city;
  final String? notes;
  final int? quantity;

  /// What the user wants to build (see SetupType keys in layout_engine.dart).
  final String? setupType;

  /// Optional breed/type (decides cage and nest sizes for birds).
  final String? breed;

  AnimalCategory get category => Catalog.byId(categoryId);
  double get areaSqFt => lengthFt * widthFt;

  factory SpaceInput.fromJson(Map<String, dynamic> j) => SpaceInput(
        categoryId: (j['categoryKey'] as String?) ?? '',
        lengthFt: toDouble(j['lengthFt']) ?? 1,
        widthFt: toDouble(j['widthFt']) ?? 1,
        heightFt: toDouble(j['heightFt']),
        indoor: j['indoor'] == true,
        city: (j['city'] as String?) ?? '',
        notes: str(j['notes']),
        setupType: str(j['setupType']),
        breed: str(j['breed']),
      );

  Map<String, dynamic> toApi({String? lang}) => compact({
        'categoryKey': categoryId,
        'lengthFt': lengthFt,
        'widthFt': widthFt,
        'heightFt': heightFt,
        'indoor': indoor,
        'city': city,
        'notes': notes,
        'setupType': setupType,
        'breed': breed,
        'lang': lang,
      });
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

  factory SpacePlan.fromJson(Map<String, dynamic> j) => SpacePlan(
        zones: ((j['zones'] as List?) ?? const [])
            .map((z) => asMap(z))
            .map((z) => PlanZone(key: '${z['key']}', share: toDouble(z['share']) ?? 0.25))
            .toList(),
        ventilation: strList(j['ventilation']),
        shade: strList(j['shade']),
        weather: strList(j['weather']),
        welfare: strList(j['welfare']),
        improvements: strList(j['improvements']),
      );

  Map<String, dynamic> toApi() => {
        'zones': [for (final z in zones) {'key': z.key, 'share': z.share}],
        'ventilation': ventilation,
        'shade': shade,
        'weather': weather,
        'welfare': welfare,
        'improvements': improvements,
      };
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

  bool get isNew => id.startsWith('new_');

  factory SpaceDesign.fromJson(Map<String, dynamic> j) => SpaceDesign(
        id: j['id'] as String,
        input: SpaceInput.fromJson(asMap(j['input'])),
        plan: SpacePlan.fromJson(asMap(j['plan'])),
        createdAt: parseDate(j['createdAt']) ?? DateTime.now(),
      );

  String title(String lang) =>
      '${input.category.label(lang)} · ${_n(input.lengthFt)}×${_n(input.widthFt)} ft';

  static String _n(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
}
