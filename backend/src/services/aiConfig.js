const Setting = require('../models/Setting');

const DEFAULTS = {
  enabled: true,
  model: '', // empty = OPENAI_CHAT_MODEL
  temperature: 0.4,
  maxHistory: 10, // previous messages sent as context
  extraInstructions: '',
  voiceEnabled: true,
  visionEnabled: true,
};

let cache = { at: 0, value: DEFAULTS };

async function getAiConfig() {
  if (Date.now() - cache.at < 30000) return cache.value;
  const s = await Setting.findOne({ key: 'aiConfig' }).lean();
  cache = { at: Date.now(), value: { ...DEFAULTS, ...(s?.value || {}) } };
  return cache.value;
}

async function setAiConfig(patch) {
  const value = { ...(await getAiConfig()), ...patch };
  await Setting.updateOne({ key: 'aiConfig' }, { value }, { upsert: true });
  cache = { at: Date.now(), value };
  return value;
}

module.exports = { getAiConfig, setAiConfig, AI_DEFAULTS: DEFAULTS };
