const { setup, teardown, api, auth, makeUser, mockFetch } = require('./helpers');
const { cities, isValidCity, canonicalCity, provinces } = require('../src/data/catalog');

beforeAll(() => setup('cities'));
afterAll(teardown);

const openMeteo = {
  current: { temperature_2m: 30, relative_humidity_2m: 40, weather_code: 0 },
  daily: {
    time: ['2026-06-01', '2026-06-02', '2026-06-03', '2026-06-04', '2026-06-05', '2026-06-06', '2026-06-07'],
    weather_code: [0, 0, 0, 0, 0, 0, 0],
    temperature_2m_max: [36, 36, 36, 36, 36, 36, 36],
    temperature_2m_min: [24, 24, 24, 24, 24, 24, 24],
    precipitation_probability_max: [0, 0, 0, 0, 0, 0, 0],
    relative_humidity_2m_mean: [40, 40, 40, 40, 40, 40, 40],
  },
};

describe('Pakistan cities', () => {
  test('covers every province and region with hundreds of towns', () => {
    expect(cities.length).toBeGreaterThan(350);
    for (const code of Object.keys(provinces)) {
      expect(cities.some((c) => c.province === code)).toBe(true);
    }
    for (const n of ['Mithi', 'Chitral', 'Turbat', 'Khaplu', 'Kotli', 'Burewala', 'Hub', 'Parachinar']) {
      expect(cities.map((c) => c.name)).toContain(n);
    }
  });

  test('accepts listed and typed towns, rejects junk, canonicalises case', () => {
    expect(isValidCity('lahore')).toBe(true);
    expect(isValidCity('Chak 89 GB')).toBe(false); // digits not allowed
    expect(isValidCity('Pir Jo Goth')).toBe(true);
    expect(isValidCity('<b>x</b>')).toBe(false);
    expect(canonicalCity('  dera  ghazi khan ')).toBe('Dera Ghazi Khan');
  });

  test('profile accepts a town not in the list; weather geocodes it', async () => {
    await makeUser('03004445566');
    const res = await api().patch('/api/v1/me').set(auth('03004445566')).send({ city: 'Pir Jo Goth' }).expect(200);
    expect(res.body.data.city).toBe('Pir Jo Goth');

    const calls = [];
    const restore = mockFetch((url) => {
      calls.push(url);
      if (url.includes('geocoding')) return { json: { results: [{ name: 'Pir Jo Goth', latitude: 27.59, longitude: 68.62, country_code: 'PK' }] } };
      if (url.includes('open-meteo')) return { json: openMeteo };
      return { status: 404 };
    });
    const w = await api().get('/api/v1/weather').set(auth('03004445566')).expect(200);
    expect(w.body.data.city).toBe('Pir Jo Goth');
    expect(calls.some((u) => u.includes('geocoding') && u.includes('countryCode=PK'))).toBe(true);
    expect(calls.some((u) => u.includes('latitude=27.59'))).toBe(true);
    restore();
  });

  test('unknown town returns a clear error', async () => {
    const restore = mockFetch((url) => (url.includes('geocoding') ? { json: { results: [] } } : { status: 404 }));
    const res = await api().get('/api/v1/weather').query({ city: 'Nowhereabad' }).set(auth('03004445566')).expect(400);
    expect(res.body.error.code).toBe('unknown_city');
    restore();
  });

  test('catalog API returns the full list with provinces', async () => {
    const res = await api().get('/api/v1/catalog').expect(200);
    expect(res.body.data.cityList.length).toBe(cities.length);
    expect(res.body.data.provinces.SD.en).toBe('Sindh');
  });
});
