import '../catalog.dart';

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
  final String? age;
  final DateTime? acquiredOn;
  final String? notes;
  final DateTime createdAt;

  AnimalCategory get category => Catalog.byId(categoryId);
  bool get isGroup => quantity > 1;

  String displayName(String lang) {
    if (name != null && name!.trim().isNotEmpty) return name!;
    final label = category.label(lang);
    return isGroup ? '$quantity $label' : label;
  }

  /// One-line summary passed to the AI as context.
  String get aiSummary => [
        '$quantity × ${category.en}',
        if (breed != null) 'breed: $breed',
        if (age != null) 'age: $age',
      ].join(', ');
}
