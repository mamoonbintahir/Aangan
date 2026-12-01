const router = require('express').Router();
const bcrypt = require('bcryptjs');
const { z } = require('zod');
const User = require('../models/User');
const Listing = require('../models/Listing');
const Setting = require('../models/Setting');
const { Report, Category, Knowledge, Feedback, Conversation, Animal, Post, Comment, Breeding } = require('../models');
const { requireStaff, signStaffToken } = require('../middleware/auth');
const { validate, patchOf, validId, limits } = require('../middleware/common');
const { ok, created, ah, errors, paging, pageMeta } = require('../utils/http');
const { present } = require('./listings.routes');
const { getAiConfig, setAiConfig } = require('../services/aiConfig');
const { clearCatalogCache } = require('../services/catalog.service');
const { getRestrictedKeywords, clearRestrictedCache } = require('../utils/restricted');
const openai = require('../integrations/llm');

const staff = requireStaff('admin', 'moderator');
const adminOnly = requireStaff('admin');
const escapeRe = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

// ---------- Auth ----------
router.post('/admin/login', limits.adminLogin, validate(z.object({ email: z.string().email(), password: z.string().min(1).max(200) })), ah(async (req, res) => {
  const user = await User.findOne({ email: req.body.email.toLowerCase(), role: { $in: ['admin', 'moderator'] } }).select('+passwordHash');
  const valid = user && user.passwordHash && (await bcrypt.compare(req.body.password, user.passwordHash));
  if (!valid) throw errors.unauthorized('Wrong email or password');
  if (user.status !== 'active') throw errors.forbidden('Account suspended');
  ok(res, { token: signStaffToken(user), user: { id: user.id, name: user.name, email: user.email, role: user.role } });
}));

router.get('/admin/me', staff, ah(async (req, res) => ok(res, { id: req.staff.id, name: req.staff.name, email: req.staff.email, role: req.staff.role })));

// ---------- Dashboard ----------
router.get('/admin/stats', staff, ah(async (_req, res) => {
  const since = new Date(Date.now() - 7 * 86400000);
  const [posts, breedingRecords] = await Promise.all([Post.countDocuments({ status: 'active' }), Breeding.estimatedDocumentCount()]);
  const [users, newUsers, activeListings, newListings, soldListings, openReports, animals, conversations, newFeedback] = await Promise.all([
    User.countDocuments({ role: 'user' }),
    User.countDocuments({ role: 'user', createdAt: { $gte: since } }),
    Listing.countDocuments({ status: 'active' }),
    Listing.countDocuments({ createdAt: { $gte: since } }),
    Listing.countDocuments({ status: 'sold' }),
    Report.countDocuments({ status: 'open' }),
    Animal.estimatedDocumentCount(),
    Conversation.estimatedDocumentCount(),
    Feedback.countDocuments({ status: 'new' }),
  ]);
  const byCategory = await Listing.aggregate([
    { $match: { status: 'active' } },
    { $group: { _id: '$categoryKey', count: { $sum: 1 } } },
    { $sort: { count: -1 } },
  ]);
  ok(res, {
    users, newUsers, activeListings, newListings, soldListings, openReports, animals, conversations, newFeedback, posts, breedingRecords,
    listingsByCategory: byCategory.map((b) => ({ categoryKey: b._id, count: b.count })),
    aiConfigured: openai.isAiConfigured(),
  });
}));

// ---------- Users ----------
router.get('/admin/users', staff, ah(async (req, res) => {
  const { page, limit, skip } = paging(req.query);
  const filter = {};
  if (req.query.status) filter.status = req.query.status;
  if (req.query.role) filter.role = req.query.role;
  if (req.query.q) {
    const re = new RegExp(escapeRe(String(req.query.q).slice(0, 60)), 'i');
    filter.$or = [{ name: re }, { phone: re }, { email: re }, { city: re }];
  }
  const [items, total] = await Promise.all([
    User.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit),
    User.countDocuments(filter),
  ]);
  ok(res, items.map((u) => u.toJSON()), pageMeta(page, limit, total));
}));

router.patch('/admin/users/:id', staff, validId(), validate(z.object({
  status: z.enum(['active', 'suspended']).optional(),
  role: z.enum(['user', 'moderator', 'admin']).optional(),
})), ah(async (req, res) => {
  const u = await User.findById(req.params.id);
  if (!u) throw errors.notFound('User');
  if (String(u._id) === String(req.staff._id)) throw errors.badRequest('self_edit', 'You cannot change your own account here');
  if (req.body.role && req.staff.role !== 'admin') throw errors.forbidden('Only admins can change roles');
  if (u.role === 'admin' && req.staff.role !== 'admin') throw errors.forbidden('Only admins can change admins');
  Object.assign(u, req.body);
  await u.save();
  if (req.body.status === 'suspended') {
    // Hide a suspended seller's listings.
    await Listing.updateMany({ seller: u._id, status: 'active' }, { status: 'removed', removedReason: 'seller_suspended' });
  }
  ok(res, u.toJSON());
}));

// ---------- Listings ----------
router.get('/admin/listings', staff, ah(async (req, res) => {
  const { page, limit, skip } = paging(req.query);
  const filter = {};
  if (req.query.status) filter.status = req.query.status;
  if (req.query.category) filter.categoryKey = req.query.category;
  if (req.query.reported === 'true') filter.reportCount = { $gt: 0 };
  if (req.query.q) filter.title = new RegExp(escapeRe(String(req.query.q).slice(0, 60)), 'i');
  const [items, total] = await Promise.all([
    Listing.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit).populate('seller', 'name phone createdAt status').lean(),
    Listing.countDocuments(filter),
  ]);
  ok(res, items.map((l) => ({ ...present(l), reportCount: l.reportCount, removedReason: l.removedReason })), pageMeta(page, limit, total));
}));

router.patch('/admin/listings/:id', staff, validId(), validate(z.object({
  status: z.enum(['active', 'removed']),
  reason: z.string().trim().max(200).optional(),
})), ah(async (req, res) => {
  const l = await Listing.findById(req.params.id);
  if (!l) throw errors.notFound('Listing');
  l.status = req.body.status;
  l.removedReason = req.body.status === 'removed' ? req.body.reason || 'moderation' : undefined;
  await l.save();
  ok(res, { id: l.id, status: l.status });
}));

// ---------- Reports ----------
router.get('/admin/reports', staff, ah(async (req, res) => {
  const { page, limit, skip } = paging(req.query);
  const filter = { status: req.query.status || 'open' };
  const [items, total] = await Promise.all([
    Report.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit).populate('reporter', 'name phone').lean(),
    Report.countDocuments(filter),
  ]);
  const ids = (t) => items.filter((r) => r.targetType === t).map((r) => r.targetId);
  const [listings, posts, comments] = await Promise.all([
    Listing.find({ _id: { $in: ids('listing') } }).select('title status categoryKey city price').lean(),
    Post.find({ _id: { $in: ids('post') } }).select('text photos status').lean(),
    Comment.find({ _id: { $in: ids('comment') } }).select('text status post').lean(),
  ]);
  const byId = new Map([
    ...listings.map((l) => [String(l._id), l]),
    ...posts.map((p) => [String(p._id), { title: (p.text || '(photo post)').slice(0, 120), status: p.status, photos: p.photos }]),
    ...comments.map((c) => [String(c._id), { title: c.text.slice(0, 120), status: c.status }]),
  ]);
  ok(res, items.map((r) => ({
    id: String(r._id),
    targetType: r.targetType,
    targetId: String(r.targetId),
    target: byId.get(String(r.targetId)) || null,
    reason: r.reason,
    details: r.details,
    status: r.status,
    reporter: r.reporter ? { name: r.reporter.name, phone: r.reporter.phone } : null,
    createdAt: r.createdAt,
  })), pageMeta(page, limit, total));
}));

router.patch('/admin/reports/:id', staff, validId(), validate(z.object({
  status: z.enum(['actioned', 'dismissed']),
  resolution: z.string().trim().max(300).optional(),
  removeListing: z.boolean().optional(),
  removeContent: z.boolean().optional(),
})), ah(async (req, res) => {
  const r = await Report.findById(req.params.id);
  if (!r) throw errors.notFound('Report');
  r.status = req.body.status;
  r.resolution = req.body.resolution;
  r.resolvedBy = req.staff._id;
  await r.save();
  const remove = req.body.removeListing || req.body.removeContent;
  if (remove) {
    if (r.targetType === 'listing') await Listing.updateOne({ _id: r.targetId }, { status: 'removed', removedReason: `report:${r.reason}` });
    if (r.targetType === 'post') await Post.updateOne({ _id: r.targetId }, { status: 'removed' });
    if (r.targetType === 'comment') {
      const c = await Comment.findOneAndUpdate({ _id: r.targetId, status: 'active' }, { status: 'removed' });
      if (c) await Post.updateOne({ _id: c.post, commentCount: { $gt: 0 } }, { $inc: { commentCount: -1 } });
    }
    await Report.updateMany({ targetId: r.targetId, status: 'open' }, { status: 'actioned', resolvedBy: req.staff._id });
  }
  ok(res, { id: r.id, status: r.status });
}));

// ---------- Community posts ----------
router.get('/admin/posts', staff, ah(async (req, res) => {
  const { page, limit, skip } = paging(req.query);
  const filter = {};
  if (req.query.status) filter.status = req.query.status;
  if (req.query.reported === 'true') filter.reportCount = { $gt: 0 };
  const [items, total] = await Promise.all([
    Post.find(filter).sort({ createdAt: -1 }).skip(skip).limit(limit).populate('author', 'name phone').lean(),
    Post.countDocuments(filter),
  ]);
  ok(res, items.map((p) => ({
    id: String(p._id), text: p.text, photos: p.photos, animal: p.animal?.categoryKey ? p.animal : null,
    likeCount: p.likeCount, commentCount: p.commentCount, reportCount: p.reportCount, status: p.status, createdAt: p.createdAt,
    author: p.author ? { name: p.author.name, phone: p.author.phone } : null,
  })), pageMeta(page, limit, total));
}));

router.patch('/admin/posts/:id', staff, validId(), validate(z.object({ status: z.enum(['active', 'removed']) })), ah(async (req, res) => {
  const p = await Post.findByIdAndUpdate(req.params.id, { status: req.body.status }, { new: true });
  if (!p) throw errors.notFound('Post');
  ok(res, { id: p.id, status: p.status });
}));

// ---------- Categories & breeds ----------
const categoryBody = z.object({
  key: z.string().trim().regex(/^[a-z][a-z0-9_]{1,39}$/),
  group: z.enum(['birds', 'livestock']),
  en: z.string().trim().min(2).max(40),
  ur: z.string().trim().min(1).max(40),
  emoji: z.string().trim().max(8).default('🐾'),
  breeds: z.array(z.string().trim().min(1).max(60)).max(100).default([]),
  reproDays: z.number().int().min(1).max(400).nullish(),
  active: z.boolean().default(true),
  order: z.number().int().min(0).max(1000).default(0),
});

router.get('/admin/categories', staff, ah(async (_req, res) => {
  ok(res, (await Category.find().sort({ order: 1, en: 1 })).map((c) => c.toJSON()));
}));

router.post('/admin/categories', adminOnly, validate(categoryBody), ah(async (req, res) => {
  const c = await Category.create(req.body);
  clearCatalogCache();
  created(res, c.toJSON());
}));

router.patch('/admin/categories/:id', adminOnly, validId(), validate(patchOf(categoryBody.omit({ key: true }))), ah(async (req, res) => {
  const c = await Category.findByIdAndUpdate(req.params.id, req.body, { new: true, runValidators: true });
  if (!c) throw errors.notFound('Category');
  clearCatalogCache();
  ok(res, c.toJSON());
}));

// ---------- AI configuration & knowledge ----------
router.get('/admin/ai-config', adminOnly, ah(async (_req, res) => ok(res, { ...(await getAiConfig()), providerConfigured: openai.isAiConfigured() })));

router.put('/admin/ai-config', adminOnly, validate(z.object({
  enabled: z.boolean().optional(),
  model: z.string().trim().max(60).optional(),
  temperature: z.number().min(0).max(1.2).optional(),
  maxHistory: z.number().int().min(0).max(30).optional(),
  extraInstructions: z.string().max(2000).optional(),
  voiceEnabled: z.boolean().optional(),
  visionEnabled: z.boolean().optional(),
}).strict()), ah(async (req, res) => ok(res, await setAiConfig(req.body))));

const knowledgeBody = z.object({
  title: z.string().trim().min(3).max(140),
  categories: z.array(z.string().max(40)).max(20).default([]),
  language: z.enum(['en', 'ur']).default('en'),
  body: z.string().trim().min(10).max(6000),
  source: z.string().trim().max(300).optional(),
  status: z.enum(['active', 'draft']).default('active'),
});

router.get('/admin/knowledge', adminOnly, ah(async (_req, res) => {
  ok(res, (await Knowledge.find().sort({ updatedAt: -1 }).limit(500)).map((k) => k.toJSON()));
}));
router.post('/admin/knowledge', adminOnly, validate(knowledgeBody), ah(async (req, res) => created(res, (await Knowledge.create(req.body)).toJSON())));
router.patch('/admin/knowledge/:id', adminOnly, validId(), validate(patchOf(knowledgeBody)), ah(async (req, res) => {
  const k = await Knowledge.findByIdAndUpdate(req.params.id, req.body, { new: true, runValidators: true });
  if (!k) throw errors.notFound('Knowledge');
  ok(res, k.toJSON());
}));
router.delete('/admin/knowledge/:id', adminOnly, validId(), ah(async (req, res) => {
  await Knowledge.deleteOne({ _id: req.params.id });
  ok(res, { deleted: true });
}));

// ---------- Restricted species list ----------
router.get('/admin/restricted-keywords', adminOnly, ah(async (_req, res) => ok(res, await getRestrictedKeywords())));
router.put('/admin/restricted-keywords', adminOnly, validate(z.object({ keywords: z.array(z.string().trim().min(2).max(40)).max(500) })), ah(async (req, res) => {
  const unique = [...new Set(req.body.keywords.map((k) => k.toLowerCase()))];
  await Setting.updateOne({ key: 'restrictedKeywords' }, { value: unique }, { upsert: true });
  clearRestrictedCache();
  ok(res, unique);
}));

// ---------- Feedback ----------
router.get('/admin/feedback', staff, ah(async (req, res) => {
  const { page, limit, skip } = paging(req.query);
  const [items, total] = await Promise.all([
    Feedback.find().sort({ createdAt: -1 }).skip(skip).limit(limit).populate('user', 'name phone').lean(),
    Feedback.countDocuments(),
  ]);
  ok(res, items.map((f) => ({ id: String(f._id), message: f.message, status: f.status, createdAt: f.createdAt, user: f.user ? { name: f.user.name, phone: f.user.phone } : null })), pageMeta(page, limit, total));
}));
router.patch('/admin/feedback/:id', staff, validId(), validate(z.object({ status: z.enum(['new', 'read']) })), ah(async (req, res) => {
  await Feedback.updateOne({ _id: req.params.id }, { status: req.body.status });
  ok(res, { updated: true });
}));

module.exports = router;
