// Provider switch. Default: Gemini (free tier) when GEMINI_API_KEY is set,
// otherwise OpenAI when OPENAI_API_KEY is set. Force with AI_PROVIDER.
const { env } = require('../config/env');
const openai = require('./openai');
const gemini = require('./gemini');

function provider() {
  if (env.aiProvider === 'openai') return openai.isAiConfigured() ? 'openai' : null;
  if (env.aiProvider === 'gemini') return gemini.isGeminiConfigured() ? 'gemini' : null;
  if (gemini.isGeminiConfigured()) return 'gemini';
  if (openai.isAiConfigured()) return 'openai';
  return null;
}

const isAiConfigured = () => provider() !== null;

function chat(messages, opts) {
  const p = provider();
  if (p === 'gemini') return gemini.chat(messages, opts);
  if (p === 'openai') return openai.chat(messages, opts);
  return Promise.reject(new Error('ai_not_configured'));
}

function transcribe(buffer, opts) {
  const p = provider();
  if (p === 'gemini') return gemini.transcribe(buffer, opts);
  if (p === 'openai') return openai.transcribe(buffer, opts);
  return Promise.reject(new Error('ai_not_configured'));
}

/** Server text-to-speech is only offered with OpenAI; the app uses the phone's free voice otherwise. */
const canSpeak = () => provider() === 'openai';
const speech = (text, opts) => (canSpeak() ? openai.speech(text, opts) : Promise.reject(new Error('tts_not_available')));

module.exports = { provider, isAiConfigured, chat, transcribe, speech, canSpeak };
