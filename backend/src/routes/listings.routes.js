const router = require('express').Router();
const { z } = require('zod');
const mongoose = require('mongoose');
const Listing = require('../models/Listing');
const User = require('../models/User');
const { SavedListing, Report, Notification } = require('../models');
const { sendPush } = require('../integrations/firebase');
const { requireUser } = require('../middleware/auth');
const { validate, patchOf, validId, limits } = require('../middleware/common');
const { ok, created, ah, errors, paging, pageMeta } = require('../utils/http');
const { isValidCity, canonicalCity } = require('../data/catalog');
const { getCategory } = require('../services/catalog.service');
const { isRestricted } = require('../utils/restricted');

const SELLER_FIELDS = 'name phone createdAt status';

/** Public listing shape used by the app. */
function present(l, savedIds) {
  const s = l.seller && typeof l.seller === 'object' && l.seller._id ? l.seller : null;
  return {
    id: String(l._id),
    title: l.title,
    categoryKey: l.categoryKey,
    group: l.group,
    breed: l.breed || null,
    age: l.age || null,
    quantity: l.quantity,
    price: l.price,
    city: l.city,
    description: l.description || '',
    photos: l.photos || [],
    type: l.type,
    status: l.status,
    createdAt: l.createdAt,
    publishedAt: l.publishedAt || l.createdAt,
    seller: s ? { id: String(s._id), name: s.name || '', phone: s.phone, since: s.createdAt } : { id: String(l.seller) },
    sellerVerified: false, // no verification programme exists in V1
    saved: savedIds ? savedIds.has(String(l._id)) : undefined,
  };
}

async function savedIdSet(userId) {
  const rows = await SavedListing.find({ user: userId }).select('listing').lean();
  return new Set(rows.map((r) => String(r.listing)));
}

const city = z.string().trim().refine(isValidCity, 'Unsupported city').transform(canonicalCity);
const numStr = (max) => z.coerce.number().int().min(0).max(max);

const searchSchema = z.object({
  q: z.string().trim().max(80).optional(),
  group: z.enum(['birds', 'livestock']).optional(),
  category: z.string().max(40).optional(),
  city: z.string().max(60).optional(),
  minPrice: numStr(100000000).optional(),
  maxPrice: numStr(100000000).optional(),
  type: z.enum(['sale', 'wanted']).optional(),
  sort: z.enum(['newest', 'price_asc', 'price_desc']).default('newest'),
  page: z.coerce.number().int().min(1).optional(),
  limit: z.coerce.number().int().min(1).max(50).optional(),
});

const escapeRe = (s) => s.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');

router.use(requireUser);

// --- Browse & search ---
router.get('/listings', validate(searchSchema, 'query'), ah(async (req, res) => {
  const q = req.validQuery;
  const { page, limit, skip } = paging(q);
  const filter = { status: 'active' };
  if (req.user.blockedUsers?.length) filter.seller = { $nin: req.user.blockedUsers };
  if (q.group) filter.group = q.group;
  if (q.category) filter.categoryKey = q.category;
  if (q.city) filter.city = q.city;
  if (q.type) filter.type = q.type;
  if (q.minPrice !== undefined || q.maxPrice !== undefined) {
    filter.price = {};
    if (q.minPrice !== undefined) filter.price.$gte = q.minPrice;
    if (q.maxPrice !== undefined) filter.price.$lte = q.maxPrice;
  }
  if (q.q) {
    // Case-insensitive match on title/breed/city works for Urdu and partial words.
    const re = new RegExp(escapeRe(q.q), 'i');
    filter.$or = [{ title: re }, { breed: re }, { city: re }, { categoryKey: re }];
  }
  const sort = q.sort === 'price_asc' ? { price: 1, _id: 1 } : q.sort === 'price_desc' ? { price: -1, _id: 1 } : { publishedAt: -1, _id: -1 };
  const [items, total, saved] = await Promise.all([
    Listing.find(filter).sort(sort).skip(skip).limit(limit).populate('seller', SELLER_FIELDS).lean(),
    Listing.countDocuments(filter),
    savedIdSet(req.user._id),
  ]);
  ok(res, items.map((l) => present(l, saved)), pageMeta(page, limit, total));
}));

router.get('/listings/recommended', ah(async (req, res) => {
  const filter = { status: 'active' };
  if (req.user.blockedUsers?.length) filter.seller = { $nin: req.user.blockedUsers };
  if (req.user.interest && req.user.interest !== 'both') filter.group = req.user.interest;
  const [local, recent, saved] = await Promise.all([
    req.user.city ? Listing.find({ ...filter, city: req.user.city }).sort({ publishedAt: -1 }).limit(8).populate('seller', SELLER_FIELDS).lean() : [],
    Listing.find(filter).sort({ publishedAt: -1 }).limit(8).populate('seller', SELLER_FIELDS).lean(),
    savedIdSet(req.user._id),
  ]);
  const seen = new Set();
  const merged = [...local, ...recent].filter((l) => !seen.has(String(l._id)) && seen.add(String(l._id))).slice(0, 8);
  ok(res, merged.map((l) => present(l, saved)));
}));

router.get('/listings/mine', ah(async (req, res) => {
  const items = await Listing.find({ seller: req.user._id, status: { $ne: 'removed' } })
    .sort({ updatedAt: -1 }).populate('seller', SELLER_FIELDS).lean();
  ok(res, items.map((l) => present(l)));
}));

router.get('/listings/:id', validId(), ah(async (req, res) => {
  const l = await Listing.findById(req.params.id).populate('seller', SELLER_FIELDS).lean();
  const isOwner = l && String(l.seller._id) === String(req.user._id);
  if (!l || l.status === 'removed' || (l.status === 'draft' && !isOwner)) throw errors.notFound('Listing');
  ok(res, present(l, await savedIdSet(req.user._id)));
}));

// --- Create / update ---
const listingBody = z.object({
  title: z.string().trim().min(5).max(70),
  categoryKey: z.string().trim().min(2).max(40),
  breed: z.string().trim().max(60).nullish(),
  age: z.string().trim().max(40).nullish(),
  quantity: z.coerce.number().int().min(1).max(10000).default(1),
  price: z.coerce.number().int().min(1).max(100000000),
  city,
  description: z.string().trim().max(1000).default(''),
  photos: z.array(z.string().url().max(500)).max(6).default([]),
  type: z.enum(['sale', 'wanted']).default('sale'),
  status: z.enum(['draft', 'active']).default('active'),
});
// Drafts may be incomplete.
const draftBody = patchOf(listingBody).extend({
  title: z.string().trim().max(70).optional(),
  categoryKey: z.string().trim().min(2).max(40),
  status: z.literal('draft'),
});

async function checkListing(body, { publishing }) {
  const cat = await getCategory(body.categoryKey);
  if (!cat) throw errors.badRequest('unknown_category', 'Unknown animal type');
  if (await isRestricted(`${body.title || ''} ${body.breed || ''} ${body.description || ''}`)) {
    throw errors.badRequest('restricted_species', 'This looks like a protected species and cannot be listed');
  }
  if (publishing && (!body.photos || body.photos.length === 0) && body.type !== 'wanted') {
    throw errors.badRequest('photo_required', 'Add at least one photo');
  }
  return cat;
}

const parseBody = (body) => (body?.status === 'draft' ? draftBody : listingBody).parse(body);

router.post('/listings', limits.writes, ah(async (req, res) => {
  const body = parseBody(req.body);
  if (body.status === 'active' && !req.user.phone) {
    throw errors.badRequest('phone_required', 'Add your mobile number in your profile so buyers can contact you');
  }
  const cat = await checkListing(body, { publishing: body.status === 'active' });
  const l = await Listing.create({
    ...body,
    title: body.title && body.title.length >= 2 ? body.title : cat.en,
    price: body.price ?? 0,
    city: body.city || req.user.city || 'Lahore',
    group: cat.group,
    seller: req.user._id,
    publishedAt: body.status === 'active' ? new Date() : undefined,
  });
  await l.populate('seller', SELLER_FIELDS);
  created(res, present(l.toObject()));
}));

async function ownListing(req) {
  const l = await Listing.findById(req.params.id);
  if (!l || l.status === 'removed') throw errors.notFound('Listing');
  if (String(l.seller) !== String(req.user._id)) throw errors.forbidden('Not your listing');
  return l;
}

router.patch('/listings/:id', limits.writes, validId(), ah(async (req, res) => {
  const l = await ownListing(req);
  if (l.status === 'sold') throw errors.badRequest('listing_sold', 'Sold listings cannot be edited');
  const merged = { ...l.toObject(), ...req.body };
  const status = req.body.status || (l.status === 'draft' ? 'draft' : 'active');
  const body = parseBody({
    title: merged.title, categoryKey: merged.categoryKey, breed: merged.breed, age: merged.age,
    quantity: merged.quantity, price: merged.price, city: merged.city, description: merged.description,
    photos: merged.photos, type: merged.type, status,
  });
  const cat = await checkListing(body, { publishing: status === 'active' });
  Object.assign(l, body, { group: cat.group });
  if (status === 'active' && !l.publishedAt) l.publishedAt = new Date();
  await l.save();
  await l.populate('seller', SELLER_FIELDS);
  ok(res, present(l.toObject()));
}));

router.post('/listings/:id/sold', validId(), ah(async (req, res) => {
  const l = await ownListing(req);
  if (l.status !== 'active') throw errors.badRequest('not_active', 'Only active listings can be marked as sold');
  l.status = 'sold';
  await l.save();
  await l.populate('seller', SELLER_FIELDS);
  ok(res, present(l.toObject()));
}));

router.delete('/listings/:id', validId(), ah(async (req, res) => {
  const l = await ownListing(req);
  await SavedListing.deleteMany({ listing: l._id });
  await l.deleteOne();
  ok(res, { deleted: true });
}));

// --- Saved ---
router.get('/saved', ah(async (req, res) => {
  const rows = await SavedListing.find({ user: req.user._id }).sort({ createdAt: -1 }).lean();
  const listings = await Listing.find({ _id: { $in: rows.map((r) => r.listing) }, status: { $in: ['active', 'sold'] } })
    .populate('seller', SELLER_FIELDS).lean();
  const byId = new Map(listings.map((l) => [String(l._id), l]));
  const ids = new Set(rows.map((r) => String(r.listing)));
  ok(res, rows.map((r) => byId.get(String(r.listing))).filter(Boolean).map((l) => present(l, ids)));
}));

router.get('/saved/ids', ah(async (req, res) => ok(res, [...(await savedIdSet(req.user._id))])));

router.put('/saved/:id', validId(), ah(async (req, res) => {
  const listing = await Listing.findOne({ _id: req.params.id, status: { $in: ['active', 'sold'] } }).select('seller title').lean();
  if (!listing) throw errors.notFound('Listing');
  const r = await SavedListing.updateOne({ user: req.user._id, listing: req.params.id }, {}, { upsert: true });
  if (r.upsertedCount && String(listing.seller) !== String(req.user._id)) {
    notifySellerOfSave(listing).catch(() => {}); // best effort, never blocks the request
  }
  ok(res, { saved: true });
}));

/** "Someone saved your listing" — only for sellers who enabled marketplace updates. */
async function notifySellerOfSave(listing) {
  const seller = await User.findById(listing.seller).select('+fcmTokens notificationPrefs language status');
  if (!seller || seller.status !== 'active' || !seller.notificationPrefs?.market || !seller.fcmTokens?.length) return;
  const title = seller.language === 'en' ? 'Someone saved your listing' : 'کسی نے آپ کا اشتہار محفوظ کیا';
  const { invalid } = await sendPush(seller.fcmTokens, { title, body: listing.title, data: { type: 'market', listingId: String(listing._id) } });
  if (invalid.length) await User.updateOne({ _id: seller._id }, { $pull: { fcmTokens: { $in: invalid } } });
  await Notification.create({ user: seller._id, type: 'market', title, body: listing.title, data: { listingId: String(listing._id) } });
}

router.delete('/saved/:id', validId(), ah(async (req, res) => {
  await SavedListing.deleteOne({ user: req.user._id, listing: req.params.id });
  ok(res, { saved: false });
}));

// --- Reports & blocking ---
const reportBody = z.object({
  reason: z.enum(['scam', 'prohibited_species', 'welfare', 'wrong_info', 'offensive', 'other']),
  details: z.string().trim().max(500).optional(),
});

router.post('/listings/:id/report', limits.reports, validId(), validate(reportBody), ah(async (req, res) => {
  const l = await Listing.findById(req.params.id);
  if (!l) throw errors.notFound('Listing');
  if (String(l.seller) === String(req.user._id)) throw errors.badRequest('own_listing', 'You cannot report your own listing');
  try {
    await Report.create({ reporter: req.user._id, targetType: 'listing', targetId: l._id, ...req.body });
    await Listing.updateOne({ _id: l._id }, { $inc: { reportCount: 1 } });
  } catch (err) {
    if (err.code !== 11000) throw err; // already reported by this user: treat as success
  }
  created(res, { reported: true });
}));

router.post('/users/:id/block', validId(), ah(async (req, res) => {
  if (String(req.params.id) === String(req.user._id)) throw errors.badRequest('self_block', 'You cannot block yourself');
  if (!(await User.exists({ _id: req.params.id }))) throw errors.notFound('User');
  await User.updateOne({ _id: req.user._id }, { $addToSet: { blockedUsers: new mongoose.Types.ObjectId(req.params.id) } });
  ok(res, { blocked: true });
}));

router.post('/users/:id/report', limits.reports, validId(), validate(reportBody), ah(async (req, res) => {
  if (!(await User.exists({ _id: req.params.id }))) throw errors.notFound('User');
  try {
    await Report.create({ reporter: req.user._id, targetType: 'user', targetId: req.params.id, ...req.body });
  } catch (err) {
    if (err.code !== 11000) throw err;
  }
  created(res, { reported: true });
}));

module.exports = router;
module.exports.present = present;
