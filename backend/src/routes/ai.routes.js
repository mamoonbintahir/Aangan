const router = require('express').Router();
const multer = require('multer');
const { z } = require('zod');
const { Conversation, Animal } = require('../models');
const { requireUser } = require('../middleware/auth');
const { validate, validId, limits } = require('../middleware/common');
const { ok, created, ah, errors } = require('../utils/http');
const aiService = require('../services/ai.service');
const llm = require('../integrations/llm');
const { getAiConfig } = require('../services/aiConfig');
const { getWeather } = require('../integrations/weather');
const { getCategory } = require('../services/catalog.service');
const { logger } = require('../utils/logger');

function guessAudioMime(name = '') {
  const ext = name.split('.').pop().toLowerCase();
  return { wav: 'audio/wav', mp3: 'audio/mpeg', m4a: 'audio/mp4', aac: 'audio/aac', ogg: 'audio/ogg', webm: 'audio/webm', flac: 'audio/flac' }[ext] || 'audio/wav';
}

const audioUpload = multer({ storage: multer.memoryStorage(), limits: { fileSize: 10 * 1024 * 1024, files: 1 } });

router.use(requireUser);

const presentConv = (c, withMessages = true) => {
  const j = c.toJSON();
  j.animalId = c.animal ? String(c.animal) : null;
  delete j.animal;
  if (!withMessages) {
    const last = c.messages[c.messages.length - 1];
    j.preview = last ? last.text.slice(0, 120) : '';
    j.messageCount = c.messages.length;
    delete j.messages;
  }
  return j;
};

async function ownConv(req) {
  const c = await Conversation.findOne({ _id: req.params.id, owner: req.user._id });
  if (!c) throw errors.notFound('Conversation');
  return c;
}

router.get('/ai/status', ah(async (_req, res) => {
  const cfg = await getAiConfig();
  ok(res, {
    provider: llm.provider(),
    chat: cfg.enabled && llm.isAiConfigured(),
    // Server speech-to-text (fallback when the phone has no Urdu recogniser).
    voice: cfg.voiceEnabled && llm.isAiConfigured(),
    // Server text-to-speech (OpenAI only); the app otherwise uses the phone's voice.
    speech: cfg.voiceEnabled && llm.canSpeak(),
    vision: cfg.visionEnabled && llm.isAiConfigured(),
  });
}));

router.get('/ai/conversations', ah(async (req, res) => {
  const list = await Conversation.find({ owner: req.user._id, 'messages.0': { $exists: true } })
    .sort({ updatedAt: -1 }).limit(100);
  ok(res, list.map((c) => presentConv(c, false)));
}));

router.get('/ai/conversations/:id', validId(), ah(async (req, res) => ok(res, presentConv(await ownConv(req)))));

router.post('/ai/conversations', validate(z.object({ animalId: z.string().nullish() })), ah(async (req, res) => {
  let animal = null;
  if (req.body.animalId) {
    animal = await Animal.findOne({ _id: req.body.animalId, owner: req.user._id }).select('_id');
    if (!animal) throw errors.badRequest('unknown_animal', 'Animal not found');
  }
  const c = await Conversation.create({ owner: req.user._id, animal: animal?._id });
  created(res, presentConv(c));
}));

router.delete('/ai/conversations/:id', validId(), ah(async (req, res) => {
  await (await ownConv(req)).deleteOne();
  ok(res, { deleted: true });
}));

const messageBody = z.object({
  text: z.string().trim().min(1).max(2000),
  imageUrl: z.string().url().max(500).nullish(),
  viaVoice: z.boolean().default(false),
  lang: z.enum(['en', 'ur']).optional(),
});

/** Sends a question; returns the updated conversation with the AI reply. */
router.post('/ai/conversations/:id/messages', limits.ai, validId(), validate(messageBody), ah(async (req, res) => {
  const c = await ownConv(req);
  if (c.messages.length >= 200) throw errors.badRequest('conversation_full', 'Please start a new conversation');
  const lang = req.body.lang || req.user.language || 'ur';

  // Context — only what is relevant.
  let animalSummary = null;
  let categoryKey = null;
  if (c.animal) {
    const a = await Animal.findOne({ _id: c.animal, owner: req.user._id }).lean();
    if (a) {
      const cat = await getCategory(a.categoryKey);
      categoryKey = a.categoryKey;
      animalSummary = [`${a.quantity} × ${cat?.en || a.categoryKey}`, a.breed && `breed: ${a.breed}`, a.age && `age: ${a.age}`, a.name && `name: ${a.name}`]
        .filter(Boolean).join(', ');
    }
  }
  let weather = null;
  if (req.user.city && /heat|hot|cold|rain|weather|garmi|sardi|barish|mausam|گرمی|سردی|بارش|موسم|shade|shelter|سایہ/i.test(req.body.text)) {
    try {
      const w = await getWeather(req.user.city);
      weather = `${w.tempC}°C, humidity ${w.humidity}%, ${w.condition}, next days max ${w.days.slice(0, 3).map((d) => d.maxC).join('/')}°C`
        + (w.thiMaxToday ? `, livestock THI ${w.thiMaxToday} (${w.heatStress} heat stress)` : '')
        + `, season ${w.season}`;
    } catch {
      // optional
    }
  }

  const history = c.messages.map((m) => ({ role: m.role, text: m.text }));
  const reply = await aiService.answer({
    question: req.body.text,
    history,
    lang,
    imageUrl: req.body.imageUrl,
    city: req.user.city,
    weather,
    animal: animalSummary,
    categoryKey,
  });

  c.messages.push({ role: 'user', text: req.body.text, imageUrl: req.body.imageUrl || undefined, viaVoice: req.body.viaVoice });
  c.messages.push({ role: 'assistant', text: reply.text, urgent: reply.urgent });
  if (!c.title) c.title = aiService.titleFrom(req.body.text);
  await c.save();
  ok(res, { conversation: presentConv(c), source: reply.source });
}));

/** Urdu speech-to-text. multipart field "file" (m4a/aac/mp3/wav/webm/ogg). */
router.post('/ai/transcribe', limits.ai, audioUpload.single('file'), ah(async (req, res) => {
  if (!req.file) throw errors.badRequest('file_required', 'Attach audio in the "file" field');
  const cfg = await getAiConfig();
  if (!cfg.voiceEnabled || !llm.isAiConfigured()) throw errors.unavailable('voice_unavailable', 'Voice is not available right now');
  const lang = req.query.lang === 'en' ? 'en' : 'ur';
  try {
    const text = await llm.transcribe(req.file.buffer, {
      mimeType: req.file.mimetype && req.file.mimetype !== 'application/octet-stream' ? req.file.mimetype : guessAudioMime(req.file.originalname),
      filename: req.file.originalname || 'audio.m4a',
      lang,
    });
    if (!text) throw errors.badRequest('no_speech', 'No speech detected');
    ok(res, { text });
  } catch (err) {
    if (err.status === 400 && err.code === 'no_speech') throw err;
    logger.warn({ err: err.message }, 'Transcription failed');
    throw errors.unavailable('voice_unavailable', 'Could not understand the audio. Please try again or type.');
  }
}));

/** Text-to-speech. Returns audio/mpeg. */
router.post('/ai/speech', limits.ai, validate(z.object({ text: z.string().trim().min(1).max(4000), lang: z.enum(['en', 'ur']).optional() })), ah(async (req, res) => {
  const cfg = await getAiConfig();
  if (!cfg.voiceEnabled || !llm.canSpeak()) throw errors.unavailable('voice_unavailable', 'Voice is not available right now');
  try {
    const audio = await llm.speech(req.body.text, { lang: req.body.lang || req.user.language || 'ur' });
    res.set('Content-Type', 'audio/mpeg');
    res.set('Cache-Control', 'private, max-age=3600');
    res.send(audio);
  } catch (err) {
    logger.warn({ err: err.message }, 'TTS failed');
    throw errors.unavailable('voice_unavailable', 'Audio is not available right now');
  }
}));

/** AI listing assistant (uses only seller-provided facts). */
router.post('/ai/listing-assistant', limits.ai, validate(z.object({
  title: z.string().trim().max(70).default(''),
  categoryKey: z.string().trim().min(2).max(40),
  breed: z.string().trim().max(60).nullish(),
  age: z.string().trim().max(40).nullish(),
  quantity: z.coerce.number().int().min(1).max(10000).default(1),
  description: z.string().trim().max(1000).default(''),
  lang: z.enum(['en', 'ur']).optional(),
})), ah(async (req, res) => {
  const result = await aiService.improveListing({ ...req.body, lang: req.body.lang || req.user.language || 'ur' });
  ok(res, result);
}));

module.exports = router;
