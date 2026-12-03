import 'package:aangan/data/catalog.dart';
import 'package:aangan/data/mock/mock_repositories.dart';
import 'package:aangan/data/mock/mock_social.dart';
import 'package:aangan/data/models/animal.dart';
import 'package:aangan/data/models/breeding.dart';
import 'package:aangan/data/models/weather.dart';
import 'package:aangan/data/pk_cities.dart';
import 'package:aangan/data/reproduction.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Reproduction figures', () {
    test('goat gestation ~150 days, buffalo ~310, cow ~283', () {
      final start = DateTime(2026, 9, 1);
      expect(reproDefaults['goats']!.expected(start), DateTime(2027, 1, 29));
      expect(reproDefaults['buffaloes']!.days, 310);
      expect(reproDefaults['cows']!.days, 283);
      expect(reproDefaults['goats']!.kind, BreedingKind.birth);
    });

    test('bird incubation depends on breed', () {
      final parrots = Catalog.byId('parrots').repro!;
      expect(parrots.kind, BreedingKind.clutch);
      expect(parrots.forBreed('Budgerigar').days, 18);
      expect(parrots.forBreed('Sun Conure').days, 24);
      expect(Catalog.byId('poultry').repro!.days, 21);
    });

    test('stats: births, average young, hatch rate', () {
      final r = [
        BreedingRecord(id: '1', animalId: 'a', kind: BreedingKind.clutch, startDate: DateTime(2026), eggs: 5, status: BreedingStatus.done, youngCount: 4),
        BreedingRecord(id: '2', animalId: 'a', kind: BreedingKind.clutch, startDate: DateTime(2026, 3), eggs: 5, status: BreedingStatus.done, youngCount: 4),
        BreedingRecord(id: '3', animalId: 'a', kind: BreedingKind.clutch, startDate: DateTime(2026, 6), eggs: 4),
      ];
      final s = BreedingStats.compute(r);
      expect(s.completed, 2);
      expect(s.expecting, 1);
      expect(s.avgYoung, 4);
      expect(s.avgEggs, 4.7);
      expect(s.hatchRate, 80);
    });

    test('demo repository fills expected dates for new records', () async {
      final repo = MockBreedingRepository();
      final saved = await repo.save(BreedingRecord(id: 'new_x', animalId: 'a1', kind: BreedingKind.birth, startDate: DateTime(2026, 10, 1)));
      expect(saved.isNew, isFalse);
      expect(saved.expectedDate, DateTime(2027, 2, 28));
    });
  });

  group('Animal age', () {
    test('age in months from birth date', () {
      final a = Animal(id: 'a', categoryId: 'goats', sex: AnimalSex.female, birthDate: DateTime(2024, 3, 15), createdAt: DateTime(2026));
      expect(a.ageInMonths(DateTime(2026, 3, 14)), 23);
      expect(a.ageInMonths(DateTime(2026, 3, 15)), 24);
      expect(a.isFemale, isTrue);
      expect(a.toApi()['sex'], 'female');
    });
  });

  group('Weather realism', () {
    test('Pakistan seasons', () {
      expect(seasonFor(DateTime(2026, 5, 10)), Season.summer);
      expect(seasonFor(DateTime(2026, 8, 1)), Season.monsoon);
      expect(seasonFor(DateTime(2026, 11, 1)), Season.autumn);
      expect(seasonFor(DateTime(2026, 1, 1)), Season.winter);
    });

    test('THI bands for humid heat', () {
      expect(thi(35, 80), closeTo(90.9, 0.1));
      expect(heatStressFor(thi(35, 80)), HeatStress.severe);
      expect(heatStressFor(thi(25, 50)), HeatStress.none);
      expect(birdComfortFor(41, 30), BirdComfort.danger);
      expect(birdComfortFor(20, 5), BirdComfort.cold);
    });

    test('demo weather follows climate: Jacobabad hotter than Murree-like north in June', () async {
      final repo = MockWeatherRepository();
      final hot = await repo.forCity('Jacobabad');
      final north = await repo.forCity('Gilgit');
      expect(hot.days, hasLength(7));
      expect(hot.isDemo, isTrue);
      if (DateTime.now().month >= 4 && DateTime.now().month <= 9) {
        expect(hot.days.first.maxC, greaterThan(north.days.first.maxC));
      }
    });
  });

  group('Pakistan cities', () {
    test('hundreds of towns across all provinces, searchable and locatable', () {
      expect(Catalog.cities.length, greaterThan(350));
      for (final code in pkProvinces.keys) {
        expect(pkCities.any((c) => c.province == code), isTrue, reason: code);
      }
      expect(Catalog.provinceOf('Mithi', 'en'), 'Sindh');
      expect(Catalog.provinceOf('Khaplu', 'en'), 'Gilgit-Baltistan');
      expect(Catalog.city('dera ghazi khan')?.name, 'Dera Ghazi Khan');
      expect(Catalog.nearestCity(24.75, 69.81), 'Mithi');
      expect(Catalog.isValidCustomCity('Pir Jo Goth'), isTrue);
      expect(Catalog.isValidCustomCity('<b>'), isFalse);
    });

    test('climate zones for demo weather', () {
      expect(MockWeatherRepository.zoneOf('Sibi'), 'hot');
      expect(MockWeatherRepository.zoneOf('Ziarat'), 'highland');
      expect(MockWeatherRepository.zoneOf('Hunza'), 'north');
      expect(MockWeatherRepository.zoneOf('Thatta'), 'coast');
      expect(MockWeatherRepository.zoneOf('Jhelum'), 'potohar');
      expect(MockWeatherRepository.zoneOf('Okara'), 'punjab');
      expect(MockWeatherRepository.zoneOf('Some Village'), 'punjab');
    });
  });
}
