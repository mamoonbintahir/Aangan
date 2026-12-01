/// Static reference data for V1. In Phase 3 categories/breeds move to the
/// backend (admin-managed) and this file becomes the offline fallback.
library;

enum AnimalGroup { birds, livestock }

class AnimalCategory {
  const AnimalCategory({
    required this.id,
    required this.group,
    required this.en,
    required this.ur,
    required this.emoji,
    required this.breeds,
  });

  final String id;
  final AnimalGroup group;
  final String en;
  final String ur;
  final String emoji;
  final List<String> breeds;

  String label(String lang) => lang == 'ur' ? ur : en;
}

class Catalog {
  Catalog._();

  static const categories = <AnimalCategory>[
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

  static AnimalCategory byId(String id) =>
      categories.firstWhere((c) => c.id == id, orElse: () => categories.first);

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
