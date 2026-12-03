// Pure logic tests (no database).
process.env.NODE_ENV = 'test';
const { normalizePkPhone } = require('../src/utils/phone');
const { matchesRestricted } = require('../src/utils/restricted');
const { restrictedKeywords } = require('../src/data/catalog');
const { nextOccurrence } = require('../src/services/reminder.service');
const { mapCode, tipFor } = require('../src/integrations/weather');
const { sanitizeAiPlan, rulePlan } = require('../src/services/planner.service');
const { looksUrgent, fallbackAnswer, titleFrom, systemPrompt } = require('../src/services/ai.service');

describe('phone normalisation', () => {
  test.each(['03001234567', '3001234567', '+923001234567', '00923001234567', '923001234567', '0300-123 4567'])('%s', (p) => {
    expect(normalizePkPhone(p)).toBe('+923001234567');
  });
  test.each(['', '0300123', '04212345678', '+14155550123', 'abc'])('rejects %s', (p) => {
    expect(normalizePkPhone(p)).toBeNull();
  });
});

describe('restricted species matcher', () => {
  const m = (t) => matchesRestricted(t, restrictedKeywords);
  test('flags protected wildlife', () => {
    expect(m('Peregrine falcon chicks')).toBe(true);
    expect(m('pahari tota pair')).toBe(true);
    expect(m('خوبصورت باز برائے فروخت')).toBe(true);
  });
  test('no false positives on substrings', () => {
    expect(m('Goat with feed bowl')).toBe(false);
    expect(m('Bazaar rate Aseel')).toBe(false);
    expect(m('بازار سے لیا گیا بکرا')).toBe(false);
    expect(m('Teddy goat pair')).toBe(false);
  });
});

describe('reminder recurrence', () => {
  const now = new Date('2026-03-10T10:00:00Z');
  test('future one-off stays', () => {
    expect(nextOccurrence({ at: '2026-03-11T09:00:00Z', repeat: 'none' }, now).toISOString()).toBe('2026-03-11T09:00:00.000Z');
  });
  test('past one-off is done', () => {
    expect(nextOccurrence({ at: '2026-03-01T09:00:00Z', repeat: 'none' }, now)).toBeNull();
  });
  test('daily rolls forward', () => {
    expect(nextOccurrence({ at: '2026-03-01T09:00:00Z', repeat: 'daily' }, now).toISOString()).toBe('2026-03-11T09:00:00.000Z');
  });
  test('weekly rolls forward', () => {
    expect(nextOccurrence({ at: '2026-03-02T09:00:00Z', repeat: 'weekly' }, now).toISOString()).toBe('2026-03-16T09:00:00.000Z');
  });
  test('monthly keeps day and clamps short months', () => {
    expect(nextOccurrence({ at: '2026-01-31T09:00:00Z', repeat: 'monthly' }, new Date('2026-02-01T00:00:00Z')).toISOString())
      .toBe('2026-02-28T09:00:00.000Z');
  });
});

describe('weather', () => {
  test('code mapping', () => {
    expect(mapCode(0, 20)).toBe('sunny');
    expect(mapCode(3)).toBe('cloudy');
    expect(mapCode(63)).toBe('rain');
    expect(mapCode(95)).toBe('storm');
    expect(mapCode(45)).toBe('fog');
  });
  const info = (max, min, cond) => ({ tempC: max - 2, condition: cond, days: [0, 1, 2].map(() => ({ maxC: max, minC: min, condition: cond })) });
  test('tips', () => {
    expect(tipFor(info(41, 28, 'sunny'))).toBe('heat');
    expect(tipFor(info(30, 20, 'rain'))).toBe('rain');
    expect(tipFor(info(12, 2, 'cold'))).toBe('cold');
    expect(tipFor(info(30, 20, 'sunny'))).toBeNull();
  });
});

describe('planner', () => {
  test('rejects unusable AI output', () => {
    expect(sanitizeAiPlan(null, 'birds')).toBeNull();
    expect(sanitizeAiPlan({ zones: [] }, 'birds')).toBeNull();
  });
  test('normalises zones and drops unknown keys', () => {
    const p = sanitizeAiPlan({
      zones: [{ key: 'zone_shelter', share: 2 }, { key: 'zone_open', share: 2 }, { key: 'hacker', share: 5 }],
      ventilation: ['a'], shade: ['b'], weather: [], welfare: ['c'], improvements: [],
    }, 'livestock');
    expect(p.zones).toEqual([{ key: 'zone_shelter', share: 0.5 }, { key: 'zone_open', share: 0.5 }]);
  });
  test('rule plan never states a capacity number', () => {
    const p = rulePlan({ lengthFt: 10, widthFt: 8, indoor: false, city: 'Multan' }, { lang: 'en', group: 'livestock', tip: 'heat' });
    const all = [...p.ventilation, ...p.shade, ...p.weather, ...p.welfare, ...p.improvements].join(' ');
    expect(all).not.toMatch(/\b\d+\s*(animals|goats|birds)\b/i);
    expect(all).toMatch(/does not estimate/);
    expect(p.weather.join(' ')).toMatch(/Multan/);
  });
});

describe('AI safety helpers', () => {
  test('urgent detection (EN, Roman Urdu, Urdu)', () => {
    expect(looksUrgent('my goat is bleeding')).toBe(true);
    expect(looksUrgent('bakri ko saans nahi aa rahi')).toBe(true);
    expect(looksUrgent('طوطے کے منہ سے خون')).toBe(true);
    expect(looksUrgent('what to feed lovebirds')).toBe(false);
  });
  test('fallback for urgent question recommends a vet and no medicine', () => {
    const t = fallbackAnswer('goat is bleeding', 'en', { urgent: true });
    expect(t).toMatch(/veterinarian/);
    expect(t).toMatch(/do not give any medicine/i);
  });
  test('system prompt contains the safety rules and language', () => {
    const s = systemPrompt('ur', { city: 'Lahore' });
    expect(s).toMatch(/Never prescribe/);
    expect(s).toMatch(/Urdu script/);
    expect(s).toMatch(/Lahore/);
  });
  test('titles are trimmed', () => {
    expect(titleFrom('a'.repeat(100)).length).toBeLessThanOrEqual(49);
  });
});
