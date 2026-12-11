const cron = require('node-cron');
const User = require('../models/User');
const { Reminder, Notification } = require('../models');
const { sendPush, getFirebase } = require('../integrations/firebase');
const { nextOccurrence } = require('../services/reminder.service');
const { logger } = require('../utils/logger');
const { env } = require('../config/env');

/**
 * Sends push notifications for due reminders. Each reminder is claimed
 * atomically (nextRunAt moved forward first) so that multiple server
 * instances never send the same reminder twice.
 */
async function dispatchDueReminders(now = new Date(), { push = sendPush } = {}) {
  let processed = 0;
  for (;;) {
    const r = await Reminder.findOneAndUpdate(
      { enabled: true, nextRunAt: { $ne: null, $lte: now } },
      { $set: { lastSentAt: now, nextRunAt: new Date(8640000000000000) } }, // temporary claim
      { new: true },
    );
    if (!r) break;
    processed++;
    const following = r.repeat === 'none' ? null : nextOccurrence(r, new Date(now.getTime() + 60000));
    await Reminder.updateOne({ _id: r._id }, { nextRunAt: following, ...(following ? {} : { enabled: false }) });

    const user = await User.findById(r.owner).select('+fcmTokens notificationPrefs language status');
    if (!user || user.status !== 'active' || user.notificationPrefs?.reminders === false) continue;
    const title = user.language === 'en' ? 'Aangan reminder' : 'آنگن یاددہانی';
    try {
      const { invalid } = await push(user.fcmTokens || [], { title, body: r.title, data: { type: 'reminder', reminderId: r.id } });
      if (invalid.length) await User.updateOne({ _id: user._id }, { $pull: { fcmTokens: { $in: invalid } } });
      await Notification.create({ user: user._id, type: 'reminder', title, body: r.title, data: { reminderId: r.id } });
    } catch (err) {
      logger.warn({ err: err.message }, 'Reminder push failed');
    }
  }
  return processed;
}

function startJobs() {
  if (!getFirebase()) logger.warn('Firebase not configured: reminder notifications will be logged but not delivered');
  if (env.reminderPush) {
    cron.schedule('* * * * *', () => {
      dispatchDueReminders().catch((err) => logger.error({ err: err.message }, 'Reminder job failed'));
    });
  }
  // 07:00 Pakistan time: opt-in weather alerts.
  cron.schedule('0 7 * * *', () => {
    require('./weatherAlerts').sendWeatherAlerts().catch((err) => logger.error({ err: err.message }, 'Weather alert job failed'));
  }, { timezone: 'Asia/Karachi' });
  logger.info('Background jobs started');
}

module.exports = { dispatchDueReminders, startJobs };
