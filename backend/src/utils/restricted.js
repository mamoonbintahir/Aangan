const Setting = require('../models/Setting');
const { restrictedKeywords: seed } = require('../data/catalog');

const URDU_SEP = '[\\s،۔.,!?؟()]';
const escape = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

/** Whole-word match so "bowl" ≠ "owl" and "بازار" ≠ "باز". */
function matchesRestricted(text, keywords) {
  const t = String(text || '').toLowerCase();
  return keywords.some((k) => {
    const kw = k.toLowerCase();
    return /^[a-z ]+$/.test(kw)
      ? new RegExp(`\\b${escape(kw)}\\b`).test(t)
      : new RegExp(`(^|${URDU_SEP})${escape(kw)}($|${URDU_SEP})`).test(t);
  });
}

let cache = { at: 0, list: seed };

/** Admin-managed list (Settings "restrictedKeywords"), cached for 60 s. */
async function getRestrictedKeywords() {
  if (Date.now() - cache.at < 60000) return cache.list;
  const s = await Setting.findOne({ key: 'restrictedKeywords' }).lean();
  cache = { at: Date.now(), list: Array.isArray(s?.value) && s.value.length ? s.value : seed };
  return cache.list;
}

function clearRestrictedCache() {
  cache = { at: 0, list: seed };
}

async function isRestricted(text) {
  return matchesRestricted(text, await getRestrictedKeywords());
}

module.exports = { matchesRestricted, isRestricted, getRestrictedKeywords, clearRestrictedCache };
