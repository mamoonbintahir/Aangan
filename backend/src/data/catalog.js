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

// Approximate city-centre coordinates, used for weather lookups.
const cities = [
  ['Karachi', 24.86, 67.01], ['Lahore', 31.55, 74.34], ['Islamabad', 33.68, 73.05],
  ['Rawalpindi', 33.6, 73.04], ['Faisalabad', 31.42, 73.08], ['Multan', 30.2, 71.47],
  ['Peshawar', 34.01, 71.58], ['Quetta', 30.18, 66.99], ['Hyderabad', 25.39, 68.37],
  ['Gujranwala', 32.16, 74.19], ['Sialkot', 32.49, 74.53], ['Bahawalpur', 29.4, 71.68],
  ['Sargodha', 32.08, 72.67], ['Sukkur', 27.7, 68.86], ['Larkana', 27.56, 68.21],
  ['Abbottabad', 34.15, 73.21], ['Mardan', 34.2, 72.04], ['Sahiwal', 30.66, 73.11],
  ['Okara', 30.81, 73.45], ['Jhang', 31.27, 72.32], ['Dera Ghazi Khan', 30.05, 70.64],
  ['Rahim Yar Khan', 28.42, 70.3], ['Gujrat', 32.57, 74.08], ['Sheikhupura', 31.71, 73.98],
  ['Kasur', 31.12, 74.45], ['Chiniot', 31.72, 72.98], ['Jacobabad', 28.28, 68.44],
  ['Nawabshah', 26.24, 68.41], ['Dera Ismail Khan', 31.83, 70.9], ['Kohat', 33.58, 71.44],
  ['Bannu', 32.99, 70.6], ['Swat', 34.77, 72.36], ['Murree', 33.91, 73.39],
  ['Muzaffarabad', 34.37, 73.47], ['Mirpur', 33.15, 73.75], ['Gilgit', 35.92, 74.31],
  ['Skardu', 35.3, 75.63], ['Turbat', 26.0, 63.05], ['Gwadar', 25.12, 62.32],
  ['Khuzdar', 27.81, 66.61],
].map(([name, lat, lon]) => ({ name, lat, lon }));

const cityByName = new Map(cities.map((c) => [c.name.toLowerCase(), c]));

// Protected / illegally traded wildlife. Needs legal review before launch.
const restrictedKeywords = [
  'falcon', 'baaz', 'baz', 'shikra', 'houbara', 'tilor', 'eagle', 'owl', 'ullu',
  'alexandrine', 'pahari tota', 'raw tota', 'kashmiri tota', 'peregrine', 'saker',
  'deer', 'hiran', 'turtle', 'kachua', 'tortoise', 'monkey', 'bandar', 'pangolin',
  'markhor', 'ibex', 'urial',
  'باز', 'شکرا', 'تلور', 'الو', 'ہرن', 'کچھوا', 'بندر', 'پہاڑی طوطا',
];

module.exports = { categories, cities, cityByName, restrictedKeywords };
