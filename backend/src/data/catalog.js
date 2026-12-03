// Seed reference data. Categories, breeds and restricted keywords are copied
// into MongoDB on first start and are admin-editable afterwards.

const categories = [
  { key: 'parrots', group: 'birds', en: 'Parrots', ur: 'طوطے', emoji: '🦜', breeds: ['Cockatiel', 'Budgerigar', 'Sun Conure', 'Green-cheeked Conure', 'Lutino Cockatiel'] },
  { key: 'lovebirds', group: 'birds', en: 'Lovebirds', ur: 'لو برڈز', emoji: '🐦', breeds: ["Fischer's", 'Peach-faced', 'Opaline', 'Masked', 'Parblue'] },
  { key: 'finches', group: 'birds', en: 'Finches', ur: 'فنچ', emoji: '🐤', breeds: ['Zebra Finch', 'Gouldian Finch', 'Society Finch', 'Java Sparrow'] },
  { key: 'pigeons', group: 'birds', en: 'Pigeons', ur: 'کبوتر', emoji: '🕊️', breeds: ['Lakha', 'Teddy', 'Kabli', 'Shirazi', 'Fantail', 'Lotan'] },
  { key: 'doves', group: 'birds', en: 'Doves', ur: 'فاختائیں', emoji: '🕊️', breeds: ['Diamond Dove', 'Ringneck Dove'] },
  { key: 'poultry', group: 'birds', en: 'Poultry', ur: 'مرغیاں', emoji: '🐓', breeds: ['Aseel', 'Desi', 'Golden Misri', 'Fayoumi', 'Australorp', 'Rhode Island Red'] },
  { key: 'goats', group: 'livestock', en: 'Goats', ur: 'بکریاں', emoji: '🐐', breeds: ['Beetal', 'Teddy', 'Kamori', 'Barbari', 'Nachi', 'Dera Din Panah'] },
  { key: 'sheep', group: 'livestock', en: 'Sheep', ur: 'بھیڑ / دنبہ', emoji: '🐑', breeds: ['Kajli', 'Lohi', 'Kachhi', 'Balochi Dumba'] },
  { key: 'cows', group: 'livestock', en: 'Cows', ur: 'گائے', emoji: '🐄', breeds: ['Sahiwal', 'Cholistani', 'Red Sindhi', 'Friesian Cross', 'Jersey Cross'] },
  { key: 'bulls', group: 'livestock', en: 'Bulls', ur: 'بیل', emoji: '🐂', breeds: ['Sahiwal', 'Cholistani', 'Dhanni', 'Bhagnari'] },
  { key: 'buffaloes', group: 'livestock', en: 'Buffaloes', ur: 'بھینسیں', emoji: '🐃', breeds: ['Nili-Ravi', 'Kundi', 'Azi Kheli'] },
];

// All Pakistani cities/towns with approximate coordinates (see pk_cities.js).
const { pkCities: cities, provinces } = require('./pk_cities');

const cityByName = new Map(cities.map((c) => [c.name.toLowerCase(), c]));

// Users may also type a town that is not in the list (letters, spaces, dots,
// hyphens, apostrophes, brackets; Urdu script allowed).
const CUSTOM_CITY = /^[\p{L}][\p{L}\p{M} .'()-]{1,49}$/u;
const isValidCity = (name) => {
  const n = String(name || '').trim();
  return cityByName.has(n.toLowerCase()) || CUSTOM_CITY.test(n);
};
/** Canonical spelling for listed cities ("lahore" -> "Lahore"); custom names trimmed. */
const canonicalCity = (name) => {
  const n = String(name || '').trim().replace(/\s+/g, ' ');
  return cityByName.get(n.toLowerCase())?.name || n;
};

// Protected / illegally traded wildlife. Needs legal review before launch.
const restrictedKeywords = [
  'falcon', 'baaz', 'baz', 'shikra', 'houbara', 'tilor', 'eagle', 'owl', 'ullu',
  'alexandrine', 'pahari tota', 'raw tota', 'kashmiri tota', 'peregrine', 'saker',
  'deer', 'hiran', 'turtle', 'kachua', 'tortoise', 'monkey', 'bandar', 'pangolin',
  'markhor', 'ibex', 'urial',
  'باز', 'شکرا', 'تلور', 'الو', 'ہرن', 'کچھوا', 'بندر', 'پہاڑی طوطا',
];

module.exports = { categories, cities, provinces, cityByName, isValidCity, canonicalCity, restrictedKeywords };
