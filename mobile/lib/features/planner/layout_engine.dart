// Smart Space Planner layout engine.
//
// Turns the user's space (length × width × height, indoor/outdoor), the
// animal and the kind of setup they want to build into 2–3 concrete layout
// options. Each option has: a floor plan in feet (zones as rectangles), a list
// of things to build with sizes, key specifications, a guideline capacity and
// a prompt for an AI sample picture.
//
// Sizes follow common Pakistani fancier/livestock-department practice and
// international welfare guidance (rounded). They are planning guidance, not
// engineering drawings; the UI says so.

import 'dart:math' as math;

import '../../data/catalog.dart';
import '../../data/models/space_design.dart';

enum SetupType { cageRack, aviary, loft, coopRun, tieStall, loosePen, machan }

extension SetupTypeX on SetupType {
  String get key => switch (this) {
        SetupType.cageRack => 'cage_rack',
        SetupType.aviary => 'aviary',
        SetupType.loft => 'loft',
        SetupType.coopRun => 'coop_run',
        SetupType.tieStall => 'tie_stall',
        SetupType.loosePen => 'loose_pen',
        SetupType.machan => 'machan',
      };

  static SetupType? fromKey(String? k) {
    for (final s in SetupType.values) {
      if (s.key == k) return s;
    }
    return null;
  }
}

/// Setups that make sense for a category, best first.
List<SetupType> setupsFor(String categoryId) => switch (categoryId) {
      'parrots' || 'lovebirds' || 'finches' || 'doves' => [SetupType.cageRack, SetupType.aviary],
      'pigeons' => [SetupType.loft, SetupType.aviary],
      'poultry' => [SetupType.coopRun],
      'goats' || 'sheep' => [SetupType.machan, SetupType.loosePen],
      'cows' || 'buffaloes' || 'bulls' => [SetupType.tieStall, SetupType.loosePen],
      _ => [SetupType.aviary, SetupType.loosePen],
    };

class LayoutZone {
  const LayoutZone(this.label, this.x, this.y, this.w, this.h, {this.tone = 0});
  final String label;
  final double x, y, w, h; // feet; x along length, y along width
  final int tone;
}

class BuildItem {
  const BuildItem(this.name, this.size, this.qty);
  final String name;
  final String size;
  final String qty;
}

class LayoutOption {
  const LayoutOption({
    required this.title,
    required this.summary,
    required this.zones,
    required this.items,
    required this.specs,
    required this.capacity,
    required this.pros,
    required this.cons,
    required this.imagePrompt,
  });
  final String title;
  final String summary;
  final List<LayoutZone> zones;
  final List<BuildItem> items;
  final List<(String, String)> specs;
  final String capacity;
  final List<String> pros;
  final List<String> cons;
  final String imagePrompt;
}

// ---------------------------------------------------------------- formatting

String _t(String lang, String en, String ur) => lang == 'ur' ? ur : en;

/// 8.5 -> "8 ft 6 in", 8 -> "8 ft".
String ftIn(double ft) {
  final inches = (ft * 12).round();
  final f = inches ~/ 12, r = inches % 12;
  return r == 0 ? '$f ft' : (f == 0 ? '$r in' : '$f ft $r in');
}

String _cm(num inches) => '${(inches * 2.54).round()}';

/// [24, 16, 16] -> "24 × 16 × 16 in (61 × 41 × 41 cm)".
String sizeIn(List<num> d) => '${d.map(_n).join(' × ')} in (${d.map(_cm).join(' × ')} cm)';

String _n(num v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);

String _area(double sqft) => '${sqft.round()} sq ft (${(sqft * 0.0929).toStringAsFixed(1)} m²)';

String _fmtDims(double w, double h) => '${ftIn(w)} × ${ftIn(h)}';

// ------------------------------------------------------------- species data

class _Bird {
  const _Bird(this.en, this.cage, this.nest, this.barMm, this.perch, this.sqftPerPair, this.minHeightFt);
  final String en;
  final List<int> cage; // breeding cage W × D × H, inches
  final List<int> nest; // nest box W × D × H, inches
  final int barMm; // max bar spacing / mesh opening
  final String perch; // perch diameter
  final double sqftPerPair; // aviary floor per pair
  final double minHeightFt;
}

const _budgie = _Bird('budgerigars', [24, 16, 16], [10, 6, 6], 12, '12–15 mm', 4, 6);
const _cockatiel = _Bird('cockatiels', [36, 18, 18], [12, 12, 14], 15, '18–25 mm', 10, 6.5);
const _conure = _Bird('conures', [36, 24, 24], [12, 12, 16], 18, '20–25 mm', 12, 6.5);
const _lovebird = _Bird('lovebirds', [24, 18, 18], [10, 8, 8], 12, '15–18 mm', 6, 6);
const _finch = _Bird('finches', [24, 12, 12], [5, 5, 5], 10, '10–12 mm', 3, 6);
const _dove = _Bird('doves', [24, 18, 18], [6, 6, 3], 12, '15–20 mm', 6, 6);
const _pigeon = _Bird('pigeons', [24, 12, 12], [24, 12, 12], 25, 'V-perch 12 × 10 in', 6, 7);

_Bird _birdFor(String categoryId, String? breed) {
  final b = (breed ?? '').toLowerCase();
  switch (categoryId) {
    case 'parrots':
      if (b.contains('budger')) return _budgie;
      if (b.contains('conure')) return _conure;
      return _cockatiel; // cockatiel, or no type chosen: the roomier size is the safe default
    case 'lovebirds':
      return _lovebird;
    case 'finches':
      return _finch;
    case 'doves':
      return _dove;
    case 'pigeons':
      return _pigeon;
  }
  return _budgie;
}

class _Stock {
  const _Stock(this.en, this.ur, this.covered, this.open, this.stallL, this.stallW, this.manger, this.gateFt, this.wallFt);
  final String en, ur;
  final double covered; // sq ft covered per adult
  final double open; // sq ft open yard per adult
  final double stallL, stallW; // tie stall standing space (ft)
  final double manger; // feeding front per animal (ft)
  final double gateFt;
  final double wallFt;
}

const _stock = <String, _Stock>{
  'goats': _Stock('goats', 'بکریاں', 12, 24, 0, 0, 1.25, 4, 4.5),
  'sheep': _Stock('sheep', 'بھیڑیں', 10, 20, 0, 0, 1.0, 4, 4),
  'cows': _Stock('cows', 'گائیں', 40, 80, 6, 3.5, 2.5, 8, 5),
  'buffaloes': _Stock('buffaloes', 'بھینسیں', 45, 90, 6.5, 4, 2.5, 8, 5),
  'bulls': _Stock('bulls', 'بیل', 60, 120, 7, 4, 2.5, 8, 5.5),
};

// ------------------------------------------------------------------ engine

List<LayoutOption> buildOptions(SpaceInput input, String lang) {
  final setup = SetupTypeX.fromKey(input.setupType) ?? setupsFor(input.categoryId).first;
  final opts = switch (setup) {
    SetupType.cageRack => _cageRack(input, lang),
    SetupType.aviary => _aviary(input, lang),
    SetupType.loft => _loft(input, lang),
    SetupType.coopRun => _coop(input, lang),
    SetupType.tieStall => _tieStall(input, lang),
    SetupType.loosePen => _loosePen(input, lang),
    SetupType.machan => _machan(input, lang),
  };
  return opts.isEmpty ? [_tooSmall(input, lang, setup)] : opts;
}

String _place(SpaceInput i) => i.indoor ? 'inside a room of a Pakistani house' : 'in a backyard / rooftop in Pakistan';

LayoutOption _tooSmall(SpaceInput i, String lang, SetupType s) => LayoutOption(
      title: _t(lang, 'Space is too small for this setup', 'یہ جگہ اس سیٹ اپ کے لیے چھوٹی ہے'),
      summary: _t(lang, 'Try a bigger area, a taller height, or another setup type.',
          'بڑی جگہ، زیادہ اونچائی یا کوئی اور سیٹ اپ آزمائیں۔'),
      zones: [LayoutZone(_t(lang, 'Your space', 'آپ کی جگہ'), 0, 0, i.lengthFt, i.widthFt)],
      items: const [],
      specs: const [],
      capacity: _t(lang, 'Not enough room for a welfare-friendly layout.', 'جانوروں کے آرام کے لیے کافی جگہ نہیں۔'),
      pros: const [],
      cons: const [],
      imagePrompt: 'Realistic photo of a small ${s.key.replaceAll('_', ' ')} for animals ${_place(i)}, daylight, no people, no text',
    );

// ---- Bird breeding cage rack ----------------------------------------------

List<LayoutOption> _cageRack(SpaceInput i, String lang) {
  final b = _birdFor(i.categoryId, i.breed);
  final L = i.lengthFt, W = i.widthFt, H = i.heightFt ?? 8;
  final cw = b.cage[0] / 12 + 0.1, cd = b.cage[1] / 12, ch = b.cage[2] / 12;
  final tiers = ((H - 1.5 - 1.0) / (ch + 0.25)).floor().clamp(1, 4);
  const aisle = 3.0;
  final perRowL = ((L - 0.5) / cw).floor();
  final perRowW = ((W - cd - 0.5) / cw).floor();
  final out = <LayoutOption>[];

  List<BuildItem> items(int cages) => [
        BuildItem(_t(lang, 'Breeding cage (one pair each)', 'بریڈنگ پنجرہ (ہر ایک میں ایک جوڑا)'), sizeIn(b.cage), '$cages'),
        BuildItem(_t(lang, 'Nest box (outside, on the cage side)', 'نیسٹ باکس (پنجرے کی سائیڈ پر باہر)'), sizeIn(b.nest), '$cages'),
        BuildItem(_t(lang, 'Natural wood perches', 'قدرتی لکڑی کے اڈے'), b.perch, '${cages * 2}'),
        BuildItem(_t(lang, 'Feed + water cups', 'دانے اور پانی کے کپ'), _t(lang, 'clip-on, outside access', 'باہر سے بھرنے والے'), '${cages * 2}'),
        BuildItem(_t(lang, 'Rack frame (steel angle / pipe)', 'ریک کا فریم (لوہے کا اینگل / پائپ)'),
            '${_t(lang, '$tiers tiers, lowest 18 in off floor', '$tiers منزلیں، نیچے والی فرش سے 18 انچ اوپر')}', '1'),
      ];

  List<(String, String)> specs() => [
        (_t(lang, 'Bar spacing', 'سلاخوں کا فاصلہ'), '≤ ${b.barMm} mm'),
        (_t(lang, 'Tiers', 'منزلیں'), '$tiers × ${ftIn(ch)} (${_t(lang, 'room height', 'کمرے کی اونچائی')} ${ftIn(H)})'),
        (_t(lang, 'Walking aisle', 'چلنے کا راستہ'), '≥ ${ftIn(aisle)}'),
        (_t(lang, 'Ventilation', 'ہوا کا گزر'),
            _t(lang, 'window or exhaust fan; openings ≈ 1/10 of floor area', 'کھڑکی یا ایگزاسٹ فین؛ فرش کے رقبے کا تقریباً دسواں حصہ کھلا')),
        (_t(lang, 'Light', 'روشنی'), _t(lang, '12–14 hours a day, no direct afternoon sun', 'دن میں 12–14 گھنٹے، دوپہر کی براہِ راست دھوپ نہیں')),
      ];

  String cap(int n) => _t(lang, 'Fits $n breeding cages = $n pairs of ${b.en}.', '$n بریڈنگ پنجرے = $n جوڑے۔');

  // A: single wall
  if (W >= cd + aisle && perRowL >= 1) {
    final n = perRowL * tiers;
    out.add(LayoutOption(
      title: _t(lang, 'Single-wall rack', 'ایک دیوار والا ریک'),
      summary: _t(lang, 'All cages on one long wall, $tiers tiers high. Easiest to clean and feed.',
          'تمام پنجرے ایک لمبی دیوار پر، $tiers منزلیں۔ صفائی اور خوراک سب سے آسان۔'),
      zones: [
        LayoutZone('${_t(lang, 'Cage rack', 'پنجروں کا ریک')} ($perRowL × $tiers)', 0, 0, L, cd, tone: 1),
        LayoutZone(_t(lang, 'Aisle', 'راستہ'), 0, cd, L, W - cd),
        if (W - cd >= aisle + 2.5)
          LayoutZone(_t(lang, 'Feed store', 'دانہ اسٹور'), L - math.min(4, L / 3), W - 2.5, math.min(4, L / 3), 2.5, tone: 2),
      ],
      items: items(n),
      specs: specs(),
      capacity: cap(n),
      pros: [_t(lang, 'Simple and cheap', 'سادہ اور سستا'), _t(lang, 'Good air flow in front of cages', 'پنجروں کے سامنے اچھی ہوا')],
      cons: [_t(lang, 'Fewer cages than two racks', 'دو ریک سے کم پنجرے')],
      imagePrompt: 'Realistic photo of a clean bird breeding room ${_place(i)} with a $tiers-tier rack of ${b.en} breeding cages along one wall, wooden nest boxes on the cage sides, tiled floor, window light, no people, no text',
    ));
  }
  // B: two facing racks
  if (W >= 2 * cd + aisle && perRowL >= 1) {
    final n = 2 * perRowL * tiers;
    out.add(LayoutOption(
      title: _t(lang, 'Two facing racks', 'آمنے سامنے دو ریک'),
      summary: _t(lang, 'Racks on both long walls with a ${ftIn(W - 2 * cd)} aisle in the middle. Double the pairs.',
          'دونوں لمبی دیواروں پر ریک، درمیان میں ${ftIn(W - 2 * cd)} راستہ۔ دگنے جوڑے۔'),
      zones: [
        LayoutZone('${_t(lang, 'Rack A', 'ریک A')} ($perRowL × $tiers)', 0, 0, L, cd, tone: 1),
        LayoutZone(_t(lang, 'Aisle', 'راستہ'), 0, cd, L, W - 2 * cd),
        LayoutZone('${_t(lang, 'Rack B', 'ریک B')} ($perRowL × $tiers)', 0, W - cd, L, cd, tone: 1),
      ],
      items: items(n),
      specs: specs(),
      capacity: cap(n),
      pros: [_t(lang, 'Most pairs in the room', 'کمرے میں سب سے زیادہ جوڑے')],
      cons: [
        _t(lang, 'Needs strong ventilation (exhaust fan)', 'مضبوط ہوا کا انتظام ضروری (ایگزاسٹ فین)'),
        _t(lang, 'Birds see each other: put solid side panels between cages', 'پرندے ایک دوسرے کو دیکھتے ہیں: پنجروں کے درمیان ٹھوس پردے لگائیں'),
      ],
      imagePrompt: 'Realistic photo of a bird breeding room ${_place(i)} with two facing racks of ${b.en} breeding cages and a central aisle, nest boxes, bright and clean, no people, no text',
    ));
  }
  // C: L-shape
  if (W >= cd + aisle && perRowW >= 1 && perRowL >= 2) {
    final rowL = ((L - cd - 0.5) / cw).floor();
    final n = (rowL + perRowW) * tiers;
    out.add(LayoutOption(
      title: _t(lang, 'L-shaped rack', 'L شکل کا ریک'),
      summary: _t(lang, 'Cages on a long wall and the end wall; the door wall stays free.',
          'پنجرے ایک لمبی اور ایک چھوٹی دیوار پر؛ دروازے والی دیوار خالی۔'),
      zones: [
        LayoutZone('${_t(lang, 'Rack', 'ریک')} ($rowL × $tiers)', 0, 0, L - cd, cd, tone: 1),
        LayoutZone('${_t(lang, 'Rack', 'ریک')} ($perRowW × $tiers)', L - cd, 0, cd, W, tone: 1),
        LayoutZone(_t(lang, 'Aisle', 'راستہ'), 0, cd, L - cd, W - cd),
      ],
      items: items(n),
      specs: specs(),
      capacity: cap(n),
      pros: [_t(lang, 'More cages without blocking the door', 'دروازہ بند کیے بغیر زیادہ پنجرے')],
      cons: [_t(lang, 'Corner cages are harder to reach', 'کونے کے پنجروں تک پہنچنا مشکل')],
      imagePrompt: 'Realistic photo of an L-shaped rack of ${b.en} breeding cages ${_place(i)}, wooden nest boxes, clean floor, no people, no text',
    ));
  }
  return out;
}

// ---- Walk-in aviary ---------------------------------------------------------

List<LayoutOption> _aviary(SpaceInput i, String lang) {
  final b = _birdFor(i.categoryId, i.breed);
  final L = i.lengthFt, W = i.widthFt, H = i.heightFt ?? b.minHeightFt;
  if (L < 5 || W < 4) return [];
  const porch = 3.0;
  final out = <LayoutOption>[];

  int pairs(double area) => math.max(1, (area / b.sqftPerPair).floor());
  List<BuildItem> items(int p) => [
        BuildItem(_t(lang, 'Welded mesh (walls + roof of flight)', 'ویلڈڈ جالی (دیواریں اور چھت)'),
            '${b.barMm <= 12 ? '½ × ½ in (12 mm)' : b.barMm <= 18 ? '¾ × ¾ in (19 mm)' : '1 × 1 in (25 mm)'}, 16–19 gauge', _area(2 * (L + W) * H + L * W)),
        BuildItem(_t(lang, 'Frame (GI pipe / steel angle)', 'فریم (جی آئی پائپ / اینگل)'), '1 in pipe, posts every 4 ft', '${((2 * (L + W)) / 4).ceil() + 1}'),
        BuildItem(_t(lang, 'Nest boxes (+20% spare)', 'نیسٹ باکس (20٪ اضافی)'), sizeIn(b.nest), '${(p * 1.2).ceil()}'),
        BuildItem(_t(lang, 'Perches at both ends', 'دونوں سروں پر اڈے'), b.perch, '${math.max(4, p)}'),
        BuildItem(_t(lang, 'Safety porch (double door)', 'سیفٹی پورچ (دوہرا دروازہ)'), '3 × 3 × 6.5 ft', '1'),
        BuildItem(_t(lang, 'Shade net over half the flight', 'آدھی فلائٹ پر شیڈ نیٹ'), '75%', _area(L * W / 2)),
      ];
  List<(String, String)> specs() => [
        (_t(lang, 'Height', 'اونچائی'), '${ftIn(H)} (${_t(lang, 'minimum', 'کم از کم')} ${ftIn(b.minHeightFt)})'),
        (_t(lang, 'Mesh opening', 'جالی کا سوراخ'), '≤ ${b.barMm} mm'),
        (_t(lang, 'Floor', 'فرش'), _t(lang, 'concrete sloped 1:50 to a drain, or 2 in clean sand', 'نالی کی طرف 1:50 ڈھلوان والا پکا فرش، یا 2 انچ صاف ریت')),
        (_t(lang, 'Shelter', 'شیلٹر'), _t(lang, 'solid roof + 3 solid walls against wind, rain and cats', 'ہوا، بارش اور بلیوں سے بچاؤ کے لیے پکی چھت اور تین ٹھوس دیواریں')),
        (_t(lang, 'Rat/snake proofing', 'چوہوں/سانپ سے بچاؤ'), _t(lang, 'mesh buried 12 in or a concrete base wall', 'جالی 12 انچ زمین میں یا پکی بنیادی دیوار')),
      ];
  String cap(int p) => _t(lang, 'About $p pairs of ${b.en} (${_n(b.sqftPerPair)} sq ft per pair). Fewer is better in summer.',
      'تقریباً $p جوڑے (${_n(b.sqftPerPair)} مربع فٹ فی جوڑا)۔ گرمیوں میں کم رکھنا بہتر ہے۔');

  // A: shelter at back short end
  final s = (L * 0.3).clamp(3.0, 8.0);
  out.add(LayoutOption(
    title: _t(lang, 'Long flight, shelter at the back', 'لمبی فلائٹ، پیچھے شیلٹر'),
    summary: _t(lang, 'Birds fly the full ${ftIn(L - s)} length; nests and feed stay dry in the shelter.',
        'پرندے پوری ${ftIn(L - s)} لمبائی میں اڑتے ہیں؛ گھونسلے اور خوراک شیلٹر میں خشک رہتے ہیں۔'),
    zones: [
      LayoutZone(_t(lang, 'Shelter + nests', 'شیلٹر + گھونسلے'), 0, 0, s, W, tone: 2),
      LayoutZone(_t(lang, 'Flight', 'فلائٹ'), s, 0, L - s, W, tone: 1),
      LayoutZone(_t(lang, 'Porch', 'پورچ'), L - porch, W - porch, porch, porch, tone: 3),
    ],
    items: items(pairs(L * W)),
    specs: specs(),
    capacity: cap(pairs(L * W)),
    pros: [_t(lang, 'Longest flying distance = fitter birds', 'سب سے لمبی اڑان = صحت مند پرندے')],
    cons: [_t(lang, 'Shelter is narrow if the space is short', 'جگہ چھوٹی ہو تو شیلٹر تنگ')],
    imagePrompt: 'Realistic photo of a walk-in bird aviary for ${b.en} ${_place(i)}, about ${_n(L)} by ${_n(W)} feet, brick shelter with wooden nest boxes at the back, welded mesh flight with natural branch perches, partial shade net, no people, no text',
  ));
  // B: shelter along long side
  final sd = (W * 0.35).clamp(3.0, 6.0);
  if (W >= 7) {
    out.add(LayoutOption(
      title: _t(lang, 'Shelter along the long side', 'لمبی سائیڈ پر شیلٹر'),
      summary: _t(lang, 'A ${ftIn(sd)} deep covered strip along the back wall; more nest space, shorter flight.',
          'پچھلی دیوار کے ساتھ ${ftIn(sd)} گہری ڈھکی پٹی؛ زیادہ گھونسلے، اڑان کم۔'),
      zones: [
        LayoutZone(_t(lang, 'Shelter + nests', 'شیلٹر + گھونسلے'), 0, 0, L, sd, tone: 2),
        LayoutZone(_t(lang, 'Flight', 'فلائٹ'), 0, sd, L, W - sd, tone: 1),
        LayoutZone(_t(lang, 'Porch', 'پورچ'), L - porch, W - porch, porch, porch, tone: 3),
      ],
      items: items(pairs(L * W)),
      specs: specs(),
      capacity: cap(pairs(L * W)),
      pros: [_t(lang, 'Best protection from summer sun and monsoon rain', 'گرمیوں کی دھوپ اور برسات سے بہترین بچاؤ')],
      cons: [_t(lang, 'Shorter flight distance', 'اڑان کا فاصلہ کم')],
      imagePrompt: 'Realistic photo of a bird aviary for ${b.en} ${_place(i)} with a long covered shelter along the back wall, nest boxes in a row, mesh front, plants, no people, no text',
    ));
  }
  // C: two flights
  if (L >= 12) {
    final half = (L - s) / 2;
    out.add(LayoutOption(
      title: _t(lang, 'Two flights (pairs + young birds)', 'دو فلائٹس (جوڑے + بچے)'),
      summary: _t(lang, 'A mesh divider makes a second flight to move weaned young or resting birds.',
          'جالی کی تقسیم سے دوسری فلائٹ بنتی ہے جہاں دودھ چھڑائے بچے یا آرام والے پرندے رکھیں۔'),
      zones: [
        LayoutZone(_t(lang, 'Shelter + nests', 'شیلٹر + گھونسلے'), 0, 0, s, W, tone: 2),
        LayoutZone(_t(lang, 'Breeding flight', 'بریڈنگ فلائٹ'), s, 0, half, W, tone: 1),
        LayoutZone(_t(lang, 'Young / rest flight', 'بچوں / آرام کی فلائٹ'), s + half, 0, half, W, tone: 4),
        LayoutZone(_t(lang, 'Porch', 'پورچ'), L - porch, W - porch, porch, porch, tone: 3),
      ],
      items: [...items(pairs((s + half) * W)), BuildItem(_t(lang, 'Mesh divider with door', 'دروازے والی جالی کی تقسیم'), '${ftIn(W)} × ${ftIn(H)}', '1')],
      specs: specs(),
      capacity: cap(pairs((s + half) * W)),
      pros: [_t(lang, 'Stops fights; young birds grow safely', 'لڑائی کم؛ بچے محفوظ بڑے ہوتے ہیں')],
      cons: [_t(lang, 'Fewer breeding pairs', 'بریڈنگ جوڑے کم')],
      imagePrompt: 'Realistic photo of a long garden aviary for ${b.en} ${_place(i)} split into two flights by a mesh divider, brick shelter with nest boxes, no people, no text',
    ));
  }
  return out;
}

// ---- Pigeon loft ------------------------------------------------------------

List<LayoutOption> _loft(SpaceInput i, String lang) {
  final L = i.lengthFt, W = i.widthFt, H = i.heightFt ?? 7;
  if (L < 5 || W < 4) return [];
  final tiers = ((H - 1.5) / 1.1).floor().clamp(1, 5);
  int nestPairs(double wallFt) => (wallFt / 2).floor() * tiers; // 24 in wide double boxes
  final out = <LayoutOption>[];

  List<BuildItem> items(int p) => [
        BuildItem(_t(lang, 'Nest box (two compartments, one pair)', 'نیسٹ باکس (دو خانے، ایک جوڑا)'), sizeIn(const [24, 12, 12]), '$p'),
        BuildItem(_t(lang, 'V-perches', 'V پرچ'), '12 × 10 in', '${(p * 2.2).ceil()}'),
        BuildItem(_t(lang, 'Landing board + trap (bob wires)', 'لینڈنگ بورڈ + ٹریپ'), '12 in deep; trap 6 × 8 in', '1'),
        BuildItem(_t(lang, 'Grit, feed and water stand', 'کنکر، دانہ اور پانی کا اسٹینڈ'), _t(lang, 'raised 6 in', '6 انچ اونچا'), '1'),
        BuildItem(_t(lang, 'Louvres (low and high)', 'جالی دار روشندان (نیچے اور اوپر)'), _t(lang, '1 ft strips', '1 فٹ کی پٹیاں'), '2'),
      ];
  List<(String, String)> specs() => [
        (_t(lang, 'Loft height', 'لافٹ کی اونچائی'), ftIn(H)),
        (_t(lang, 'Floor', 'فرش'), _t(lang, 'raised or dry concrete; scrape daily', 'اونچا یا خشک پکا فرش؛ روزانہ صفائی')),
        (_t(lang, 'Mesh', 'جالی'), '1 × 1 in (25 mm)'),
        (_t(lang, 'Ventilation', 'ہوا'), _t(lang, 'fresh air low, stale air out high; no draught on perches', 'تازہ ہوا نیچے سے، گرم ہوا اوپر سے؛ اڈوں پر جھونکا نہ ہو')),
      ];
  String cap(int p) => _t(lang, 'About $p breeding pairs (one nest box each, ~4 sq ft loft floor per pair).',
      'تقریباً $p بریڈنگ جوڑے (ہر جوڑے کا ایک نیسٹ باکس، تقریباً 4 مربع فٹ)۔');

  // A: loft + front aviary
  final lf = L * 0.55;
  final pA = math.min(nestPairs(W), (lf * W / 4).floor());
  out.add(LayoutOption(
    title: _t(lang, 'Loft + front aviary', 'لافٹ + سامنے ایویری'),
    summary: _t(lang, 'Closed loft with nest wall, and a mesh aviary where birds sun and bathe.',
        'بند لافٹ نیسٹ والی دیوار کے ساتھ، اور جالی دار ایویری جہاں پرندے دھوپ اور نہانا لیں۔'),
    zones: [
      LayoutZone(_t(lang, 'Nest box wall', 'نیسٹ باکس دیوار'), 0, 0, 1.0, W, tone: 2),
      LayoutZone(_t(lang, 'Loft', 'لافٹ'), 1.0, 0, lf - 1.0, W, tone: 1),
      LayoutZone(_t(lang, 'Aviary', 'ایویری'), lf, 0, L - lf, W, tone: 4),
    ],
    items: items(pA),
    specs: specs(),
    capacity: cap(pA),
    pros: [_t(lang, 'Birds get sun safely; good for breeders', 'پرندوں کو محفوظ دھوپ؛ بریڈرز کے لیے اچھا')],
    cons: [_t(lang, 'Less nest space', 'نیسٹ کی جگہ کم')],
    imagePrompt: 'Realistic photo of a Pakistani rooftop pigeon loft with wooden nest boxes and a mesh aviary in front, pigeons on V-perches, no people, no text',
  ));
  // B: full loft
  final pB = math.min(nestPairs(W) + nestPairs(L - 1), (L * W / 4).floor());
  out.add(LayoutOption(
    title: _t(lang, 'Full loft (free-flying birds)', 'مکمل لافٹ (کھلے اڑنے والے)'),
    summary: _t(lang, 'Whole space as loft with nest boxes on two walls; birds fly out through the trap.',
        'پوری جگہ لافٹ، دو دیواروں پر نیسٹ باکس؛ پرندے ٹریپ سے باہر اڑتے ہیں۔'),
    zones: [
      LayoutZone(_t(lang, 'Nest wall', 'نیسٹ دیوار'), 0, 0, 1.0, W, tone: 2),
      LayoutZone(_t(lang, 'Nest wall', 'نیسٹ دیوار'), 1.0, 0, L - 1.0, 1.0, tone: 2),
      LayoutZone(_t(lang, 'Loft floor + perches', 'لافٹ فرش + اڈے'), 1.0, 1.0, L - 1.0, W - 1.0, tone: 1),
    ],
    items: items(pB),
    specs: specs(),
    capacity: cap(pB),
    pros: [_t(lang, 'Most pairs; classic for flying breeds (Lakha, Teddy)', 'سب سے زیادہ جوڑے؛ اڑنے والی نسلوں کے لیے')],
    cons: [_t(lang, 'Birds must be trained to the trap', 'پرندوں کو ٹریپ کی تربیت ضروری')],
    imagePrompt: 'Realistic photo of the inside of a pigeon loft with rows of wooden nest boxes on two walls, V-perches, landing board, clean floor, no people, no text',
  ));
  // C: two sections
  if (L >= 10) {
    final p = math.min(nestPairs(W), (L / 2 * W / 4).floor());
    out.add(LayoutOption(
      title: _t(lang, 'Breeders + young birds sections', 'بریڈرز + بچوں کے حصے'),
      summary: _t(lang, 'Split the loft so young birds and racers are kept away from breeding pairs.',
          'لافٹ کو دو حصوں میں تقسیم کریں تاکہ بچے بریڈنگ جوڑوں سے الگ رہیں۔'),
      zones: [
        LayoutZone(_t(lang, 'Nest wall', 'نیسٹ دیوار'), 0, 0, 1.0, W, tone: 2),
        LayoutZone(_t(lang, 'Breeders', 'بریڈرز'), 1.0, 0, L / 2 - 1.0, W, tone: 1),
        LayoutZone(_t(lang, 'Young birds', 'بچے'), L / 2, 0, L / 2, W, tone: 4),
      ],
      items: [...items(p), BuildItem(_t(lang, 'Partition with door', 'دروازے والی تقسیم'), '${ftIn(W)} × ${ftIn(H)}', '1')],
      specs: specs(),
      capacity: cap(p),
      pros: [_t(lang, 'Calmer breeding, fewer fights', 'پرسکون بریڈنگ، کم لڑائی')],
      cons: [_t(lang, 'Fewer nest boxes', 'نیسٹ باکس کم')],
      imagePrompt: 'Realistic photo of a two-section pigeon loft with a partition, nest boxes on one side and perches for young pigeons on the other, no people, no text',
    ));
  }
  return out;
}

// ---- Poultry coop -----------------------------------------------------------

List<LayoutOption> _coop(SpaceInput i, String lang) {
  final L = i.lengthFt, W = i.widthFt;
  if (L < 4 || W < 3) return [];
  final aseel = (i.breed ?? '').toLowerCase().contains('aseel');
  const coopPer = 3.0, runPer = 8.0;
  final out = <LayoutOption>[];

  List<BuildItem> items(int n) => [
        BuildItem(_t(lang, 'Nest boxes (1 per 4–5 hens)', 'انڈے کے ڈبے (4–5 مرغیوں پر ایک)'), sizeIn(const [12, 12, 12]), '${math.max(1, (n / 4.5).ceil())}'),
        BuildItem(_t(lang, 'Roosting perches', 'رات کے اڈے'), _t(lang, '2 × 2 in wood, 9 in per bird, 2–3 ft high, 18 in apart', '2×2 انچ لکڑی، فی مرغی 9 انچ، 2–3 فٹ اونچا، 18 انچ فاصلہ'),
            ftIn(n * 0.75)),
        BuildItem(_t(lang, 'Feeder', 'فیڈر'), _t(lang, '4 in feeding space per bird', 'فی مرغی 4 انچ جگہ'), ftIn(n / 3)),
        BuildItem(_t(lang, 'Drinker', 'پانی کا برتن'), _t(lang, 'hanging, 1 per 25 birds', 'لٹکنے والا، 25 پر ایک'), '${math.max(1, (n / 25).ceil())}'),
        BuildItem(_t(lang, 'Litter (rice husk / sawdust)', 'بچھاوا (چاول کا بھوسا / برادہ)'), '4–6 in deep', _area(L * W)),
      ];
  List<(String, String)> specs() => [
        (_t(lang, 'Coop height', 'ڈربے کی اونچائی'), '6–7 ft'),
        (_t(lang, 'Mesh', 'جالی'), _t(lang, '1 in welded mesh (not chicken wire) — stops cats, dogs, mongoose', '1 انچ ویلڈڈ جالی — بلی، کتے، نیولے سے بچاؤ')),
        (_t(lang, 'Ventilation', 'ہوا'), _t(lang, 'mesh strip under the roof on two sides', 'چھت کے نیچے دو طرف جالی کی پٹی')),
        (_t(lang, 'Floor', 'فرش'), _t(lang, 'concrete or packed earth raised above rain level', 'پکا یا بارش کی سطح سے اونچا کچا فرش')),
      ];
  String cap(int n) => _t(lang, 'About $n adult birds (${_n(coopPer)} sq ft inside + ${_n(runPer)} sq ft run each).',
      'تقریباً $n بالغ مرغیاں (فی مرغی ${_n(coopPer)} مربع فٹ اندر + ${_n(runPer)} مربع فٹ باہر)۔');

  // A: coop + run
  final coopL = math.max(3.0, L * coopPer / (coopPer + runPer));
  final nA = math.max(1, math.min(coopL * W / coopPer, (L - coopL) * W / runPer).floor());
  out.add(LayoutOption(
    title: _t(lang, 'Coop at one end + run', 'ایک سرے پر ڈربہ + کھلی جگہ'),
    summary: _t(lang, 'Closed coop for nights and laying, mesh run for the day.',
        'رات اور انڈوں کے لیے بند ڈربہ، دن کے لیے جالی دار کھلی جگہ۔'),
    zones: [
      LayoutZone(_t(lang, 'Coop', 'ڈربہ'), 0, 0, coopL, W, tone: 2),
      LayoutZone(_t(lang, 'Run', 'کھلی جگہ'), coopL, 0, L - coopL, W, tone: 1),
    ],
    items: items(nA),
    specs: specs(),
    capacity: cap(nA),
    pros: [_t(lang, 'Healthiest for desi birds', 'دیسی مرغیوں کے لیے سب سے صحت مند')],
    cons: [_t(lang, 'Run gets muddy in monsoon; add sand', 'برسات میں کیچڑ؛ ریت ڈالیں')],
    imagePrompt: 'Realistic photo of a backyard chicken coop with a mesh run in Pakistan, brick coop with tin roof, desi hens, nest boxes, no people, no text',
  ));
  // B: deep-litter shed
  final nB = math.max(1, (L * W / coopPer).floor());
  out.add(LayoutOption(
    title: _t(lang, 'Deep-litter shed (no run)', 'ڈیپ لٹر شیڈ (بغیر کھلی جگہ)'),
    summary: _t(lang, 'Whole space covered with deep litter; best where there is no open ground.',
        'پوری جگہ ڈھکی اور گہرا بچھاوا؛ جہاں کھلی زمین نہ ہو وہاں بہترین۔'),
    zones: [
      LayoutZone(_t(lang, 'Nests + perches', 'ڈبے + اڈے'), 0, 0, math.min(3, L / 3), W, tone: 2),
      LayoutZone(_t(lang, 'Litter floor', 'بچھاوے والا فرش'), math.min(3, L / 3), 0, L - math.min(3, L / 3), W, tone: 1),
    ],
    items: items(nB),
    specs: specs(),
    capacity: cap(nB).replaceAll(' + ${_n(runPer)} sq ft run each', ' each').replaceAll(' + ${_n(runPer)} مربع فٹ باہر', ''),
    pros: [_t(lang, 'Safe from predators day and night', 'دن رات شکاری جانوروں سے محفوظ')],
    cons: [_t(lang, 'Litter must stay dry; turn it weekly', 'بچھاوا خشک رکھیں؛ ہفتہ وار پلٹیں')],
    imagePrompt: 'Realistic photo of a small deep-litter poultry shed in Pakistan with rice husk floor, hanging feeders and drinkers, hens, no people, no text',
  ));
  // C: breeding pens (Aseel trios)
  if (W >= 9 && L >= 8) {
    final pens = (L / 4).floor();
    out.add(LayoutOption(
      title: _t(lang, aseel ? 'Separate pens for Aseel' : 'Breeding pens (trios)', aseel ? 'اصیل کے الگ پنجرے' : 'بریڈنگ پن (تین تین)'),
      summary: _t(lang, '$pens pens of 4 × 6 ft along a 3 ft service path — one cock with 2–3 hens each.',
          '3 فٹ راستے کے ساتھ 4×6 فٹ کے $pens پن — ہر ایک میں ایک مرغا اور 2–3 مرغیاں۔'),
      zones: [
        for (var k = 0; k < pens; k++) LayoutZone('${_t(lang, 'Pen', 'پن')} ${k + 1}', k * 4.0, 0, 4, 6, tone: k.isEven ? 1 : 4),
        LayoutZone(_t(lang, 'Service path', 'راستہ'), 0, 6, L, W - 6),
      ],
      items: items(pens * 3),
      specs: [...specs(), (_t(lang, 'Pen walls', 'پن کی دیواریں'), _t(lang, 'solid lower 2 ft so cocks cannot see each other', 'نیچے 2 فٹ ٹھوس تاکہ مرغے ایک دوسرے کو نہ دیکھیں'))],
      capacity: _t(lang, '$pens breeding groups (about ${pens * 3} birds).', '$pens بریڈنگ گروپ (تقریباً ${pens * 3} پرندے)۔'),
      pros: [_t(lang, 'No fighting; pure lines stay separate', 'لڑائی نہیں؛ نسلیں الگ رہتی ہیں')],
      cons: [_t(lang, 'More building material', 'زیادہ تعمیراتی سامان')],
      imagePrompt: 'Realistic photo of a row of separate poultry breeding pens for Aseel roosters in Pakistan, brick and mesh pens with a service path, no people, no text',
    ));
  }
  return out;
}

// ---- Cattle / buffalo tie-stall shed ---------------------------------------

List<LayoutOption> _tieStall(SpaceInput i, String lang) {
  final s = _stock[i.categoryId] ?? _stock['cows']!;
  final L = i.lengthFt, W = i.widthFt;
  const manger = 2.0, channel = 1.25, alley = 4.0, centre = 5.0;
  final perRow = (L / s.stallW).floor();
  final out = <LayoutOption>[];
  if (perRow < 1) return out;

  List<BuildItem> items(int n, {int rows = 1}) => [
        BuildItem(_t(lang, 'Manger (concrete)', 'کھرلی (پکی)'), _t(lang, '2 ft wide, 1 ft 3 in deep inside, front wall 1 ft 6 in', '2 فٹ چوڑی، اندر سے 1 فٹ 3 انچ گہری، سامنے کی دیوار 1 فٹ 6 انچ'),
            ftIn(n * s.stallW)),
        BuildItem(_t(lang, 'Standing stall (per animal)', 'کھڑے ہونے کی جگہ (فی جانور)'), _fmtDims(s.stallL, s.stallW), '$n'),
        BuildItem(_t(lang, 'Dung channel', 'گوبر کی نالی'), _t(lang, '1 ft 3 in wide, 4–5 in deep', '1 فٹ 3 انچ چوڑی، 4–5 انچ گہری'), ftIn(L * rows)),
        BuildItem(_t(lang, 'Ceiling / wall fans', 'پنکھے'), _t(lang, '1 per 4 animals (summer)', 'ہر 4 جانوروں پر ایک (گرمی)'), '${math.max(1, (n / 4).ceil())}'),
        BuildItem(_t(lang, 'Water trough / bowls', 'پانی کی کھرلی / پیالے'), _t(lang, 'clean water all day', 'سارا دن صاف پانی'), '${math.max(1, (n / 10).ceil())}'),
        if (i.categoryId == 'buffaloes')
          BuildItem(_t(lang, 'Sprinklers / foggers', 'فوارے / فوگر'), _t(lang, 'for hot afternoons', 'گرم دوپہر کے لیے'), '${math.max(1, (n / 4).ceil())}'),
      ];
  List<(String, String)> specs() => [
        (_t(lang, 'Roof height', 'چھت کی اونچائی'), _t(lang, '10 ft at the eaves, 14 ft at the ridge (hot climate)', 'کناروں پر 10 فٹ، درمیان 14 فٹ (گرم موسم)')),
        (_t(lang, 'Floor', 'فرش'), _t(lang, 'rough concrete or brick, slope 1:40 towards the dung channel', 'کھردرا پکا یا اینٹوں کا فرش، گوبر کی نالی کی طرف 1:40 ڈھلوان')),
        (_t(lang, 'Open yard (outside)', 'کھلا صحن (باہر)'), '${_n(s.open)} sq ft ${_t(lang, 'per animal', 'فی جانور')}'),
        (_t(lang, 'Gate', 'گیٹ'), ftIn(s.gateFt)),
      ];
  String cap(int n) => _t(lang, '$n ${s.en} in stalls of ${_fmtDims(s.stallL, s.stallW)}.', '${_fmtDims(s.stallL, s.stallW)} کی جگہ میں $n ${s.ur}۔');

  final single = manger + s.stallL + channel + alley;
  if (W >= single) {
    out.add(LayoutOption(
      title: _t(lang, 'Single row', 'ایک قطار'),
      summary: _t(lang, '$perRow animals in one row facing the wall, with a ${ftIn(W - manger - s.stallL - channel)} service alley behind.',
          '$perRow جانور ایک قطار میں دیوار کی طرف منہ، پیچھے ${ftIn(W - manger - s.stallL - channel)} راستہ۔'),
      zones: [
        LayoutZone(_t(lang, 'Manger', 'کھرلی'), 0, 0, L, manger, tone: 2),
        LayoutZone('${_t(lang, 'Stalls', 'جگہیں')} ($perRow)', 0, manger, L, s.stallL, tone: 1),
        LayoutZone(_t(lang, 'Dung channel', 'نالی'), 0, manger + s.stallL, L, channel, tone: 3),
        LayoutZone(_t(lang, 'Service alley', 'راستہ'), 0, manger + s.stallL + channel, L, W - manger - s.stallL - channel),
      ],
      items: items(perRow),
      specs: specs(),
      capacity: cap(perRow),
      pros: [_t(lang, 'Simple; fits narrow plots', 'سادہ؛ تنگ پلاٹ میں فٹ')],
      cons: [_t(lang, 'Fewer animals', 'کم جانور')],
      imagePrompt: 'Realistic photo of a single-row ${s.en} shed in rural Pakistan with a concrete manger along the wall, tin roof on steel trusses, ceiling fans, clean floor, no people, no text',
    ));
  }
  final tailToTail = 2 * (manger + s.stallL + channel) + centre;
  if (W >= tailToTail) {
    out.add(LayoutOption(
      title: _t(lang, 'Two rows, tail to tail', 'دو قطاریں، دُم سے دُم'),
      summary: _t(lang, 'Mangers on the outer walls, one central ${ftIn(centre)} alley for cleaning and milking.',
          'کھرلیاں باہر کی دیواروں پر، درمیان میں ${ftIn(centre)} صفائی اور دودھ کا راستہ۔'),
      zones: [
        LayoutZone(_t(lang, 'Manger', 'کھرلی'), 0, 0, L, manger, tone: 2),
        LayoutZone('${_t(lang, 'Stalls', 'جگہیں')} ($perRow)', 0, manger, L, s.stallL, tone: 1),
        LayoutZone(_t(lang, 'Channel', 'نالی'), 0, manger + s.stallL, L, channel, tone: 3),
        LayoutZone(_t(lang, 'Cleaning / milking alley', 'صفائی / دودھ کا راستہ'), 0, manger + s.stallL + channel, L, W - 2 * (manger + s.stallL + channel)),
        LayoutZone(_t(lang, 'Channel', 'نالی'), 0, W - manger - s.stallL - channel, L, channel, tone: 3),
        LayoutZone('${_t(lang, 'Stalls', 'جگہیں')} ($perRow)', 0, W - manger - s.stallL, L, s.stallL, tone: 1),
        LayoutZone(_t(lang, 'Manger', 'کھرلی'), 0, W - manger, L, manger, tone: 2),
      ],
      items: items(perRow * 2, rows: 2),
      specs: specs(),
      capacity: cap(perRow * 2),
      pros: [_t(lang, 'Easy milking and dung removal; animals face fresh air', 'دودھ اور صفائی آسان؛ جانوروں کا منہ تازہ ہوا کی طرف')],
      cons: [_t(lang, 'Feeding from two sides takes longer', 'دو طرف چارہ ڈالنے میں وقت')],
      imagePrompt: 'Realistic photo of a two-row tail-to-tail ${s.en} dairy shed in Pakistan with a central cleaning alley, concrete mangers on both side walls, fans, no people, no text',
    ));
  }
  final headToHead = 2 * (alley + channel + s.stallL + manger) + centre;
  if (W >= headToHead) {
    out.add(LayoutOption(
      title: _t(lang, 'Two rows, head to head', 'دو قطاریں، منہ آمنے سامنے'),
      summary: _t(lang, 'Animals face a central ${ftIn(centre)} feeding alley — one trip feeds both rows.',
          'جانوروں کا منہ درمیان کے ${ftIn(centre)} چارے کے راستے کی طرف — ایک چکر میں دونوں قطاروں کو چارہ۔'),
      zones: [
        LayoutZone(_t(lang, 'Alley', 'راستہ'), 0, 0, L, alley),
        LayoutZone(_t(lang, 'Channel', 'نالی'), 0, alley, L, channel, tone: 3),
        LayoutZone('${_t(lang, 'Stalls', 'جگہیں')} ($perRow)', 0, alley + channel, L, s.stallL, tone: 1),
        LayoutZone(_t(lang, 'Manger', 'کھرلی'), 0, alley + channel + s.stallL, L, manger, tone: 2),
        LayoutZone(_t(lang, 'Feeding alley', 'چارے کا راستہ'), 0, alley + channel + s.stallL + manger, L, W - 2 * (alley + channel + s.stallL + manger), tone: 4),
        LayoutZone(_t(lang, 'Manger', 'کھرلی'), 0, W - alley - channel - s.stallL - manger, L, manger, tone: 2),
        LayoutZone('${_t(lang, 'Stalls', 'جگہیں')} ($perRow)', 0, W - alley - channel - s.stallL, L, s.stallL, tone: 1),
        LayoutZone(_t(lang, 'Channel', 'نالی'), 0, W - alley - channel, L, channel, tone: 3),
        LayoutZone(_t(lang, 'Alley', 'راستہ'), 0, W - alley, L, alley),
      ],
      items: items(perRow * 2, rows: 2),
      specs: specs(),
      capacity: cap(perRow * 2),
      pros: [_t(lang, 'Fastest feeding with a trolley or tractor', 'ٹرالی یا ٹریکٹر سے سب سے تیز چارہ')],
      cons: [_t(lang, 'Needs the widest shed', 'سب سے چوڑا شیڈ چاہیے')],
      imagePrompt: 'Realistic photo of a large head-to-head ${s.en} shed in Pakistan with a central feeding alley between two concrete mangers, steel roof, no people, no text',
    ));
  }
  return out;
}

// ---- Loose housing: shed + open yard ---------------------------------------

List<LayoutOption> _loosePen(SpaceInput i, String lang) {
  final s = _stock[i.categoryId] ?? _stock['goats']!;
  final L = i.lengthFt, W = i.widthFt;
  if (L < 6 || W < 6) return [];
  final out = <LayoutOption>[];
  int count(double covered, double open) => math.max(0, math.min(covered / s.covered, open / s.open).floor());
  final young = i.categoryId == 'goats' || i.categoryId == 'sheep'
      ? _t(lang, 'Kid / lamb pen', 'بچوں کا پن')
      : _t(lang, 'Calf pen', 'بچھڑوں کا پن');

  List<BuildItem> items(int n) => [
        BuildItem(_t(lang, 'Manger along the shed front', 'شیڈ کے سامنے کھرلی'), '${ftIn(s.manger)} ${_t(lang, 'per animal', 'فی جانور')}', ftIn(math.max(1, n) * s.manger)),
        BuildItem(_t(lang, 'Water trough', 'پانی کی کھرلی'), _t(lang, 'in the shade', 'سائے میں'), '${math.max(1, (n / (s.covered < 20 ? 15 : 10)).ceil())}'),
        BuildItem(_t(lang, 'Boundary wall / fence', 'چاردیواری / باڑ'), '${ftIn(s.wallFt)} ${_t(lang, 'high', 'اونچی')}', ftIn(2 * (L + W))),
        BuildItem(_t(lang, 'Gate', 'گیٹ'), ftIn(s.gateFt), '1'),
        BuildItem(_t(lang, 'Shade trees on the west side', 'مغربی جانب سایہ دار درخت'), _t(lang, 'neem / sukh chain', 'نیم / سکھ چین'), '2–3'),
      ];
  List<(String, String)> specs() => [
        (_t(lang, 'Covered space', 'ڈھکی جگہ'), '${_n(s.covered)} sq ft ${_t(lang, 'per adult', 'فی بالغ')}'),
        (_t(lang, 'Open yard', 'کھلا صحن'), '${_n(s.open)} sq ft ${_t(lang, 'per adult', 'فی بالغ')}'),
        (_t(lang, 'Shed roof', 'شیڈ کی چھت'), _t(lang, '9–10 ft at the front, sloping back; insulate tin sheets', 'سامنے 9–10 فٹ، پیچھے ڈھلوان؛ ٹین کی چادروں کے نیچے انسولیشن')),
        (_t(lang, 'Yard floor', 'صحن کا فرش'), _t(lang, 'packed earth / brick, slight slope for drainage', 'کچا/اینٹ کا، پانی کے نکاس کے لیے ہلکی ڈھلوان')),
      ];
  String cap(int n) => _t(lang, 'About $n adult ${s.en} (${_n(s.covered)} sq ft covered + ${_n(s.open)} sq ft open each). Keep fewer in peak summer.',
      'تقریباً $n بالغ ${s.ur} (فی جانور ${_n(s.covered)} مربع فٹ ڈھکی + ${_n(s.open)} مربع فٹ کھلی جگہ)۔ سخت گرمی میں کم رکھیں۔');
  final share = s.covered / (s.covered + s.open);

  final sd = math.max(4.0, W * share);
  out.add(LayoutOption(
    title: _t(lang, 'Shed along the back + open yard', 'پیچھے شیڈ + کھلا صحن'),
    summary: _t(lang, 'A ${ftIn(sd)} deep shed across the full length; the yard faces the sun for drying.',
        'پوری لمبائی میں ${ftIn(sd)} گہرا شیڈ؛ صحن دھوپ کی طرف تاکہ خشک رہے۔'),
    zones: [
      LayoutZone(_t(lang, 'Covered shed', 'ڈھکا شیڈ'), 0, 0, L, sd, tone: 2),
      LayoutZone(_t(lang, 'Open yard', 'کھلا صحن'), 0, sd, L, W - sd, tone: 1),
    ],
    items: items(count(L * sd, L * (W - sd))),
    specs: specs(),
    capacity: cap(count(L * sd, L * (W - sd))),
    pros: [_t(lang, 'Long manger; every animal can eat at once', 'لمبی کھرلی؛ سب جانور ایک ساتھ کھا سکیں')],
    cons: [_t(lang, 'Shed is shallow if the plot is narrow', 'تنگ پلاٹ میں شیڈ کم گہرا')],
    imagePrompt: 'Realistic photo of a ${s.en} farm in rural Pakistan with a long brick shed with tin roof along the back and an open fenced yard in front, ${s.en} resting, no people, no text',
  ));
  final sl = math.max(4.0, L * share);
  out.add(LayoutOption(
    title: _t(lang, 'Shed at one end + yard', 'ایک سرے پر شیڈ + صحن'),
    summary: _t(lang, 'Shed takes the first ${ftIn(sl)}; a longer yard for walking and exercise.',
        'شیڈ پہلے ${ftIn(sl)} میں؛ چلنے پھرنے کے لیے لمبا صحن۔'),
    zones: [
      LayoutZone(_t(lang, 'Covered shed', 'ڈھکا شیڈ'), 0, 0, sl, W, tone: 2),
      LayoutZone(_t(lang, 'Open yard', 'کھلا صحن'), sl, 0, L - sl, W, tone: 1),
    ],
    items: items(count(sl * W, (L - sl) * W)),
    specs: specs(),
    capacity: cap(count(sl * W, (L - sl) * W)),
    pros: [_t(lang, 'Deep shed stays cooler', 'گہرا شیڈ ٹھنڈا رہتا ہے')],
    cons: [_t(lang, 'Shorter manger', 'کھرلی چھوٹی')],
    imagePrompt: 'Realistic photo of a small ${s.en} farm in Pakistan with a brick shed at one end and a long fenced yard, neem tree shade, no people, no text',
  ));
  if (L >= 14 && W >= 10) {
    final pen = math.max(4.0, math.min(8.0, L * 0.2));
    final cov = L * sd - pen * sd;
    out.add(LayoutOption(
      title: _t(lang, 'Shed + young / sick pen + yard', 'شیڈ + بچوں/بیماروں کا پن + صحن'),
      summary: _t(lang, 'Part of the shed is walled off for newborns, mothers or a sick animal.',
          'شیڈ کا ایک حصہ نوزائیدہ، ماؤں یا بیمار جانور کے لیے الگ۔'),
      zones: [
        LayoutZone(_t(lang, 'Covered shed', 'ڈھکا شیڈ'), 0, 0, L - pen, sd, tone: 2),
        LayoutZone(young, L - pen, 0, pen, sd, tone: 4),
        LayoutZone(_t(lang, 'Open yard', 'کھلا صحن'), 0, sd, L, W - sd, tone: 1),
      ],
      items: [...items(count(cov, L * (W - sd))), BuildItem(young, _fmtDims(pen, sd), '1')],
      specs: specs(),
      capacity: cap(count(cov, L * (W - sd))),
      pros: [_t(lang, 'Safer births, disease kept away from the herd', 'محفوظ ولادت، بیماری ریوڑ سے دور')],
      cons: [_t(lang, 'Slightly fewer adults', 'بالغ جانور تھوڑے کم')],
      imagePrompt: 'Realistic photo of a ${s.en} shed in Pakistan with a separate small pen for young animals and an open yard, clean, no people, no text',
    ));
  }
  return out;
}

// ---- Raised slatted platform (machan) for goats/sheep -----------------------

List<LayoutOption> _machan(SpaceInput i, String lang) {
  final s = _stock[i.categoryId] ?? _stock['goats']!;
  final L = i.lengthFt, W = i.widthFt;
  if (L < 6 || W < 5) return [];
  const feedAlley = 3.0;
  final per = s.covered - 2; // slatted floors stay dry and clean
  final out = <LayoutOption>[];

  List<BuildItem> items(double platformArea, int n) => [
        BuildItem(_t(lang, 'Raised slatted platform', 'اونچا جالی دار فرش (مچان)'), _t(lang, '3–4 ft above ground', 'زمین سے 3–4 فٹ اونچا'), _area(platformArea)),
        BuildItem(_t(lang, 'Floor slats (wood / plastic)', 'فرش کی پٹیاں (لکڑی / پلاسٹک)'), _t(lang, '1.5–2 in wide, ⅝ in (15 mm) gaps', '1.5–2 انچ چوڑی، ⅝ انچ (15 ملی میٹر) فاصلہ'), '—'),
        BuildItem(_t(lang, 'Ramp with cleats', 'سیڑھی نما ڈھلوان'), _t(lang, '2 ft wide, slope under 30°', '2 فٹ چوڑی، 30° سے کم ڈھلوان'), '1'),
        BuildItem(_t(lang, 'Feeding rack outside the slats', 'پٹیوں کے باہر چارے کا ریک'), '${ftIn(s.manger)} ${_t(lang, 'per animal', 'فی جانور')}', ftIn(math.max(1, n) * s.manger)),
        BuildItem(_t(lang, 'Side walls', 'سائیڈ کی دیواریں'), _t(lang, '3.5 ft solid + mesh to the roof', '3.5 فٹ ٹھوس + اوپر چھت تک جالی'), ftIn(2 * (L + W))),
      ];
  List<(String, String)> specs() => [
        (_t(lang, 'Space on platform', 'مچان پر جگہ'), '${_n(per)} sq ft ${_t(lang, 'per adult', 'فی بالغ')}, ${_t(lang, 'kids', 'بچے')} 5 sq ft'),
        (_t(lang, 'Roof', 'چھت'), _t(lang, '7 ft above the platform; overhang 2 ft against rain', 'مچان سے 7 فٹ اونچی؛ بارش سے بچاؤ کے لیے 2 فٹ چھجا')),
        (_t(lang, 'Under the platform', 'مچان کے نیچے'), _t(lang, 'concrete sloped to a drain; collect manure weekly', 'نالی کی طرف ڈھلوان پکا فرش؛ ہفتہ وار کھاد اٹھائیں')),
        (_t(lang, 'Why raised', 'اونچا کیوں'), _t(lang, 'dry feet, fewer worms and foot rot in monsoon', 'خشک کھر، برسات میں کیڑے اور کھر کی بیماری کم')),
      ];
  String cap(int n) => _t(lang, 'About $n adult ${s.en} on the platform (${_n(per)} sq ft each).',
      'مچان پر تقریباً $n بالغ ${s.ur} (فی جانور ${_n(per)} مربع فٹ)۔');

  final pw = W - feedAlley;
  if (pw >= 4) {
    final n = (L * pw / per).floor();
    out.add(LayoutOption(
      title: _t(lang, 'Full raised platform', 'مکمل مچان'),
      summary: _t(lang, 'Whole shed on slats with a ${ftIn(feedAlley)} feeding alley in front.',
          'پورا شیڈ پٹیوں پر، سامنے ${ftIn(feedAlley)} چارے کا راستہ۔'),
      zones: [
        LayoutZone(_t(lang, 'Raised platform', 'مچان'), 0, 0, L, pw, tone: 2),
        LayoutZone(_t(lang, 'Feeding alley', 'چارے کا راستہ'), 0, pw, L, feedAlley, tone: 4),
      ],
      items: items(L * pw, n),
      specs: specs(),
      capacity: cap(n),
      pros: [_t(lang, 'Cleanest and driest; ideal for stall-fed Beetal / Teddy', 'سب سے صاف اور خشک؛ اسٹال فیڈ بیتل/ٹیڈی کے لیے بہترین')],
      cons: [_t(lang, 'No exercise area', 'ورزش کی جگہ نہیں')],
      imagePrompt: 'Realistic photo of goats standing on a raised wooden slatted platform shed (machan) in Pakistan, feeding rack in front, tin roof, no people, no text',
    ));
  }
  if (L >= 10) {
    final pl = L * 0.45;
    final n = math.min((pl * W / per).floor(), ((L - pl) * W / s.open).floor());
    out.add(LayoutOption(
      title: _t(lang, 'Platform + ground run', 'مچان + زمینی صحن'),
      summary: _t(lang, 'Animals sleep and eat on the platform and walk in the run during the day.',
          'جانور مچان پر سوتے اور کھاتے ہیں، دن میں صحن میں گھومتے ہیں۔'),
      zones: [
        LayoutZone(_t(lang, 'Raised platform', 'مچان'), 0, 0, pl, W, tone: 2),
        LayoutZone(_t(lang, 'Ground run', 'زمینی صحن'), pl, 0, L - pl, W, tone: 1),
      ],
      items: items(pl * W, n),
      specs: specs(),
      capacity: cap(n),
      pros: [_t(lang, 'Exercise keeps legs and hooves healthy', 'ورزش سے ٹانگیں اور کھر صحت مند')],
      cons: [_t(lang, 'Run needs a strong 4.5 ft fence — goats climb', 'صحن کے لیے مضبوط 4.5 فٹ باڑ — بکریاں چڑھتی ہیں')],
      imagePrompt: 'Realistic photo of a goat farm in Pakistan with a raised slatted wooden platform shed and an attached fenced ground run, goats walking, no people, no text',
    ));
  }
  if (L >= 10 && pw >= 4) {
    final kidL = L * 0.25;
    final n = ((L - kidL) * pw / per).floor();
    out.add(LayoutOption(
      title: _t(lang, 'Platform with kid section', 'بچوں کے حصے والا مچان'),
      summary: _t(lang, 'A quarter of the platform is a separate warm section for kids and new mothers.',
          'مچان کا چوتھائی حصہ بچوں اور نئی ماؤں کے لیے الگ گرم حصہ۔'),
      zones: [
        LayoutZone(_t(lang, 'Adults', 'بالغ'), 0, 0, L - kidL, pw, tone: 2),
        LayoutZone(_t(lang, 'Kids + mothers', 'بچے + مائیں'), L - kidL, 0, kidL, pw, tone: 4),
        LayoutZone(_t(lang, 'Feeding alley', 'چارے کا راستہ'), 0, pw, L, feedAlley),
      ],
      items: [...items(L * pw, n), BuildItem(_t(lang, 'Kid section partition', 'بچوں کے حصے کی تقسیم'), _fmtDims(pw, 3.5), '1')],
      specs: specs(),
      capacity: '${cap(n)} ${_t(lang, '+ kids in their own section.', '+ بچے اپنے حصے میں۔')}',
      pros: [_t(lang, 'Fewer kid deaths in winter', 'سردیوں میں بچوں کی اموات کم')],
      cons: [_t(lang, 'Slightly fewer adults', 'بالغ تھوڑے کم')],
      imagePrompt: 'Realistic photo of a raised goat platform shed in Pakistan with a separate section for baby goats and their mothers, straw, warm light, no people, no text',
    ));
  }
  return out;
}
