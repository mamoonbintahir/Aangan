const { Category } = require('../models');
const Setting = require('../models/Setting');
const seed = require('../data/catalog');
const { reproduction } = require('../data/reproduction');

let cache = null;

/** Inserts seed categories and the restricted list on an empty database. */
async function ensureSeedData() {
  if ((await Category.estimatedDocumentCount()) === 0) {
    await Category.insertMany(seed.categories.map((c, i) => ({ ...c, order: i })), { ordered: false }).catch(() => {});
  }
  await Setting.updateOne(
    { key: 'restrictedKeywords' },
    { $setOnInsert: { value: seed.restrictedKeywords } },
    { upsert: true },
  );
}

async function getCatalog() {
  if (cache && Date.now() - cache.at < 60000) return cache.data;
  const categories = await Category.find({ active: true }).sort({ order: 1, en: 1 }).lean();
  const data = {
    categories: categories.map((c) => {
      const r = reproduction[c.key];
      const repro = r
        ? { kind: r.kind, days: r.days, min: r.min, max: r.max, young: r.young, breeds: r.breeds || {} }
        : c.reproDays
          ? { kind: c.group === 'birds' ? 'clutch' : 'birth', days: c.reproDays, min: c.reproDays, max: c.reproDays, young: [1, 1], breeds: {} }
          : null;
      return { key: c.key, group: c.group, en: c.en, ur: c.ur, emoji: c.emoji, breeds: c.breeds, repro };
    }),
    cities: seed.cities.map((c) => c.name),
  };
  cache = { at: Date.now(), data };
  return data;
}

const clearCatalogCache = () => {
  cache = null;
};

async function getCategory(key) {
  return Category.findOne({ key, active: true }).lean();
}

module.exports = { ensureSeedData, getCatalog, clearCatalogCache, getCategory };
