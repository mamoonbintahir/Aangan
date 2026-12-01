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
  const res = await fetch(url, { signal: AbortSignal.timeout(10000) });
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
  try {
    const data = await fetchOpenMeteo(city);
    await WeatherCache.updateOne({ city: city.name }, { data, fetchedAt: new Date() }, { upsert: true });
    return data;
  } catch (err) {
    logger.warn({ err: err.message, city: city.name }, 'Weather provider failed');
    if (cached) return { ...cached.data, stale: true };
    throw errors.unavailable('weather_unavailable', 'Weather is not available right now');
  }
}

module.exports = { getWeather, mapCode, tipFor };
