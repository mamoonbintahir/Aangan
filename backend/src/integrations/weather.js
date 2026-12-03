const { env } = require('../config/env');
const { cityByName } = require('../data/catalog');
const { WeatherCache } = require('../models');
const { errors } = require('../utils/http');
const { logger } = require('../utils/logger');

/** WMO weather code → app condition. */
function mapCode(code, minC) {
  if (code === 0 || code === 1) return minC !== undefined && minC <= 3 ? 'cold' : 'sunny';
  if (code === 2) return 'partlyCloudy';
  if (code === 3) return 'cloudy';
  if (code === 45 || code === 48) return 'fog';
  if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return 'rain';
  if ((code >= 71 && code <= 77) || code === 85 || code === 86) return 'cold';
  if (code >= 95) return 'storm';
  return 'partlyCloudy';
}

/** Pakistan seasons by month (plains). */
function seasonFor(date = new Date()) {
  const m = new Date(date).getUTCMonth() + 1;
  if (m >= 4 && m <= 6) return 'summer';
  if (m >= 7 && m <= 9) return 'monsoon';
  if (m >= 10 && m <= 11) return 'autumn';
  return 'winter';
}

/**
 * Temperature-Humidity Index (NRC 1971), the standard livestock heat-stress
 * measure: THI = (1.8T+32) − (0.55 − 0.0055·RH)(1.8T − 26).
 */
function thi(tempC, rh) {
  if (typeof tempC !== 'number' || typeof rh !== 'number') return null;
  return Math.round(((1.8 * tempC + 32) - (0.55 - 0.0055 * rh) * (1.8 * tempC - 26)) * 10) / 10;
}

/** Cattle/buffalo thresholds; goats and sheep tolerate slightly more. */
function heatStress(value) {
  if (value === null || value === undefined) return null;
  if (value < 72) return 'none';
  if (value < 79) return 'mild';
  if (value < 89) return 'moderate';
  if (value < 99) return 'severe';
  return 'danger';
}

/** Comfort for small cage birds and poultry from the day's range. */
function birdStatus(maxC, minC) {
  if (maxC >= 40) return 'danger';
  if (maxC >= 35) return 'hot';
  if (minC <= 8) return 'cold';
  return 'comfortable';
}

/** Adds season, THI and comfort fields (also upgrades older cached data). */
function enrich(info, now = new Date()) {
  const days = (info.days || []).map((d) => {
    const rh = typeof d.rhMean === 'number' ? d.rhMean : info.humidity;
    return { ...d, rhMean: rh, thiMax: thi(d.maxC, rh) };
  });
  const out = { ...info, days };
  out.season = seasonFor(now);
  out.thi = thi(info.tempC, info.humidity);
  const todayThi = Math.max(out.thi ?? 0, days[0]?.thiMax ?? 0);
  out.thiMaxToday = todayThi || null;
  out.heatStress = heatStress(out.thiMaxToday);
  out.birdStatus = days[0] ? birdStatus(days[0].maxC, days[0].minC) : null;
  out.tip = tipFor(out);
  return out;
}

/** Most relevant animal-care tip for the next 3 days (mirrors the app). */
function tipFor(info) {
  const next = info.days.slice(0, 3);
  if (info.tempC >= 38 || next.some((d) => d.maxC >= 38 || (d.thiMax ?? 0) >= 79)) return 'heat';
  if (['rain', 'storm'].includes(info.condition) || next.some((d) => ['rain', 'storm'].includes(d.condition))) return 'rain';
  if (next.some((d) => d.minC <= 5)) return 'cold';
  return null;
}

const UA = `Aangan/1.0 (${env.supportEmail})`;

/** MET Norway symbol code → app condition. */
function mapMetSymbol(code = '', minC) {
  if (code.includes('thunder')) return 'storm';
  if (code.includes('snow') || code.includes('sleet')) return 'cold';
  if (code.includes('rain')) return 'rain';
  if (code.includes('fog')) return 'fog';
  if (code.startsWith('cloudy')) return 'cloudy';
  if (code.startsWith('partlycloudy') || code.startsWith('fair')) return 'partlyCloudy';
  if (code.startsWith('clearsky')) return minC !== undefined && minC <= 3 ? 'cold' : 'sunny';
  return 'partlyCloudy';
}

/** Fallback provider: MET Norway (free, no key, requires a User-Agent). */
async function fetchMetNo(city) {
  const url = `${env.weatherFallbackUrl}?lat=${city.lat}&lon=${city.lon}`;
  const res = await fetch(url, { headers: { 'User-Agent': UA }, signal: AbortSignal.timeout(10000) });
  if (!res.ok) throw new Error(`metno_http_${res.status}`);
  const j = await res.json();
  const series = j.properties?.timeseries || [];
  if (!series.length) throw new Error('metno_empty');
  // Group by Pakistan local date (UTC+5).
  const byDay = new Map();
  for (const t of series) {
    const date = new Date(new Date(t.time).getTime() + 5 * 3600000).toISOString().slice(0, 10);
    const temp = t.data?.instant?.details?.air_temperature;
    const rh = t.data?.instant?.details?.relative_humidity;
    const sym = t.data?.next_6_hours?.summary?.symbol_code || t.data?.next_1_hours?.summary?.symbol_code;
    if (typeof temp !== 'number') continue;
    const d = byDay.get(date) || { temps: [], symbols: [], rhs: [] };
    d.temps.push(temp);
    if (typeof rh === 'number') d.rhs.push(rh);
    if (sym) d.symbols.push(sym);
    byDay.set(date, d);
  }
  const days = [...byDay.entries()].slice(0, 7).map(([date, d]) => {
    const minC = Math.round(Math.min(...d.temps));
    const worst = d.symbols.find((s) => /thunder|rain|snow|sleet/.test(s)) || d.symbols[Math.floor(d.symbols.length / 2)] || '';
    const rhMean = d.rhs.length ? Math.round(d.rhs.reduce((a, b) => a + b, 0) / d.rhs.length) : undefined;
    return { date, minC, maxC: Math.round(Math.max(...d.temps)), condition: mapMetSymbol(worst, minC), ...(rhMean !== undefined ? { rhMean } : {}) };
  });
  const now = series[0].data;
  const info = {
    city: city.name,
    tempC: Math.round(now.instant.details.air_temperature),
    humidity: Math.round(now.instant.details.relative_humidity ?? 0),
    condition: mapMetSymbol(now.next_1_hours?.summary?.symbol_code || now.next_6_hours?.summary?.symbol_code, days[0]?.minC),
    days,
    updatedAt: new Date().toISOString(),
    source: 'met.no',
  };
  info.tip = tipFor(info);
  return info;
}

async function fetchOpenMeteo(city) {
  const url = new URL(env.weatherBaseUrl);
  url.search = new URLSearchParams({
    latitude: city.lat,
    longitude: city.lon,
    current: 'temperature_2m,relative_humidity_2m,weather_code',
    daily: 'weather_code,temperature_2m_max,temperature_2m_min,relative_humidity_2m_mean',
    timezone: 'Asia/Karachi',
    forecast_days: '7',
  }).toString();
  const res = await fetch(url, { headers: { 'User-Agent': UA }, signal: AbortSignal.timeout(10000) });
  if (!res.ok) throw new Error(`weather_http_${res.status}`);
  const j = await res.json();
  const days = j.daily.time.map((date, i) => {
    const minC = Math.round(j.daily.temperature_2m_min[i]);
    const rh = j.daily.relative_humidity_2m_mean?.[i];
    return {
      date,
      minC,
      maxC: Math.round(j.daily.temperature_2m_max[i]),
      condition: mapCode(j.daily.weather_code[i], minC),
      ...(typeof rh === 'number' ? { rhMean: Math.round(rh) } : {}),
    };
  });
  const info = {
    city: city.name,
    tempC: Math.round(j.current.temperature_2m),
    humidity: Math.round(j.current.relative_humidity_2m),
    condition: mapCode(j.current.weather_code, days[0]?.minC),
    days,
    updatedAt: new Date().toISOString(),
    source: 'open-meteo',
  };
  info.tip = tipFor(info);
  return info;
}

const geoMemo = new Map();

/**
 * Coordinates for a city: from the built-in list, else Open-Meteo geocoding
 * (free, no key) limited to Pakistan, cached in memory and in MongoDB.
 */
async function resolveCity(cityName) {
  const name = String(cityName || '').trim();
  const listed = cityByName.get(name.toLowerCase());
  if (listed) return listed;
  if (name.length < 2) throw errors.badRequest('unknown_city', 'City is not supported');
  const key = `geo:${name.toLowerCase()}`;
  if (geoMemo.has(key)) return geoMemo.get(key);
  const cached = await WeatherCache.findOne({ city: key }).lean();
  if (cached?.data?.lat != null) {
    geoMemo.set(key, cached.data);
    return cached.data;
  }
  let hit = null;
  try {
    const url = `${env.geocodingUrl}?name=${encodeURIComponent(name)}&count=5&language=en&format=json&countryCode=PK`;
    const res = await fetch(url, { headers: { 'User-Agent': UA }, signal: AbortSignal.timeout(8000) });
    if (res.ok) {
      const j = await res.json();
      hit = (j.results || []).find((r) => r.country_code === 'PK') || null;
    }
  } catch (err) {
    logger.warn({ err: err.message, city: name }, 'Geocoding failed');
    throw errors.unavailable('weather_unavailable', 'Weather is not available right now');
  }
  if (!hit) throw errors.badRequest('unknown_city', 'We could not find this city');
  const city = { name, lat: Number(hit.latitude), lon: Number(hit.longitude) };
  geoMemo.set(key, city);
  await WeatherCache.updateOne({ city: key }, { data: city, fetchedAt: new Date() }, { upsert: true });
  return city;
}

/** Cached weather for a city. Serves stale cache if the provider is down. */
async function getWeather(cityName) {
  const city = await resolveCity(cityName);
  const cached = await WeatherCache.findOne({ city: city.name }).lean();
  const fresh = cached && Date.now() - new Date(cached.fetchedAt).getTime() < env.weatherCacheMinutes * 60000;
  if (fresh) return enrich(cached.data);
  for (const provider of [fetchOpenMeteo, fetchMetNo]) {
    try {
      const data = enrich(await provider(city));
      await WeatherCache.updateOne({ city: city.name }, { data, fetchedAt: new Date() }, { upsert: true });
      return data;
    } catch (err) {
      logger.warn({ err: err.message, city: city.name, provider: provider.name }, 'Weather provider failed');
    }
  }
  if (cached) return { ...enrich(cached.data), stale: true };
  throw errors.unavailable('weather_unavailable', 'Weather is not available right now');
}

module.exports = { getWeather, resolveCity, mapCode, mapMetSymbol, tipFor, thi, heatStress, birdStatus, seasonFor, enrich };
