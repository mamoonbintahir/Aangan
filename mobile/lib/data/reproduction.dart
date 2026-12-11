// Typical reproduction figures (same values as the backend's
// src/data/reproduction.js). Used for instant previews and in demo mode;
// the server catalog overrides them when available. Always shown as estimates.
library;

enum BreedingKind { birth, clutch }

class Repro {
  const Repro({
    required this.kind,
    required this.days,
    required this.min,
    required this.max,
    required this.youngMin,
    required this.youngMax,
    this.breeds = const {},
  });

  final BreedingKind kind;

  /// Gestation (livestock: mating → birth) or incubation (birds) in days.
  final int days;
  final int min;
  final int max;

  /// Typical young per birth / eggs per clutch.
  final int youngMin;
  final int youngMax;
  final Map<String, Repro> breeds;

  Repro forBreed(String? breed) => (breed != null ? breeds[breed] : null) ?? this;

  DateTime expected(DateTime start) => start.add(Duration(days: days));
  DateTime earliest(DateTime start) => start.add(Duration(days: min));
  DateTime latest(DateTime start) => start.add(Duration(days: max));

  factory Repro.fromJson(Map<String, dynamic> j) {
    final young = (j['young'] as List?)?.cast<num>() ?? const [1, 1];
    return Repro(
      kind: j['kind'] == 'clutch' ? BreedingKind.clutch : BreedingKind.birth,
      days: (j['days'] as num).toInt(),
      min: ((j['min'] ?? j['days']) as num).toInt(),
      max: ((j['max'] ?? j['days']) as num).toInt(),
      youngMin: young.first.toInt(),
      youngMax: young.last.toInt(),
      breeds: ((j['breeds'] as Map?) ?? const {}).map(
        (k, v) => MapEntry('$k', Repro.fromJson({'kind': j['kind'], ...Map<String, dynamic>.from(v as Map)})),
      ),
    );
  }
}

const _b = BreedingKind.birth;
const _c = BreedingKind.clutch;

/// Defaults keyed by category id.
const reproDefaults = <String, Repro>{
  'goats': Repro(kind: _b, days: 150, min: 145, max: 155, youngMin: 1, youngMax: 3),
  'sheep': Repro(kind: _b, days: 147, min: 144, max: 152, youngMin: 1, youngMax: 2),
  'cows': Repro(kind: _b, days: 283, min: 279, max: 290, youngMin: 1, youngMax: 1),
  'buffaloes': Repro(kind: _b, days: 310, min: 300, max: 320, youngMin: 1, youngMax: 1),
  'parrots': Repro(kind: _c, days: 21, min: 18, max: 27, youngMin: 3, youngMax: 6, breeds: {
    'Cockatiel': Repro(kind: _c, days: 19, min: 18, max: 21, youngMin: 4, youngMax: 6),
    'Lutino Cockatiel': Repro(kind: _c, days: 19, min: 18, max: 21, youngMin: 4, youngMax: 6),
    'Budgerigar': Repro(kind: _c, days: 18, min: 17, max: 20, youngMin: 4, youngMax: 8),
    'Sun Conure': Repro(kind: _c, days: 24, min: 23, max: 27, youngMin: 3, youngMax: 5),
    'Green-cheeked Conure': Repro(kind: _c, days: 23, min: 22, max: 25, youngMin: 4, youngMax: 6),
  }),
  'lovebirds': Repro(kind: _c, days: 23, min: 22, max: 25, youngMin: 4, youngMax: 6),
  'finches': Repro(kind: _c, days: 14, min: 12, max: 16, youngMin: 4, youngMax: 6, breeds: {
    'Zebra Finch': Repro(kind: _c, days: 14, min: 12, max: 16, youngMin: 4, youngMax: 6),
    'Gouldian Finch': Repro(kind: _c, days: 15, min: 14, max: 16, youngMin: 4, youngMax: 6),
    'Society Finch': Repro(kind: _c, days: 15, min: 14, max: 16, youngMin: 4, youngMax: 6),
    'Java Sparrow': Repro(kind: _c, days: 14, min: 13, max: 15, youngMin: 3, youngMax: 6),
  }),
  'pigeons': Repro(kind: _c, days: 18, min: 17, max: 19, youngMin: 2, youngMax: 2),
  'doves': Repro(kind: _c, days: 14, min: 13, max: 15, youngMin: 2, youngMax: 2, breeds: {
    'Diamond Dove': Repro(kind: _c, days: 13, min: 13, max: 14, youngMin: 2, youngMax: 2),
  }),
  'poultry': Repro(kind: _c, days: 21, min: 20, max: 22, youngMin: 8, youngMax: 15),
};
