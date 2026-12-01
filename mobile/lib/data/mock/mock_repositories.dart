// DEMO implementations used while USE_MOCKS=true.
import '../../core/config/app_config.dart';
import '../catalog.dart';
import '../models/animal.dart';
import '../models/app_user.dart';
import '../models/listing.dart';
import '../models/reminder.dart';
import '../models/weather.dart';
import '../repositories/repositories.dart';
import 'mock_data.dart';

class MockAuthRepository implements AuthRepository {
  String? _pendingPhone;

  @override
  Future<String> sendOtp(String phoneE164, {bool resend = false, void Function(AppUser user)? onAutoVerified}) async {
    await mockLatency(700);
    _pendingPhone = phoneE164;
    return 'mock-verification';
  }

  @override
  Future<AppUser> verifyOtp({required String verificationId, required String code}) async {
    await mockLatency(700);
    if (code != AppConfig.mockOtp) throw const AppException('invalid_otp');
    return AppUser(
      id: MockIds.currentUser,
      phone: _pendingPhone ?? '+923000000000',
      createdAt: DateTime.now(),
    );
  }

  @override
  Future<AppUser> updateProfile(AppUser user) async {
    await mockLatency(300);
    return user;
  }

  @override
  Future<AppUser?> fetchCurrentUser() async => null;

  @override
  Future<void> updateNotificationPrefs(Map<String, bool> prefs) async {}

  @override
  Future<String?> idToken() async => null;

  @override
  Future<void> logout() => mockLatency(200);

  @override
  Future<void> deleteAccount() => mockLatency(800);
}

class MockListingRepository implements ListingRepository {
  final List<Listing> _items = seedListings();
  final Set<String> _saved = {'l2'};
  final Set<String> _blockedSellers = {};
  final List<Map<String, String?>> reports = [];

  Iterable<Listing> get _visible => _items.where((l) =>
      l.status == ListingStatus.active && !_blockedSellers.contains(l.sellerId));

  @override
  Future<PagedResult<Listing>> search(ListingQuery q, {int page = 0, int pageSize = 10}) async {
    await mockLatency();
    final text = q.text.trim().toLowerCase();
    final results = _visible.where((l) {
      if (text.isNotEmpty) {
        final hay = '${l.title} ${l.breed ?? ''} ${l.category.en} ${l.category.ur} ${l.city}'
            .toLowerCase();
        if (!hay.contains(text)) return false;
      }
      if (q.group != null && l.category.group != q.group) return false;
      if (q.categoryId != null && l.categoryId != q.categoryId) return false;
      if (q.city != null && l.city != q.city) return false;
      if (q.minPrice != null && l.price < q.minPrice!) return false;
      if (q.maxPrice != null && l.price > q.maxPrice!) return false;
      if (q.type != null && l.type != q.type) return false;
      return true;
    }).toList();

    results.sort((a, b) => switch (q.sort) {
          ListingSort.newest => b.createdAt.compareTo(a.createdAt),
          ListingSort.priceLow => a.price.compareTo(b.price),
          ListingSort.priceHigh => b.price.compareTo(a.price),
        });

    final total = results.length;
    final start = page * pageSize;
    if (start >= total) {
      return const PagedResult(items: [], hasMore: false);
    }
    final end = (start + pageSize).clamp(0, total);
    return PagedResult(items: results.sublist(start, end), hasMore: end < total);
  }

  @override
  Future<Listing?> getById(String id) async {
    await mockLatency(300);
    return _items.where((l) => l.id == id).firstOrNull;
  }

  @override
  Future<List<Listing>> recommended({AnimalGroup? group, String? city}) async {
    await mockLatency();
    final list = _visible.where((l) => group == null || l.category.group == group).toList()
      ..sort((a, b) {
        // Same-city listings first, then newest.
        final ac = a.city == city ? 0 : 1;
        final bc = b.city == city ? 0 : 1;
        return ac != bc ? ac.compareTo(bc) : b.createdAt.compareTo(a.createdAt);
      });
    return list.take(8).toList();
  }

  @override
  Future<List<Listing>> myListings() async {
    await mockLatency(350);
    return _items.where((l) => l.sellerId == MockIds.currentUser).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  @override
  Future<Listing> save(Listing listing) async {
    await mockLatency(800);
    if (Catalog.isRestricted('${listing.title} ${listing.breed ?? ''} ${listing.description}')) {
      throw const AppException('restricted_species');
    }
    final i = _items.indexWhere((l) => l.id == listing.id);
    if (i >= 0) {
      _items[i] = listing;
    } else {
      _items.insert(0, listing);
    }
    return listing;
  }

  @override
  Future<void> delete(String id) async {
    await mockLatency(400);
    _items.removeWhere((l) => l.id == id);
    _saved.remove(id);
  }

  @override
  Future<Listing> markSold(String id) async {
    await mockLatency(400);
    final i = _items.indexWhere((l) => l.id == id);
    if (i < 0) throw const AppException('not_found');
    _items[i] = _items[i].copyWith(status: ListingStatus.sold);
    return _items[i];
  }

  @override
  Future<Set<String>> savedIds() async {
    await mockLatency(200);
    return {..._saved};
  }

  @override
  Future<bool> toggleSaved(String id) async {
    await mockLatency(150);
    if (_saved.remove(id)) return false;
    _saved.add(id);
    return true;
  }

  @override
  Future<List<Listing>> savedListings() async {
    await mockLatency(350);
    return _items.where((l) => _saved.contains(l.id)).toList();
  }

  @override
  Future<void> report({required String listingId, required String reason, String? details}) async {
    await mockLatency(600);
    reports.add({'listingId': listingId, 'reason': reason, 'details': details});
  }

  @override
  Future<void> blockSeller(String sellerId) async {
    await mockLatency(300);
    _blockedSellers.add(sellerId);
  }
}

class MockAnimalRepository implements AnimalRepository {
  final List<Animal> _items = [
    Animal(
      id: 'a1',
      categoryId: 'lovebirds',
      name: 'Mitthu & Rani',
      breed: "Fischer's",
      quantity: 2,
      age: '1 year',
      notes: 'Like apple slices in the morning.',
      createdAt: DateTime.now().subtract(const Duration(days: 40)),
    ),
    Animal(
      id: 'a2',
      categoryId: 'goats',
      breed: 'Beetal',
      quantity: 3,
      createdAt: DateTime.now().subtract(const Duration(days: 12)),
    ),
  ];

  @override
  Future<List<Animal>> list() async {
    await mockLatency(350);
    return [..._items];
  }

  @override
  Future<Animal?> get(String id) async {
    await mockLatency(200);
    return _items.where((a) => a.id == id).firstOrNull;
  }

  @override
  Future<Animal> save(Animal animal) async {
    await mockLatency(500);
    final i = _items.indexWhere((a) => a.id == animal.id);
    if (i >= 0) {
      _items[i] = animal;
    } else {
      _items.insert(0, animal);
    }
    return animal;
  }

  @override
  Future<void> delete(String id) async {
    await mockLatency(300);
    _items.removeWhere((a) => a.id == id);
  }
}

class MockReminderRepository implements ReminderRepository {
  final List<Reminder> _items = [
    Reminder(
      id: 'r1',
      title: 'Clean water bowls',
      at: DateTime.now().add(const Duration(hours: 3)),
      repeat: ReminderRepeat.daily,
      animalId: 'a1',
    ),
    Reminder(
      id: 'r2',
      title: 'Vet visit for goats',
      at: DateTime.now().add(const Duration(days: 4)),
      animalId: 'a2',
    ),
  ];

  @override
  Future<List<Reminder>> list() async {
    await mockLatency(300);
    final now = DateTime.now();
    return [..._items]
      ..sort((a, b) => a.nextOccurrence(now).compareTo(b.nextOccurrence(now)));
  }

  @override
  Future<Reminder> save(Reminder reminder) async {
    await mockLatency(300);
    final i = _items.indexWhere((r) => r.id == reminder.id);
    if (i >= 0) {
      _items[i] = reminder;
    } else {
      _items.add(reminder);
    }
    return reminder;
  }

  @override
  Future<void> delete(String id) async {
    await mockLatency(200);
    _items.removeWhere((r) => r.id == id);
  }
}

class MockCatalogRepository implements CatalogRepository {
  @override
  Future<List<AnimalCategory>> categories() async => const [];
}

class MockWeatherRepository implements WeatherRepository {
  static const _hot = {'Jacobabad', 'Sukkur', 'Larkana', 'Multan', 'Bahawalpur',
      'Dera Ghazi Khan', 'Rahim Yar Khan', 'Nawabshah', 'Turbat'};
  static const _cold = {'Quetta', 'Murree', 'Gilgit', 'Skardu', 'Swat', 'Abbottabad'};
  static const _humid = {'Karachi', 'Gwadar', 'Hyderabad'};

  @override
  Future<WeatherInfo> forCity(String city) async {
    await mockLatency(400);
    final now = DateTime.now();
    final base = _hot.contains(city)
        ? 40
        : _cold.contains(city)
            ? 8
            : _humid.contains(city)
                ? 33
                : 31;
    final days = List.generate(7, (i) {
      final max = base + (i % 3) - 1;
      final cond = _cold.contains(city)
          ? (i == 2 ? WeatherCondition.cold : WeatherCondition.partlyCloudy)
          : (i == 1 && !_hot.contains(city))
              ? WeatherCondition.rain
              : (i.isEven ? WeatherCondition.sunny : WeatherCondition.partlyCloudy);
      return WeatherDay(
        date: DateTime(now.year, now.month, now.day + i),
        minC: max - (_cold.contains(city) ? 9 : 10),
        maxC: max,
        condition: cond,
      );
    });
    return WeatherInfo(
      city: city,
      tempC: base - 2,
      condition: days.first.condition,
      humidity: _humid.contains(city) ? 72 : 38,
      days: days,
      updatedAt: now,
      isDemo: true,
    );
  }
}
