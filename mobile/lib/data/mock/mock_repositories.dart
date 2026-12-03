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
  Future<AppUser> signInWithGoogle() async {
    await mockLatency(700);
    return AppUser(id: MockIds.currentUser, phone: '', createdAt: DateTime.now());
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
      categoryId: 'goats',
      name: 'Rani',
      breed: 'Beetal',
      sex: AnimalSex.female,
      birthDate: DateTime.now().subtract(const Duration(days: 365 * 3 + 40)),
      notes: 'Good mother, usually twins.',
      createdAt: DateTime.now().subtract(const Duration(days: 400)),
    ),
    Animal(
      id: 'a2',
      categoryId: 'parrots',
      name: 'Pari',
      breed: 'Budgerigar',
      sex: AnimalSex.female,
      birthDate: DateTime.now().subtract(const Duration(days: 420)),
      createdAt: DateTime.now().subtract(const Duration(days: 200)),
    ),
    Animal(
      id: 'a3',
      categoryId: 'lovebirds',
      name: 'Mitthu & Rani',
      breed: "Fischer's",
      quantity: 2,
      sex: AnimalSex.mixed,
      birthDate: DateTime.now().subtract(const Duration(days: 380)),
      notes: 'Like apple slices in the morning.',
      createdAt: DateTime.now().subtract(const Duration(days: 40)),
    ),
    Animal(
      id: 'a4',
      categoryId: 'goats',
      name: 'Sultan',
      breed: 'Beetal',
      sex: AnimalSex.male,
      birthDate: DateTime.now().subtract(const Duration(days: 365 * 2 + 100)),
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
      animalId: 'a3',
    ),
    Reminder(
      id: 'r2',
      title: 'Vet visit for goats',
      at: DateTime.now().add(const Duration(days: 4)),
      animalId: 'a4',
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

/// Demo weather built from approximate monthly climate normals per zone
/// (max °C, min °C, humidity %, rainy-day chance) so seasons look realistic.
class MockWeatherRepository implements WeatherRepository {
  // Jan..Dec
  static const _zones = <String, List<(int, int, int, int)>>{
    // Jacobabad, Sukkur, Larkana, Nawabshah, Turbat, Multan, Bahawalpur, DG Khan, RY Khan
    'hot': [(23, 8, 55, 5), (26, 11, 50, 5), (32, 17, 45, 5), (39, 23, 35, 3), (44, 28, 30, 3), (46, 30, 40, 5),
            (41, 30, 60, 20), (39, 29, 65, 20), (38, 26, 60, 10), (36, 20, 50, 3), (30, 13, 50, 3), (25, 9, 55, 5)],
    // Lahore, Faisalabad, Gujranwala, Sialkot, Sargodha, Sahiwal, Okara, Jhang, Kasur, Chiniot, Sheikhupura, Gujrat
    'punjab': [(18, 6, 70, 10), (22, 9, 65, 12), (27, 14, 55, 12), (34, 19, 40, 8), (39, 24, 30, 8), (40, 27, 40, 15),
               (36, 27, 75, 40), (35, 26, 78, 35), (35, 24, 65, 15), (32, 18, 55, 3), (26, 11, 60, 3), (21, 7, 68, 5)],
    // Karachi, Hyderabad, Gwadar
    'coast': [(26, 13, 55, 3), (28, 15, 58, 3), (31, 19, 65, 3), (34, 23, 70, 0), (35, 27, 74, 0), (35, 29, 76, 5),
              (33, 28, 80, 15), (32, 27, 80, 15), (33, 26, 78, 8), (35, 23, 65, 0), (32, 18, 55, 0), (28, 14, 52, 3)],
    // Islamabad, Rawalpindi, Peshawar, Mardan, Kohat, Bannu, DI Khan, Mirpur
    'potohar': [(17, 3, 65, 15), (19, 6, 65, 20), (24, 11, 60, 20), (30, 16, 50, 15), (36, 21, 40, 10), (39, 25, 45, 20),
                (35, 25, 70, 45), (34, 24, 75, 40), (33, 21, 65, 20), (30, 14, 55, 5), (24, 8, 60, 5), (19, 4, 65, 10)],
    // Quetta, Khuzdar
    'highland': [(10, -3, 60, 15), (12, -1, 58, 15), (18, 4, 50, 15), (24, 8, 40, 10), (30, 12, 30, 5), (34, 16, 25, 3),
                 (35, 19, 30, 5), (34, 17, 30, 5), (30, 11, 30, 3), (25, 5, 35, 3), (19, 0, 40, 3), (13, -2, 50, 10)],
    // Gilgit, Skardu, Swat, Murree, Abbottabad, Muzaffarabad
    'north': [(9, -2, 60, 15), (11, 0, 60, 20), (16, 5, 55, 25), (22, 9, 50, 25), (27, 13, 45, 20), (32, 17, 40, 15),
              (32, 19, 55, 30), (31, 18, 60, 30), (28, 14, 55, 15), (23, 8, 50, 8), (17, 3, 55, 8), (11, 0, 60, 12)],
  };

  static const _cityZone = {
    'Jacobabad': 'hot', 'Sukkur': 'hot', 'Larkana': 'hot', 'Nawabshah': 'hot', 'Turbat': 'hot', 'Multan': 'hot',
    'Bahawalpur': 'hot', 'Dera Ghazi Khan': 'hot', 'Rahim Yar Khan': 'hot',
    'Karachi': 'coast', 'Hyderabad': 'coast', 'Gwadar': 'coast',
    'Islamabad': 'potohar', 'Rawalpindi': 'potohar', 'Peshawar': 'potohar', 'Mardan': 'potohar', 'Kohat': 'potohar',
    'Bannu': 'potohar', 'Dera Ismail Khan': 'potohar', 'Mirpur': 'potohar',
    'Quetta': 'highland', 'Khuzdar': 'highland',
    'Gilgit': 'north', 'Skardu': 'north', 'Swat': 'north', 'Murree': 'north', 'Abbottabad': 'north', 'Muzaffarabad': 'north',
  };

  /// Climate zone for any city: explicit overrides, else from province and
  /// coordinates (so all ~390 listed towns get sensible demo weather).
  static String zoneOf(String city) {
    final fixed = _cityZone[city];
    if (fixed != null) return fixed;
    final c = Catalog.city(city);
    if (c == null) return 'punjab';
    final (p, lat, lon) = (c.province, c.lat, c.lon);
    if (p == 'GB' || lat >= 35) return 'north';
    if (p == 'AJK' || (p == 'KP' && lat >= 34.4) || (lat >= 33.85 && lon >= 73.0)) return 'north';
    if (p == 'BA') {
      if (lat < 25.7) return 'coast';
      if (lon >= 67.5 && lat < 29.8) return 'hot'; // Kachhi plain (Sibi, Dera Murad Jamali)
      return lat >= 28.5 ? 'highland' : 'hot';
    }
    if (lat < 25.6 && lon < 69.0) return 'coast';
    if (p == 'SD') return 'hot';
    if (p == 'KP' || p == 'IS' || lat >= 32.8) return 'potohar';
    if (lat < 29.8 || lon < 71.0) return 'hot';
    return 'punjab';
  }

  @override
  Future<WeatherInfo> forCity(String city) async {
    await mockLatency(400);
    final now = DateTime.now();
    final table = _zones[zoneOf(city)]!;
    final seed = city.codeUnits.fold<int>(0, (a, b) => a + b) + now.day;
    final days = List.generate(7, (i) {
      final d = DateTime(now.year, now.month, now.day + i);
      final (maxC, minC, rh, rainChance) = table[d.month - 1];
      final wobble = ((seed + i * 7) % 5) - 2; // ±2 °C day-to-day variation
      final rainy = ((seed + i * 13) % 100) < rainChance;
      final minT = minC + wobble ~/ 2;
      return WeatherDay(
        date: d,
        maxC: maxC + wobble - (rainy ? 3 : 0),
        minC: minT,
        rhMean: (rh + (rainy ? 12 : 0)).clamp(10, 98),
        condition: rainy
            ? WeatherCondition.rain
            : minT <= 2
                ? WeatherCondition.cold
                : (i.isEven ? WeatherCondition.sunny : WeatherCondition.partlyCloudy),
      );
    });
    final today = days.first;
    return WeatherInfo(
      city: city,
      tempC: today.maxC - 2,
      condition: today.condition,
      humidity: today.rhMean ?? 50,
      days: days,
      updatedAt: now,
      isDemo: true,
    );
  }
}
