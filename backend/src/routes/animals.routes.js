const router = require('express').Router();
const { z } = require('zod');
const { Animal, Reminder, Conversation, Breeding } = require('../models');
const { reproFor, addDays } = require('../data/reproduction');
const { requireUser } = require('../middleware/auth');
const { validate, patchOf, validId, limits } = require('../middleware/common');
const { ok, created, ah, errors } = require('../utils/http');
const { getCategory } = require('../services/catalog.service');
const { nextOccurrence } = require('../services/reminder.service');

router.use(requireUser);

// ---------- My Animals (private to the owner) ----------
const notFuture = (d) => d.getTime() <= Date.now() + 86400000;
const birthDate = z.coerce.date()
  .refine(notFuture, 'Birth date cannot be in the future')
  .refine((d) => d.getTime() >= Date.now() - 40 * 365.25 * 86400000, 'Age looks too high');

const animalBody = z.object({
  categoryKey: z.string().trim().min(2).max(40),
  breed: z.string().trim().max(60).nullish(),
  name: z.string().trim().max(40).nullish(),
  photo: z.string().url().max(500).nullish(),
  quantity: z.coerce.number().int().min(1).max(10000).default(1),
  sex: z.enum(['male', 'female', 'mixed', 'unknown']), // required
  birthDate, // required: exact or estimated from age
  age: z.string().trim().max(40).nullish(),
  acquiredOn: z.coerce.date().refine(notFuture, 'Date cannot be in the future').nullish(),
  notes: z.string().trim().max(2000).nullish(),
});

async function own(Model, req, what) {
  const doc = await Model.findOne({ _id: req.params.id, owner: req.user._id });
  if (!doc) throw errors.notFound(what); // 404 (not 403) so ids of others' records are not revealed
  return doc;
}

router.get('/animals', ah(async (req, res) => {
  ok(res, (await Animal.find({ owner: req.user._id }).sort({ createdAt: -1 })).map((a) => a.toJSON()));
}));

router.get('/animals/:id', validId(), ah(async (req, res) => ok(res, (await own(Animal, req, 'Animal')).toJSON())));

router.post('/animals', limits.writes, validate(animalBody), ah(async (req, res) => {
  if (!(await getCategory(req.body.categoryKey))) throw errors.badRequest('unknown_category', 'Unknown animal type');
  const a = await Animal.create({ ...req.body, owner: req.user._id });
  created(res, a.toJSON());
}));

router.patch('/animals/:id', limits.writes, validId(), validate(patchOf(animalBody)), ah(async (req, res) => {
  const a = await own(Animal, req, 'Animal');
  if (req.body.categoryKey && !(await getCategory(req.body.categoryKey))) {
    throw errors.badRequest('unknown_category', 'Unknown animal type');
  }
  Object.assign(a, req.body);
  await a.save();
  ok(res, a.toJSON());
}));

router.delete('/animals/:id', validId(), ah(async (req, res) => {
  const a = await own(Animal, req, 'Animal');
  await Promise.all([
    Reminder.deleteMany({ owner: req.user._id, animal: a._id }),
    Breeding.deleteMany({ owner: req.user._id, animal: a._id }),
    Conversation.updateMany({ owner: req.user._id, animal: a._id }, { $unset: { animal: 1 } }),
    a.deleteOne(),
  ]);
  ok(res, { deleted: true });
}));

// ---------- Reminders (user-created only) ----------
const reminderBody = z.object({
  title: z.string().trim().min(2).max(60),
  at: z.coerce.date(),
  repeat: z.enum(['none', 'daily', 'weekly', 'monthly']).default('none'),
  animalId: z.string().nullish(),
  enabled: z.boolean().default(true),
});

async function resolveAnimal(req, animalId) {
  if (!animalId) return null;
  const a = await Animal.findOne({ _id: animalId, owner: req.user._id }).select('_id');
  if (!a) throw errors.badRequest('unknown_animal', 'Animal not found');
  return a._id;
}

const presentReminder = (r) => {
  const j = r.toJSON();
  j.animalId = r.animal ? String(r.animal) : null;
  delete j.animal;
  return j;
};

router.get('/reminders', ah(async (req, res) => {
  const filter = { owner: req.user._id };
  if (req.query.animalId) filter.animal = req.query.animalId;
  const list = await Reminder.find(filter).sort({ nextRunAt: 1, at: 1 });
  ok(res, list.map(presentReminder));
}));

router.post('/reminders', limits.writes, validate(reminderBody), ah(async (req, res) => {
  const { animalId, ...body } = req.body;
  if (body.repeat === 'none' && body.at < new Date(Date.now() - 60000)) {
    throw errors.badRequest('past_time', 'Choose a future time');
  }
  const r = await Reminder.create({
    ...body,
    owner: req.user._id,
    animal: await resolveAnimal(req, animalId),
    nextRunAt: body.enabled ? nextOccurrence(body) : null,
  });
  created(res, presentReminder(r));
}));

router.patch('/reminders/:id', limits.writes, validId(), validate(patchOf(reminderBody)), ah(async (req, res) => {
  const r = await own(Reminder, req, 'Reminder');
  const { animalId, ...body } = req.body;
  Object.assign(r, body);
  if (animalId !== undefined) r.animal = await resolveAnimal(req, animalId);
  r.nextRunAt = r.enabled ? nextOccurrence(r) : null;
  await r.save();
  ok(res, presentReminder(r));
}));

router.delete('/reminders/:id', validId(), ah(async (req, res) => {
  const r = await own(Reminder, req, 'Reminder');
  await r.deleteOne();
  ok(res, { deleted: true });
}));

// ---------- Breeding records (females only) ----------
const optDate = z.coerce.date().nullish();
const breedingCreate = z.object({
  startDate: z.coerce.date().refine(notFuture, 'Date cannot be in the future'),
  method: z.enum(['natural', 'ai']).default('natural'),
  sireName: z.string().trim().max(60).nullish(),
  sireBreed: z.string().trim().max(60).nullish(),
  semenCode: z.string().trim().max(60).nullish(),
  eggs: z.coerce.number().int().min(0).max(40).nullish(),
  status: z.enum(['expecting', 'done', 'failed']).default('expecting'),
  outcomeDate: optDate,
  youngCount: z.coerce.number().int().min(0).max(40).nullish(),
  males: z.coerce.number().int().min(0).max(40).nullish(),
  females: z.coerce.number().int().min(0).max(40).nullish(),
  photos: z.array(z.string().url().max(500)).max(6).default([]),
  notes: z.string().trim().max(1000).nullish(),
});

async function reproForAnimal(a) {
  const cat = await getCategory(a.categoryKey);
  return { cat, repro: reproFor(a.categoryKey, a.breed, cat ? { days: cat.reproDays, kind: cat.group === 'birds' ? 'clutch' : 'birth' } : null) };
}

function applyExpected(rec, repro) {
  if (!repro || !rec.startDate) {
    rec.expectedDate = rec.expectedMin = rec.expectedMax = undefined;
    return;
  }
  rec.expectedDate = addDays(rec.startDate, repro.days);
  rec.expectedMin = addDays(rec.startDate, repro.min);
  rec.expectedMax = addDays(rec.startDate, repro.max);
}

function validateOutcome(rec) {
  if (rec.status === 'done') {
    if (rec.youngCount === undefined || rec.youngCount === null) {
      throw errors.badRequest('young_required', 'Enter how many were born / hatched');
    }
    if (!rec.outcomeDate) rec.outcomeDate = rec.expectedDate || new Date();
    if (rec.outcomeDate < rec.startDate) throw errors.badRequest('bad_dates', 'Birth/hatch date is before the start date');
    if ((rec.males || 0) + (rec.females || 0) > rec.youngCount) {
      throw errors.badRequest('bad_counts', 'Males + females is more than the total');
    }
    if (rec.kind === 'clutch' && rec.eggs != null && rec.youngCount > rec.eggs) {
      throw errors.badRequest('bad_counts', 'Hatched chicks cannot be more than eggs');
    }
  }
}

/** Totals and averages shown on the animal profile. */
function breedingStats(records, kind) {
  const done = records.filter((r) => r.status === 'done');
  const avg = (xs) => (xs.length ? Math.round((xs.reduce((a, b) => a + b, 0) / xs.length) * 10) / 10 : null);
  const stats = {
    kind,
    total: records.length,
    completed: done.length, // births given / clutches hatched
    failed: records.filter((r) => r.status === 'failed').length,
    expecting: records.filter((r) => r.status === 'expecting').length,
    totalYoung: done.reduce((a, r) => a + (r.youngCount || 0), 0),
    avgYoung: avg(done.map((r) => r.youngCount || 0)),
    lastOutcome: done.map((r) => r.outcomeDate).filter(Boolean).sort((a, b) => b - a)[0] || null,
  };
  if (kind === 'clutch') {
    const withEggs = records.filter((r) => r.eggs != null);
    stats.avgEggs = avg(withEggs.map((r) => r.eggs));
    const hatchedWithEggs = done.filter((r) => r.eggs);
    const eggs = hatchedWithEggs.reduce((a, r) => a + r.eggs, 0);
    stats.hatchRate = eggs ? Math.round((hatchedWithEggs.reduce((a, r) => a + (r.youngCount || 0), 0) / eggs) * 100) : null;
  }
  return stats;
}

const presentBreeding = (r) => {
  const j = r.toJSON ? r.toJSON() : { ...r, id: String(r._id) };
  j.animalId = String(r.animal);
  delete j.animal;
  delete j.owner;
  delete j._id;
  return j;
};

async function femaleAnimal(req, id) {
  const a = await Animal.findOne({ _id: id, owner: req.user._id });
  if (!a) throw errors.notFound('Animal');
  if (a.sex !== 'female') throw errors.badRequest('not_female', 'Breeding records are for female animals');
  return a;
}

router.get('/animals/:id/breeding', validId(), ah(async (req, res) => {
  const a = await own(Animal, req, 'Animal');
  const { cat, repro } = await reproForAnimal(a);
  const kind = repro?.kind || (cat?.group === 'birds' ? 'clutch' : 'birth');
  const records = await Breeding.find({ owner: req.user._id, animal: a._id }).sort({ startDate: -1 });
  ok(res, { kind, repro, stats: breedingStats(records, kind), records: records.map(presentBreeding) });
}));

router.post('/animals/:id/breeding', limits.writes, validId(), validate(breedingCreate), ah(async (req, res) => {
  const a = await femaleAnimal(req, req.params.id);
  const { cat, repro } = await reproForAnimal(a);
  const rec = new Breeding({
    ...req.body,
    owner: req.user._id,
    animal: a._id,
    kind: repro?.kind || (cat?.group === 'birds' ? 'clutch' : 'birth'),
  });
  applyExpected(rec, repro);
  validateOutcome(rec);
  await rec.save();
  created(res, presentBreeding(rec));
}));

router.patch('/breeding/:id', limits.writes, validId(), validate(patchOf(breedingCreate)), ah(async (req, res) => {
  const rec = await Breeding.findOne({ _id: req.params.id, owner: req.user._id });
  if (!rec) throw errors.notFound('Record');
  Object.assign(rec, req.body);
  if (req.body.startDate) {
    const a = await Animal.findById(rec.animal);
    applyExpected(rec, (await reproForAnimal(a)).repro);
  }
  validateOutcome(rec);
  await rec.save();
  ok(res, presentBreeding(rec));
}));

router.delete('/breeding/:id', validId(), ah(async (req, res) => {
  const r = await Breeding.deleteOne({ _id: req.params.id, owner: req.user._id });
  if (!r.deletedCount) throw errors.notFound('Record');
  ok(res, { deleted: true });
}));

/** Upcoming births/hatches across all animals (Home screen + phone notifications). */
router.get('/breeding/upcoming', ah(async (req, res) => {
  const list = await Breeding.find({
    owner: req.user._id,
    status: 'expecting',
    expectedDate: { $gte: new Date(Date.now() - 30 * 86400000) },
  }).sort({ expectedDate: 1 }).limit(50);
  ok(res, list.map(presentBreeding));
}));

module.exports = router;
module.exports.breedingStats = breedingStats;
