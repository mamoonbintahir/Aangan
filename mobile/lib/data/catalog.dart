/// Static reference data for V1. In Phase 3 categories/breeds move to the
/// backend (admin-managed) and this file becomes the offline fallback.
library;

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

  static const cities = <String>[
    'Karachi', 'Lahore', 'Islamabad', 'Rawalpindi', 'Faisalabad', 'Multan',
    'Peshawar', 'Quetta', 'Hyderabad', 'Gujranwala', 'Sialkot', 'Bahawalpur',
    'Sargodha', 'Sukkur', 'Larkana', 'Abbottabad', 'Mardan', 'Sahiwal', 'Okara',
    'Jhang', 'Dera Ghazi Khan', 'Rahim Yar Khan', 'Gujrat', 'Sheikhupura',
    'Kasur', 'Chiniot', 'Jacobabad', 'Nawabshah', 'Dera Ismail Khan', 'Kohat',
    'Bannu', 'Swat', 'Murree', 'Muzaffarabad', 'Mirpur', 'Gilgit', 'Skardu',
    'Turbat', 'Gwadar', 'Khuzdar',
  ];

  /// Approximate city coordinates (lat, lon) for "use my location".
  static const cityCoords = <String, (double, double)>{
    'Karachi': (24.86, 67.01), 'Lahore': (31.55, 74.34), 'Islamabad': (33.68, 73.05),
    'Rawalpindi': (33.6, 73.04), 'Faisalabad': (31.42, 73.08), 'Multan': (30.2, 71.47),
    'Peshawar': (34.01, 71.58), 'Quetta': (30.18, 66.99), 'Hyderabad': (25.39, 68.37),
    'Gujranwala': (32.16, 74.19), 'Sialkot': (32.49, 74.53), 'Bahawalpur': (29.4, 71.68),
    'Sargodha': (32.08, 72.67), 'Sukkur': (27.7, 68.86), 'Larkana': (27.56, 68.21),
    'Abbottabad': (34.15, 73.21), 'Mardan': (34.2, 72.04), 'Sahiwal': (30.66, 73.11),
    'Okara': (30.81, 73.45), 'Jhang': (31.27, 72.32), 'Dera Ghazi Khan': (30.05, 70.64),
    'Rahim Yar Khan': (28.42, 70.3), 'Gujrat': (32.57, 74.08), 'Sheikhupura': (31.71, 73.98),
    'Kasur': (31.12, 74.45), 'Chiniot': (31.72, 72.98), 'Jacobabad': (28.28, 68.44),
    'Nawabshah': (26.24, 68.41), 'Dera Ismail Khan': (31.83, 70.9), 'Kohat': (33.58, 71.44),
    'Bannu': (32.99, 70.6), 'Swat': (34.77, 72.36), 'Murree': (33.91, 73.39),
    'Muzaffarabad': (34.37, 73.47), 'Mirpur': (33.15, 73.75), 'Gilgit': (35.92, 74.31),
    'Skardu': (35.3, 75.63), 'Turbat': (26.0, 63.05), 'Gwadar': (25.12, 62.32),
    'Khuzdar': (27.81, 66.61),
  };

  /// Nearest supported city to a coordinate (simple equirectangular distance).
  static String nearestCity(double lat, double lon) {
    String best = cities.first;
    var bestD = double.infinity;
    cityCoords.forEach((name, c) {
      final dLat = c.$1 - lat;
      final dLon = (c.$2 - lon) * 0.85; // cos(~31°)
      final d = dLat * dLat + dLon * dLon;
      if (d < bestD) {
        bestD = d;
        best = name;
      }
    });
    return best;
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
