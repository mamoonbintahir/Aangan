const User = require('../models/User');
const { Notification } = require('../models');
const { getWeather } = require('../integrations/weather');
const { sendPush } = require('../integrations/firebase');
const { logger } = require('../utils/logger');

const MESSAGES = {
  heat: {
    en: ['Hot days ahead', 'Keep shade, airflow and fresh water for your animals. Avoid handling them in the afternoon.'],
    ur: ['گرم دن آ رہے ہیں', 'جانوروں کے لیے سایہ، ہوا اور تازہ پانی رکھیں۔ دوپہر میں انہیں ہاتھ نہ لگائیں۔'],
  },
  rain: {
    en: ['Rain expected', 'Check roofs and drainage so shelters stay dry.'],
    ur: ['بارش متوقع ہے', 'چھت اور نکاسی چیک کریں تاکہ جگہ خشک رہے۔'],
  },
  cold: {
    en: ['Cold nights ahead', 'Block cold winds and keep bedding dry.'],
    ur: ['سرد راتیں آ رہی ہیں', 'ٹھنڈی ہوا روکیں اور بچھونا خشک رکھیں۔'],
  },
};

/**
 * Daily opt-in weather alert: only users who turned weather alerts on, only
 * when their city has a relevant heat / rain / cold tip, at most once a day.
 */
async function sendWeatherAlerts({ push = sendPush, now = new Date() } = {}) {
  const users = await User.find({ status: 'active', 'notificationPrefs.weather': true, city: { $exists: true } })
    .select('+fcmTokens city language')
    .lean();
  const byCity = new Map();
  for (const u of users) {
    if (!u.fcmTokens?.length) continue;
    if (!byCity.has(u.city)) byCity.set(u.city, []);
    byCity.get(u.city).push(u);
  }
  const since = new Date(now.getTime() - 20 * 3600000);
  let sent = 0;
  for (const [city, list] of byCity) {
    let weather;
    try {
      weather = await getWeather(city);
    } catch {
      continue;
    }
    if (!weather.tip) continue;
    for (const u of list) {
      const already = await Notification.exists({ user: u._id, type: 'weather', sentAt: { $gte: since } });
      if (already) continue;
      const [title, body] = MESSAGES[weather.tip][u.language === 'en' ? 'en' : 'ur'];
      try {
        const res = await push(u.fcmTokens, { title, body, data: { type: 'weather', tip: weather.tip } });
        if (res.invalid?.length) await User.updateOne({ _id: u._id }, { $pull: { fcmTokens: { $in: res.invalid } } });
        await Notification.create({ user: u._id, type: 'weather', title, body, data: { city, tip: weather.tip }, sentAt: now });
        sent++;
      } catch (err) {
        logger.warn({ err: err.message }, 'Weather alert push failed');
      }
    }
  }
  return sent;
}

module.exports = { sendWeatherAlerts };
