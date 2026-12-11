// Typical reproduction figures used to estimate due/hatch dates and to show
// what is normal. Values are widely used husbandry averages; individual
// animals vary — the app always labels them as estimates.
//
// livestock: days = gestation (mating/insemination → birth)
// birds:     days = incubation (start of incubation, usually 2nd egg → hatch)
// young:     typical young per birth / eggs per clutch [min, max]

const reproduction = {
  goats: { kind: 'birth', days: 150, min: 145, max: 155, young: [1, 3] },
  sheep: { kind: 'birth', days: 147, min: 144, max: 152, young: [1, 2] },
  cows: { kind: 'birth', days: 283, min: 279, max: 290, young: [1, 1] },
  buffaloes: { kind: 'birth', days: 310, min: 300, max: 320, young: [1, 1] },

  parrots: {
    kind: 'clutch', days: 21, min: 18, max: 27, young: [3, 6],
    breeds: {
      Cockatiel: { days: 19, min: 18, max: 21, young: [4, 6] },
      'Lutino Cockatiel': { days: 19, min: 18, max: 21, young: [4, 6] },
      Budgerigar: { days: 18, min: 17, max: 20, young: [4, 8] },
      'Sun Conure': { days: 24, min: 23, max: 27, young: [3, 5] },
      'Green-cheeked Conure': { days: 23, min: 22, max: 25, young: [4, 6] },
    },
  },
  lovebirds: { kind: 'clutch', days: 23, min: 22, max: 25, young: [4, 6] },
  finches: {
    kind: 'clutch', days: 14, min: 12, max: 16, young: [4, 6],
    breeds: {
      'Zebra Finch': { days: 14, min: 12, max: 16, young: [4, 6] },
      'Gouldian Finch': { days: 15, min: 14, max: 16, young: [4, 6] },
      'Society Finch': { days: 15, min: 14, max: 16, young: [4, 6] },
      'Java Sparrow': { days: 14, min: 13, max: 15, young: [3, 6] },
    },
  },
  pigeons: { kind: 'clutch', days: 18, min: 17, max: 19, young: [2, 2] },
  doves: {
    kind: 'clutch', days: 14, min: 13, max: 15, young: [2, 2],
    breeds: { 'Diamond Dove': { days: 13, min: 13, max: 14, young: [2, 2] } },
  },
  poultry: { kind: 'clutch', days: 21, min: 20, max: 22, young: [8, 15] },
};

/** Figures for a category/breed, or null when unknown (e.g. males, new categories). */
function reproFor(categoryKey, breed, override) {
  const base = reproduction[categoryKey];
  if (!base && override?.days) {
    return { kind: override.kind || 'birth', days: override.days, min: override.days, max: override.days, young: [1, 1] };
  }
  if (!base) return null;
  const b = breed && base.breeds ? base.breeds[breed] : null;
  const { breeds: _ignored, ...rest } = base;
  return { ...rest, ...(b || {}) };
}

const addDays = (date, days) => new Date(new Date(date).getTime() + days * 86400000);

module.exports = { reproduction, reproFor, addDays };
