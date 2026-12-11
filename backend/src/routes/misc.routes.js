// Catalog, weather, uploads, planner.
const router = require('express').Router();
const multer = require('multer');
const { z } = require('zod');
const { SavedDesign } = require('../models');
const { requireUser } = require('../middleware/auth');
const { validate, validId, limits } = require('../middleware/common');
const { ok, created, ah, errors } = require('../utils/http');
const { isValidCity, canonicalCity } = require('../data/catalog');
const { getCatalog, getCategory } = require('../services/catalog.service');
const { getWeather } = require('../integrations/weather');
const { storeImage } = require('../integrations/storage');
const { generatePlan } = require('../services/planner.service');
const { logger } = require('../utils/logger');
const { env } = require('../config/env');

const imageUpload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 8 * 1024 * 1024, files: 1 },
});

// Public: AI sample picture for a planner layout option. Uses Pollinations
// (free). With POLLINATIONS_KEY set (free registration) the image is fetched
// server-side without watermark/strict rate limit; otherwise the app is
// redirected to the keyless endpoint. Prompts are layout descriptions only.
const imageQuery = z.object({
  prompt: z.string().trim().min(10).max(500),
  seed: z.coerce.number().int().min(0).max(1e9).default(1),
  w: z.coerce.number().int().min(256).max(1024).default(768),
  h: z.coerce.number().int().min(256).max(1024).default(512),
});
router.get('/planner/image', limits.ai, ah(async (req, res) => {
  const q = imageQuery.safeParse(req.query);
  if (!q.success) throw errors.badRequest('validation_error', 'Invalid image request');
  const { prompt, seed, w, h } = q.data;
  const enc = encodeURIComponent(prompt);
  const params = `width=${w}&height=${h}&seed=${seed}&nologo=true&model=flux`;
  if (!env.pollinationsKey) {
    res.set('Cache-Control', 'public, max-age=86400');
    return res.redirect(302, `${env.imageGenUrl}/prompt/${enc}?${params}`);
  }
  try {
    const r = await fetch(`${env.imageGenKeyedUrl}/${enc}?${params}`, {
      headers: { Authorization: `Bearer ${env.pollinationsKey}` },
      signal: AbortSignal.timeout(60000),
    });
    if (!r.ok || !String(r.headers.get('content-type')).startsWith('image/')) throw new Error(`status ${r.status}`);
    res.set('Content-Type', r.headers.get('content-type'));
    res.set('Cache-Control', 'public, max-age=604800');
    res.send(Buffer.from(await r.arrayBuffer()));
  } catch (err) {
    logger.warn({ err: err.message }, 'Planner image failed');
    throw errors.unavailable('image_unavailable', 'Sample picture is not available right now');
  }
}));

// Public: reference data used before login too.
router.get('/catalog', ah(async (_req, res) => {
  res.set('Cache-Control', 'public, max-age=300');
  ok(res, await getCatalog());
}));

router.use(requireUser);

router.get('/weather', ah(async (req, res) => {
  const city = req.query.city || req.user.city;
  if (!city) throw errors.badRequest('city_required', 'City is required');
  ok(res, await getWeather(city));
}));

/** Image upload (listing photos, animal photos, AI questions). Returns { url }. */
router.post('/uploads/image', limits.writes, imageUpload.single('file'), ah(async (req, res) => {
  if (!req.file) throw errors.badRequest('file_required', 'Attach an image in the "file" field');
  const folder = ['listings', 'animals', 'ai', 'posts'].includes(req.query.folder) ? req.query.folder : 'misc';
  try {
    const url = await storeImage(req.file.buffer, { folder, baseUrl: `${req.protocol}://${req.get('host')}` });
    created(res, { url });
  } catch (err) {
    if (err.code === 'unsupported_image') throw errors.badRequest('unsupported_image', 'Only JPEG, PNG, WebP or HEIC images are allowed');
    logger.error({ err: err.message }, 'Image upload failed');
    throw errors.unavailable('upload_failed', 'Could not upload the image. Please try again.');
  }
}));

// ---------- Smart Space Planner ----------
const plannerInput = z.object({
  categoryKey: z.string().trim().min(2).max(40),
  lengthFt: z.coerce.number().positive().max(1000),
  widthFt: z.coerce.number().positive().max(1000),
  heightFt: z.coerce.number().positive().max(200).nullish(),
  indoor: z.boolean(),
  city: z.string().trim().refine(isValidCity, 'Unsupported city').transform(canonicalCity),
  notes: z.string().trim().max(300).nullish(),
  setupType: z.enum(['cage_rack', 'aviary', 'loft', 'coop_run', 'tie_stall', 'loose_pen', 'machan']).nullish(),
  breed: z.string().trim().max(60).nullish(),
  lang: z.enum(['en', 'ur']).optional(),
});

router.post('/planner/generate', limits.ai, validate(plannerInput), ah(async (req, res) => {
  const cat = await getCategory(req.body.categoryKey);
  if (!cat) throw errors.badRequest('unknown_category', 'Unknown animal type');
  let weather = null;
  try {
    weather = await getWeather(req.body.city);
  } catch {
    // Weather is optional context.
  }
  const lang = req.body.lang || req.user.language || 'ur';
  const plan = await generatePlan(req.body, { lang, group: cat.group, categoryName: cat.en, weather });
  ok(res, { input: req.body, plan });
}));

const designBody = z.object({
  input: plannerInput,
  plan: z.object({
    zones: z.array(z.object({ key: z.string().max(40), share: z.number().min(0).max(1) })).max(8),
    ventilation: z.array(z.string().max(500)).max(8),
    shade: z.array(z.string().max(500)).max(8),
    weather: z.array(z.string().max(500)).max(8),
    welfare: z.array(z.string().max(500)).max(8),
    improvements: z.array(z.string().max(500)).max(8),
    source: z.string().max(20).optional(),
  }),
});

router.get('/planner/designs', ah(async (req, res) => {
  ok(res, (await SavedDesign.find({ owner: req.user._id }).sort({ createdAt: -1 }).limit(100)).map((d) => d.toJSON()));
}));

router.get('/planner/designs/:id', validId(), ah(async (req, res) => {
  const d = await SavedDesign.findOne({ _id: req.params.id, owner: req.user._id });
  if (!d) throw errors.notFound('Design');
  ok(res, d.toJSON());
}));

router.post('/planner/designs', limits.writes, validate(designBody), ah(async (req, res) => {
  const d = await SavedDesign.create({ owner: req.user._id, ...req.body });
  created(res, d.toJSON());
}));

router.delete('/planner/designs/:id', validId(), ah(async (req, res) => {
  const r = await SavedDesign.deleteOne({ _id: req.params.id, owner: req.user._id });
  if (!r.deletedCount) throw errors.notFound('Design');
  ok(res, { deleted: true });
}));

module.exports = router;
