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

/** Most relevant animal-care tip for the next 3 days (mirrors the app). */
function tipFor(info) {
  const next = info.days.slice(0, 3);
  if (info.tempC >= 38 || next.some((d) => d.maxC >= 38)) return 'heat';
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
    const sym = t.data?.next_6_hours?.summary?.symbol_code || t.data?.next_1_hours?.summary?.symbol_code;
    if (typeof temp !== 'number') continue;
    const d = byDay.get(date) || { temps: [], symbols: [] };
    d.temps.push(temp);
    if (sym) d.symbols.push(sym);
    byDay.set(date, d);
  }
  const days = [...byDay.entries()].slice(0, 7).map(([date, d]) => {
    const minC = Math.round(Math.min(...d.temps));
    const worst = d.symbols.find((s) => /thunder|rain|snow|sleet/.test(s)) || d.symbols[Math.floor(d.symbols.length / 2)] || '';
    return { date, minC, maxC: Math.round(Math.max(...d.temps)), condition: mapMetSymbol(worst, minC) };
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
    daily: 'weather_code,temperature_2m_max,temperature_2m_min',
    timezone: 'Asia/Karachi',
    forecast_days: '7',
  }).toString();
  const res = await fetch(url, { headers: { 'User-Agent': UA }, signal: AbortSignal.timeout(10000) });
  if (!res.ok) throw new Error(`weather_http_${res.status}`);
  const j = await res.json();
  const days = j.daily.time.map((date, i) => {
    const minC = Math.round(j.daily.temperature_2m_min[i]);
    return {
      date,
      minC,
      maxC: Math.round(j.daily.temperature_2m_max[i]),
      condition: mapCode(j.daily.weather_code[i], minC),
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

/** Cached weather for a supported city. Serves stale cache if the provider is down. */
async function getWeather(cityName) {
  const city = cityByName.get(String(cityName || '').toLowerCase());
  if (!city) throw errors.badRequest('unknown_city', 'City is not supported');
  const cached = await WeatherCache.findOne({ city: city.name }).lean();
  const fresh = cached && Date.now() - new Date(cached.fetchedAt).getTime() < env.weatherCacheMinutes * 60000;
  if (fresh) return cached.data;
  for (const provider of [fetchOpenMeteo, fetchMetNo]) {
    try {
      const data = await provider(city);
      await WeatherCache.updateOne({ city: city.name }, { data, fetchedAt: new Date() }, { upsert: true });
      return data;
    } catch (err) {
      logger.warn({ err: err.message, city: city.name, provider: provider.name }, 'Weather provider failed');
    }
  }
  if (cached) return { ...cached.data, stale: true };
  throw errors.unavailable('weather_unavailable', 'Weather is not available right now');
}

module.exports = { getWeather, mapCode, mapMetSymbol, tipFor };
