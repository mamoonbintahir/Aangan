import 'package:aangan/core/l10n/app_strings.dart';
import 'package:aangan/data/catalog.dart';
import 'package:aangan/data/mock/mock_ai.dart';
import 'package:aangan/data/mock/mock_repositories.dart';
import 'package:aangan/data/models/listing.dart';
import 'package:aangan/data/models/reminder.dart';
import 'package:aangan/data/models/weather.dart';
import 'package:aangan/data/repositories/repositories.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Restricted species guard', () {
    test('flags protected wildlife in English, Roman Urdu and Urdu', () {
      expect(Catalog.isRestricted('Peregrine falcon for sale'), isTrue);
      expect(Catalog.isRestricted('pahari tota pair'), isTrue);
      expect(Catalog.isRestricted('خوبصورت باز'), isTrue);
    });

    test('does not flag normal listings or substrings', () {
      expect(Catalog.isRestricted('Beetal goat with feed bowl'), isFalse); // "bowl" ≠ "owl"
      expect(Catalog.isRestricted('Cockatiel pair'), isFalse);
      expect(Catalog.isRestricted('Bazaar price Aseel'), isFalse); // "bazaar" ≠ "baz"
      expect(Catalog.isRestricted('بازار سے لیا گیا بکرا'), isFalse); // بازار ≠ باز
    });

    test('mock backend rejects restricted listings', () async {
      final repo = MockListingRepository();
      final listing = Listing(
        id: 'x',
        title: 'Falcon chick',
        categoryId: 'parrots',
        price: 1000,
        city: 'Lahore',
        sellerId: 'u',
        sellerName: 'U',
        sellerPhone: '+923001234567',
        createdAt: DateTime.now(),
      );
      await expectLater(repo.save(listing), throwsA(isA<AppException>()));
    });
  });

  group('Marketplace search (mock)', () {
    test('filters by city, group and price, sorts by price', () async {
      final repo = MockListingRepository();
      final res = await repo.search(const ListingQuery(
        group: AnimalGroup.livestock,
        maxPrice: 200000,
        sort: ListingSort.priceLow,
      ), pageSize: 50);
      expect(res.items, isNotEmpty);
      expect(res.items.every((l) => l.category.group == AnimalGroup.livestock), isTrue);
      expect(res.items.every((l) => l.price <= 200000), isTrue);
      for (var i = 1; i < res.items.length; i++) {
        expect(res.items[i - 1].price <= res.items[i].price, isTrue);
      }
    });

    test('paginates', () async {
      final repo = MockListingRepository();
      final p0 = await repo.search(const ListingQuery(), pageSize: 5);
      final p1 = await repo.search(const ListingQuery(), page: 1, pageSize: 5);
      expect(p0.items.length, 5);
      expect(p0.hasMore, isTrue);
      expect(p1.items.first.id, isNot(p0.items.first.id));
    });
  });

  group('AI safety (mock)', () {
    test('detects urgent symptoms in English, Roman Urdu and Urdu', () {
      expect(looksUrgent('my goat is bleeding'), isTrue);
      expect(looksUrgent('bakri ko saans nahi aa rahi'), isTrue);
      expect(looksUrgent('طوطے کے منہ سے خون'), isTrue);
      expect(looksUrgent('what to feed lovebirds'), isFalse);
    });

    test('listing assistant never invents health or vaccination claims', () async {
      final ai = MockAiRepository();
      final text = await ai.improveListingDescription(
        categoryId: 'goats',
        title: 'Beetal goat',
        breed: 'Beetal',
        lang: 'en',
      );
      final lower = text.toLowerCase();
      for (final banned in ['vaccinat', 'healthy', 'pure', 'pedigree', 'certified']) {
        expect(lower.contains(banned), isFalse, reason: banned);
      }
      expect(text, contains('Beetal'));
    });
  });

  group('Reminders', () {
    test('daily reminder rolls forward to the next occurrence', () {
      final r = Reminder(id: '1', title: 't', at: DateTime(2026, 1, 1, 9), repeat: ReminderRepeat.daily);
      expect(r.nextOccurrence(DateTime(2026, 1, 5, 10)), DateTime(2026, 1, 6, 9));
      expect(r.isDone(DateTime(2026, 2, 1)), isFalse);
    });

    test('one-off reminder in the past is done', () {
      final r = Reminder(id: '1', title: 't', at: DateTime(2026, 1, 1, 9));
      expect(r.isDone(DateTime(2026, 1, 2)), isTrue);
    });
  });

  group('Weather tips', () {
    WeatherInfo info(int max, int min, WeatherCondition c) => WeatherInfo(
          city: 'X',
          tempC: max - 2,
          condition: c,
          humidity: 40,
          updatedAt: DateTime(2026),
          days: List.generate(3, (i) => WeatherDay(date: DateTime(2026, 1, i + 1), minC: min, maxC: max, condition: c)),
        );

    test('heat, rain, cold and none', () {
      expect(info(41, 28, WeatherCondition.sunny).tip, WeatherTip.heat);
      expect(info(30, 20, WeatherCondition.rain).tip, WeatherTip.rain);
      expect(info(12, 2, WeatherCondition.cold).tip, WeatherTip.cold);
      expect(info(30, 20, WeatherCondition.sunny).tip, isNull);
    });
  });

  group('Localisation', () {
    test('every English key has an Urdu translation', () {
      final missing = AppStrings.en.keys.where((k) => !AppStrings.ur.containsKey(k)).toList();
      expect(missing, isEmpty);
    });

    test('falls back to English, then to the key', () {
      expect(AppStrings.of('ur', 'nav_market'), 'منڈی');
      expect(AppStrings.of('en', 'nav_market'), 'Market');
      expect(AppStrings.of('ur', 'no_such_key'), 'no_such_key');
    });
  });
}
