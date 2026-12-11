import 'package:aangan/data/models/space_design.dart';
import 'package:aangan/features/planner/layout_engine.dart';
import 'package:flutter_test/flutter_test.dart';

SpaceInput input(String cat, double l, double w, {double? h, String? setup, String? breed, bool indoor = true}) =>
    SpaceInput(categoryId: cat, lengthFt: l, widthFt: w, heightFt: h, indoor: indoor, city: 'Lahore', setupType: setup, breed: breed);

void expectInside(LayoutOption o, double l, double w) {
  for (final z in o.zones) {
    expect(z.x, greaterThanOrEqualTo(-0.01), reason: '${o.title}/${z.label}');
    expect(z.y, greaterThanOrEqualTo(-0.01), reason: '${o.title}/${z.label}');
    expect(z.x + z.w, lessThanOrEqualTo(l + 0.01), reason: '${o.title}/${z.label}');
    expect(z.y + z.h, lessThanOrEqualTo(w + 0.01), reason: '${o.title}/${z.label}');
    expect(z.w, greaterThan(0));
    expect(z.h, greaterThan(0));
  }
}

void main() {
  test('formatting', () {
    expect(ftIn(8), '8 ft');
    expect(ftIn(8.5), '8 ft 6 in');
    expect(ftIn(0.5), '6 in');
    expect(sizeIn(const [24, 16, 16]), '24 × 16 × 16 in (61 × 41 × 41 cm)');
  });

  test('setups offered per animal', () {
    expect(setupsFor('parrots'), [SetupType.cageRack, SetupType.aviary]);
    expect(setupsFor('pigeons').first, SetupType.loft);
    expect(setupsFor('goats').first, SetupType.machan);
    expect(setupsFor('buffaloes').first, SetupType.tieStall);
  });

  test('budgie cage rack in a 10 × 7 × 8 ft room', () {
    final o = buildOptions(input('parrots', 10, 7, h: 8, setup: 'cage_rack', breed: 'Budgerigar'), 'en');
    expect(o.length, greaterThanOrEqualTo(2));
    // 24 in cages: 4 per 10 ft wall; 3 tiers of 16 in cages in 8 ft (18 in legs, 1 ft top gap).
    expect(o.first.capacity, contains('12 breeding cages'));
    expect(o.first.items.first.size, contains('24 × 16 × 16 in'));
    expect(o[1].title, 'Two facing racks');
    expect(o[1].capacity, contains('24'));
    for (final x in o) {
      expectInside(x, 10, 7);
    }
  });

  test('cockatiel is the safe default size for parrots', () {
    final o = buildOptions(input('parrots', 10, 7, setup: 'cage_rack'), 'en');
    expect(o.first.items.first.size, contains('36 × 18 × 18 in'));
  });

  test('aviary, loft and coop options stay inside the space', () {
    for (final (cat, setup) in [('lovebirds', 'aviary'), ('pigeons', 'loft'), ('poultry', 'coop_run'), ('finches', 'aviary')]) {
      final o = buildOptions(input(cat, 14, 10, setup: setup, indoor: false), 'en');
      expect(o.length, greaterThanOrEqualTo(2), reason: '$cat $setup');
      for (final x in o) {
        expectInside(x, 14, 10);
        expect(x.imagePrompt, contains('no people'));
      }
    }
  });

  test('buffalo tie-stall: rows depend on width', () {
    final narrow = buildOptions(input('buffaloes', 40, 15, setup: 'tie_stall', indoor: false), 'en');
    expect(narrow.map((o) => o.title), ['Single row']);
    expect(narrow.first.capacity, startsWith('10 buffaloes'));
    final wide = buildOptions(input('buffaloes', 40, 34, setup: 'tie_stall', indoor: false), 'en');
    expect(wide.length, 3);
    expect(wide[1].capacity, startsWith('20 buffaloes'));
    for (final x in wide) {
      expectInside(x, 40, 34);
    }
  });

  test('goat machan and loose pen give guideline numbers', () {
    final m = buildOptions(input('goats', 20, 10, setup: 'machan', indoor: false), 'en');
    expect(m.first.capacity, contains('14 adult goats')); // 20 × 7 / 10
    final p = buildOptions(input('goats', 30, 20, setup: 'loose_pen', indoor: false), 'en');
    expect(p.length, 3);
    for (final x in [...m, ...p]) {
      expectInside(x, x == m.first ? 20 : 30, x == m.first ? 10 : 20);
    }
  });

  test('too small space gives a clear message', () {
    final o = buildOptions(input('cows', 3, 3, setup: 'tie_stall'), 'en');
    expect(o.single.title, contains('too small'));
  });

  test('Urdu text', () {
    final o = buildOptions(input('goats', 20, 10, setup: 'machan'), 'ur');
    expect(o.first.title, 'مکمل مچان');
  });
}
