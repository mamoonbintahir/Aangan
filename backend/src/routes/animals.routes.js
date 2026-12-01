const router = require('express').Router();
const { z } = require('zod');
const { Animal, Reminder, Conversation } = require('../models');
const { requireUser } = require('../middleware/auth');
const { validate, patchOf, validId, limits } = require('../middleware/common');
const { ok, created, ah, errors } = require('../utils/http');
const { getCategory } = require('../services/catalog.service');
const { nextOccurrence } = require('../services/reminder.service');

router.use(requireUser);

// ---------- My Animals (private to the owner) ----------
const animalBody = z.object({
  categoryKey: z.string().trim().min(2).max(40),
  breed: z.string().trim().max(60).nullish(),
  name: z.string().trim().max(40).nullish(),
  photo: z.string().url().max(500).nullish(),
  quantity: z.coerce.number().int().min(1).max(10000).default(1),
  age: z.string().trim().max(40).nullish(),
  acquiredOn: z.coerce.date().max(new Date(Date.now() + 86400000)).nullish(),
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

module.exports = router;
