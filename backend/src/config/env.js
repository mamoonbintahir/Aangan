require('dotenv').config({ quiet: true });

const bool = (v, d = false) => (v === undefined ? d : ['1', 'true', 'yes'].includes(String(v).toLowerCase()));
const list = (v) => (v ? v.split(',').map((s) => s.trim()).filter(Boolean) : []);

const env = {
  nodeEnv: process.env.NODE_ENV || 'development',
  port: Number(process.env.PORT || 4000),
  mongoUri:
    process.env.NODE_ENV === 'test'
      ? process.env.MONGODB_URI_TEST || 'mongodb://127.0.0.1:27017/aangan_test'
      : process.env.MONGODB_URI || 'mongodb://127.0.0.1:27017/aangan',
  corsOrigins: list(process.env.CORS_ORIGINS),

  // Auth
  // "firebase" verifies Firebase ID tokens (production).
  // "dev" accepts tokens of the form "dev:+923001234567" — never allowed in production.
  authMode: process.env.AUTH_MODE || (process.env.NODE_ENV === 'production' ? 'firebase' : 'dev'),
  firebaseServiceAccount: process.env.FIREBASE_SERVICE_ACCOUNT_BASE64 || '',
  adminJwtSecret: process.env.ADMIN_JWT_SECRET || 'dev-only-admin-secret-change-me',
  adminJwtTtl: process.env.ADMIN_JWT_TTL || '12h',

  // Storage
  cloudinaryUrl: process.env.CLOUDINARY_URL || '',
  uploadDir: process.env.UPLOAD_DIR || 'uploads',
  publicBaseUrl: process.env.PUBLIC_BASE_URL || '',

  // AI — provider "gemini" (free tier) or "openai"; auto-detected from keys.
  aiProvider: process.env.AI_PROVIDER || 'auto',
  geminiApiKey: process.env.GEMINI_API_KEY || '',
  geminiModel: process.env.GEMINI_MODEL || 'gemini-flash-latest',
  geminiBaseUrl: process.env.GEMINI_BASE_URL || 'https://generativelanguage.googleapis.com/v1beta',
  openaiApiKey: process.env.OPENAI_API_KEY || '',
  openaiBaseUrl: process.env.OPENAI_BASE_URL || 'https://api.openai.com/v1',
  openaiChatModel: process.env.OPENAI_CHAT_MODEL || 'gpt-4o-mini',
  openaiSttModel: process.env.OPENAI_STT_MODEL || 'gpt-4o-mini-transcribe',
  openaiTtsModel: process.env.OPENAI_TTS_MODEL || 'gpt-4o-mini-tts',
  openaiTtsVoice: process.env.OPENAI_TTS_VOICE || 'alloy',
  aiTimeoutMs: Number(process.env.AI_TIMEOUT_MS || 45000),

  // Weather (Open-Meteo needs no key)
  weatherBaseUrl: process.env.WEATHER_BASE_URL || 'https://api.open-meteo.com/v1/forecast',
  // Free AI sample pictures for the Space Planner (Pollinations). Key optional.
  imageGenUrl: process.env.IMAGE_GEN_URL || 'https://image.pollinations.ai',
  imageGenKeyedUrl: process.env.IMAGE_GEN_KEYED_URL || 'https://gen.pollinations.ai/image',
  pollinationsKey: process.env.POLLINATIONS_KEY || '',
  geocodingUrl: process.env.GEOCODING_URL || 'https://geocoding-api.open-meteo.com/v1/search',
  weatherFallbackUrl: process.env.WEATHER_FALLBACK_URL || 'https://api.met.no/weatherapi/locationforecast/2.0/compact',
  weatherCacheMinutes: Number(process.env.WEATHER_CACHE_MINUTES || 30),

  supportEmail: process.env.SUPPORT_EMAIL || 'support@aangan.app',

  // Secret header value for /internal/cron/* (set the same in cron-job.org)
  cronSecret: process.env.CRON_SECRET || '',
  // Reminders are scheduled on the phone; server push for reminders is optional.
  reminderPush: bool(process.env.REMINDER_PUSH, false),

  // Jobs
  enableJobs: bool(process.env.ENABLE_JOBS, process.env.NODE_ENV !== 'test'),

  // Rate limits (requests per window)
  rateLimitWindowMs: Number(process.env.RATE_LIMIT_WINDOW_MS || 60000),
  rateLimitMax: Number(process.env.RATE_LIMIT_MAX || 300),
  aiRateLimitMax: Number(process.env.AI_RATE_LIMIT_MAX || 20),
};

env.isProd = env.nodeEnv === 'production';
env.isTest = env.nodeEnv === 'test';

function validateEnv() {
  const problems = [];
  if (env.isProd) {
    if (env.authMode !== 'firebase') problems.push('AUTH_MODE must be "firebase" in production');
    if (!env.firebaseServiceAccount) problems.push('FIREBASE_SERVICE_ACCOUNT_BASE64 is required in production');
    if (!process.env.MONGODB_URI) problems.push('MONGODB_URI is required in production');
    if (!process.env.ADMIN_JWT_SECRET || env.adminJwtSecret.length < 32)
      problems.push('ADMIN_JWT_SECRET must be set (32+ chars) in production');
  }
  if (problems.length) {
    throw new Error(`Invalid configuration:\n - ${problems.join('\n - ')}`);
  }
}

module.exports = { env, validateEnv };
