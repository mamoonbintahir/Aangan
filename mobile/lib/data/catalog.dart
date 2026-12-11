/// Static reference data for V1. In Phase 3 categories/breeds move to the
/// backend (admin-managed) and this file becomes the offline fallback.
library;

import 'pk_cities.dart';
import 'reproduction.dart';

enum AnimalGroup { birds, livestock }

class AnimalCategory {
  const AnimalCategory({
    required this.id,
    required this.group,
    required this.en,
    required this.ur,
    required this.emoji,
    required this.breeds,
    this.reproOverride,
  });

  final String id;
  final AnimalGroup group;
  final String en;
  final String ur;
  final String emoji;
  final List<String> breeds;
  final Repro? reproOverride;

  /// Gestation/incubation figures (server value, else built-in default).
  Repro? get repro => reproOverride ?? reproDefaults[id];

  /// Optional photo bundled with the app (add assets/categories/<id>.jpg).
  String get imageAsset => 'assets/categories/$id.jpg';

  String label(String lang) => lang == 'ur' ? ur : en;

  factory AnimalCategory.fromJson(Map<String, dynamic> j) => AnimalCategory(
        id: j['key'] as String,
        group: j['group'] == 'livestock' ? AnimalGroup.livestock : AnimalGroup.birds,
        en: j['en'] as String,
        ur: (j['ur'] as String?) ?? j['en'] as String,
        emoji: (j['emoji'] as String?) ?? '🐾',
        breeds: ((j['breeds'] as List?) ?? const []).cast<String>(),
        reproOverride: j['repro'] is Map ? Repro.fromJson(Map<String, dynamic>.from(j['repro'] as Map)) : null,
      );
}

class Catalog {
  Catalog._();

  /// Current categories: built-in defaults, replaced by the server catalog
  /// (admin-managed) once loaded — see [updateFromServer].
  static List<AnimalCategory> categories = defaults;

  static void updateFromServer(List<AnimalCategory> fromServer) {
    if (fromServer.isNotEmpty) categories = fromServer;
  }

  static const defaults = <AnimalCategory>[
    AnimalCategory(
      id: 'parrots', group: AnimalGroup.birds, en: 'Parrots', ur: 'طوطے', emoji: '🦜',
      breeds: ['Cockatiel', 'Budgerigar', 'Sun Conure', 'Green-cheeked Conure', 'Lutino Cockatiel'],
    ),
    AnimalCategory(
      id: 'lovebirds', group: AnimalGroup.birds, en: 'Lovebirds', ur: 'لو برڈز', emoji: '🐦',
      breeds: ["Fischer's", 'Peach-faced', 'Opaline', 'Masked', 'Parblue'],
    ),
    AnimalCategory(
      id: 'finches', group: AnimalGroup.birds, en: 'Finches', ur: 'فنچ', emoji: '🐤',
      breeds: ['Zebra Finch', 'Gouldian Finch', 'Society Finch', 'Java Sparrow'],
    ),
    AnimalCategory(
      id: 'pigeons', group: AnimalGroup.birds, en: 'Pigeons', ur: 'کبوتر', emoji: '🕊️',
      breeds: ['Lakha', 'Teddy', 'Kabli', 'Shirazi', 'Fantail', 'Lotan'],
    ),
    AnimalCategory(
      id: 'doves', group: AnimalGroup.birds, en: 'Doves', ur: 'فاختائیں', emoji: '🕊️',
      breeds: ['Diamond Dove', 'Ringneck Dove'],
    ),
    AnimalCategory(
      id: 'poultry', group: AnimalGroup.birds, en: 'Poultry', ur: 'مرغیاں', emoji: '🐓',
      breeds: ['Aseel', 'Desi', 'Golden Misri', 'Fayoumi', 'Australorp', 'Rhode Island Red'],
    ),
    AnimalCategory(
      id: 'goats', group: AnimalGroup.livestock, en: 'Goats', ur: 'بکریاں', emoji: '🐐',
      breeds: ['Beetal', 'Teddy', 'Kamori', 'Barbari', 'Nachi', 'Dera Din Panah'],
    ),
    AnimalCategory(
      id: 'sheep', group: AnimalGroup.livestock, en: 'Sheep', ur: 'بھیڑ / دنبہ', emoji: '🐑',
      breeds: ['Kajli', 'Lohi', 'Kachhi', 'Balochi Dumba'],
    ),
    AnimalCategory(
      id: 'cows', group: AnimalGroup.livestock, en: 'Cows', ur: 'گائے', emoji: '🐄',
      breeds: ['Sahiwal', 'Cholistani', 'Red Sindhi', 'Friesian Cross', 'Jersey Cross'],
    ),
    AnimalCategory(
      id: 'bulls', group: AnimalGroup.livestock, en: 'Bulls', ur: 'بیل', emoji: '🐂',
      breeds: ['Sahiwal', 'Cholistani', 'Dhanni', 'Bhagnari'],
    ),
    AnimalCategory(
      id: 'buffaloes', group: AnimalGroup.livestock, en: 'Buffaloes', ur: 'بھینسیں', emoji: '🐃',
      breeds: ['Nili-Ravi', 'Kundi', 'Azi Kheli'],
    ),
  ];

  static AnimalCategory byId(String id) => categories.firstWhere(
        (c) => c.id == id,
        orElse: () => defaults.firstWhere((c) => c.id == id,
            orElse: () => AnimalCategory(
                id: id, group: AnimalGroup.birds, en: id, ur: id, emoji: '🐾', breeds: const [])),
      );

  static List<AnimalCategory> ofGroup(AnimalGroup g) =>
      categories.where((c) => c.group == g).toList();

  /// Every city / town in the shared list (see pk_cities.dart), A–Z.
  static final List<String> cities = [for (final c in pkCities) c.name]..sort();

  static final Map<String, PkCity> _byName = {for (final c in pkCities) c.name.toLowerCase(): c};

  /// The listed city for a name (case-insensitive), or null for a custom town.
  static PkCity? city(String name) => _byName[name.trim().toLowerCase()];

  /// Province / region label for a listed city, or null.
  static String? provinceOf(String name, String lang) {
    final c = city(name);
    if (c == null) return null;
    final p = pkProvinces[c.province];
    return p == null ? null : (lang == 'ur' ? p.$2 : p.$1);
  }

  /// Largest cities, shown first in the picker.
  static const majorCities = <String>[
    'Karachi', 'Lahore', 'Islamabad', 'Rawalpindi', 'Faisalabad', 'Multan', 'Peshawar',
    'Quetta', 'Hyderabad', 'Gujranwala', 'Sialkot', 'Bahawalpur', 'Sargodha', 'Sukkur',
  ];

  /// A town typed by the user that is not in the list: letters (any script),
  /// spaces, dots, hyphens, apostrophes and brackets; 2–50 characters.
  static final _customCity = RegExp(r"^[\p{L}][\p{L}\p{M} .'()-]{1,49}$", unicode: true);
  static bool isValidCustomCity(String name) => _customCity.hasMatch(name.trim());

  /// Nearest listed city to a coordinate (simple equirectangular distance).
  static String nearestCity(double lat, double lon) {
    var best = pkCities.first;
    var bestD = double.infinity;
    for (final c in pkCities) {
      final dLat = c.lat - lat;
      final dLon = (c.lon - lon) * 0.85; // cos(~31°)
      final d = dLat * dLat + dLon * dLon;
      if (d < bestD) {
        bestD = d;
        best = c;
      }
    }
    return best.name;
  }

  /// Seed blocklist for protected / illegally traded wildlife (English,
  /// Urdu and Roman Urdu). The backend enforces the authoritative,
  /// admin-managed list; this only gives early feedback in the app.
  /// Needs legal review against provincial wildlife acts before launch.
  static const restrictedKeywords = <String>[
    'falcon', 'baaz', 'baz','shikra', 'houbara', 'tilor', 'eagle', 'owl',
    'ullu', 'alexandrine', 'pahari tota', 'raw tota', 'kashmiri tota',
    'peregrine', 'saker', 'deer', 'hiran', 'turtle', 'kachua', 'tortoise',
    'monkey', 'bandar', 'pangolin', 'markhor', 'ibex', 'urial',
    'باز', 'شکرا', 'تلور', 'الو', 'ہرن', 'کچھوا', 'بندر', 'پہاڑی طوطا',
  ];

  static final _latin = RegExp(r'^[a-z ]+$');
  static const _urduSep = r'[\s،۔.,!?؟()]';

  static bool isRestricted(String text) {
    final t = text.toLowerCase();
    for (final k in restrictedKeywords) {
      // Whole-word match so "bowl" does not trigger "owl" and
      // "بازار" (bazaar) does not trigger "باز" (falcon).
      final hit = _latin.hasMatch(k)
          ? RegExp('\\b${RegExp.escape(k)}\\b').hasMatch(t)
          : RegExp('(^|$_urduSep)${RegExp.escape(k)}(\$|$_urduSep)').hasMatch(t);
      if (hit) return true;
    }
    return false;
  }
}
