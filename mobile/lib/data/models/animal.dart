import '../catalog.dart';
import 'json_utils.dart';

enum AnimalSex { female, male, mixed, unknown }

/// A record in the user's private collection: one animal or a group.
class Animal {
  const Animal({
    required this.id,
    required this.categoryId,
    required this.createdAt,
    this.breed,
    this.name,
    this.photo,
    this.quantity = 1,
    this.sex = AnimalSex.unknown,
    this.birthDate,
    this.age,
    this.acquiredOn,
    this.notes,
  });

  final String id;
  final String categoryId;
  final String? breed;
  final String? name;
  final String? photo;
  final int quantity;
  final AnimalSex sex;

  /// Exact or estimated (from the age the owner entered).
  final DateTime? birthDate;
  final String? age; // legacy free text
  final DateTime? acquiredOn;
  final String? notes;
  final DateTime createdAt;

  AnimalCategory get category => Catalog.byId(categoryId);
  bool get isGroup => quantity > 1;
  bool get isFemale => sex == AnimalSex.female;

  /// Age in whole months today (null if unknown).
  int? ageInMonths([DateTime? now]) {
    final b = birthDate;
    if (b == null) return null;
    final n = now ?? DateTime.now();
    var m = (n.year - b.year) * 12 + n.month - b.month;
    if (n.day < b.day) m--;
    return m < 0 ? 0 : m;
  }

  String displayName(String lang) {
    if (name != null && name!.trim().isNotEmpty) return name!;
    final label = category.label(lang);
    return isGroup ? '$quantity $label' : label;
  }

  bool get isNew => id.startsWith('new_');

  factory Animal.fromJson(Map<String, dynamic> j) => Animal(
        id: j['id'] as String,
        categoryId: (j['categoryKey'] as String?) ?? '',
        breed: str(j['breed']),
        name: str(j['name']),
        photo: str(j['photo']),
        quantity: toInt(j['quantity'], 1),
        sex: AnimalSex.values.firstWhere((s) => s.name == j['sex'], orElse: () => AnimalSex.unknown),
        birthDate: parseDate(j['birthDate']),
        age: str(j['age']),
        acquiredOn: parseDate(j['acquiredOn']),
        notes: str(j['notes']),
        createdAt: parseDate(j['createdAt']) ?? DateTime.now(),
      );

  Map<String, dynamic> toApi() => {
        'categoryKey': categoryId,
        'breed': breed,
        'name': name,
        'photo': photo,
        'quantity': quantity,
        'sex': sex.name,
        if (birthDate != null) 'birthDate': birthDate!.toUtc().toIso8601String(),
        'age': age,
        'acquiredOn': acquiredOn?.toUtc().toIso8601String(),
        'notes': notes,
      };

  /// One-line summary passed to the AI as context.
  String get aiSummary {
    final m = ageInMonths();
    return [
      '$quantity × ${category.en}',
      if (sex != AnimalSex.unknown) 'sex: ${sex.name}',
      if (breed != null) 'breed: $breed',
      if (m != null) 'age: ${m ~/ 12} years ${m % 12} months',
    ].join(', ');
  }
}
