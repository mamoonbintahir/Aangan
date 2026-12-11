// Community feed: posts (text/photos/shared animal), likes, comments, reports.
const router = require('express').Router();
const { z } = require('zod');
const User = require('../models/User');
const { Post, PostLike, Comment, Report, Animal, Breeding, Notification } = require('../models');
const { requireUser } = require('../middleware/auth');
const { validate, validId, limits } = require('../middleware/common');
const { ok, created, ah, errors, paging, pageMeta } = require('../utils/http');
const { isRestricted } = require('../utils/restricted');
const { sendPush } = require('../integrations/firebase');

router.use(requireUser);

const AUTHOR_FIELDS = 'name city createdAt';

function presentPost(p, likedIds, meId) {
  const a = p.author && p.author._id ? p.author : null;
  const animal = p.animal && p.animal.categoryKey ? p.animal : null;
  return {
    id: String(p._id),
    text: p.text || '',
    photos: p.photos || [],
    animal,
    likeCount: p.likeCount || 0,
    commentCount: p.commentCount || 0,
    likedByMe: likedIds ? likedIds.has(String(p._id)) : false,
    mine: a ? String(a._id) === String(meId) : false,
    author: a ? { id: String(a._id), name: a.name || '', city: a.city || null } : { id: String(p.author) },
    createdAt: p.createdAt,
  };
}

const presentComment = (c, meId) => ({
  id: String(c._id),
  text: c.text,
  author: c.author && c.author._id ? { id: String(c.author._id), name: c.author.name || '' } : { id: String(c.author) },
  mine: String(c.author?._id || c.author) === String(meId),
  createdAt: c.createdAt,
});

async function likedSet(userId, postIds) {
  const rows = await PostLike.find({ user: userId, post: { $in: postIds } }).select('post').lean();
  return new Set(rows.map((r) => String(r.post)));
}

router.get('/feed', ah(async (req, res) => {
  const { page, limit, skip } = paging(req.query, 15, 30);
  const filter = { status: 'active' };
  if (req.user.blockedUsers?.length) filter.author = { $nin: req.user.blockedUsers };
  if (req.query.author) filter.author = req.query.author;
  const [items, total] = await Promise.all([
    Post.find(filter).sort({ createdAt: -1, _id: -1 }).skip(skip).limit(limit).populate('author', AUTHOR_FIELDS).lean(),
    Post.countDocuments(filter),
  ]);
  const liked = await likedSet(req.user._id, items.map((p) => p._id));
  ok(res, items.map((p) => presentPost(p, liked, req.user._id)), pageMeta(page, limit, total));
}));

router.get('/posts/:id', validId(), ah(async (req, res) => {
  const p = await Post.findOne({ _id: req.params.id, status: 'active' }).populate('author', AUTHOR_FIELDS).lean();
  if (!p) throw errors.notFound('Post');
  ok(res, presentPost(p, await likedSet(req.user._id, [p._id]), req.user._id));
}));

const postBody = z.object({
  text: z.string().trim().max(2000).default(''),
  photos: z.array(z.string().url().max(500)).max(6).default([]),
  animalId: z.string().nullish(),
});

/** Snapshot of the user's own animal with its breeding summary. */
async function animalSnapshot(req, animalId) {
  const a = await Animal.findOne({ _id: animalId, owner: req.user._id }).lean();
  if (!a) throw errors.badRequest('unknown_animal', 'Animal not found');
  const done = await Breeding.find({ animal: a._id, status: 'done' }).select('youngCount kind').lean();
  const births = done.length;
  const avgYoung = births ? Math.round((done.reduce((s, r) => s + (r.youngCount || 0), 0) / births) * 10) / 10 : null;
  return {
    name: a.name || null,
    categoryKey: a.categoryKey,
    breed: a.breed || null,
    sex: a.sex,
    birthDate: a.birthDate || null,
    quantity: a.quantity,
    photo: a.photo || null,
    births,
    avgYoung,
    kind: done[0]?.kind || null,
  };
}

router.post('/posts', limits.writes, validate(postBody), ah(async (req, res) => {
  const { text, photos, animalId } = req.body;
  if (!text && !photos.length && !animalId) throw errors.badRequest('empty_post', 'Write something, add a photo or share an animal');
  if (await isRestricted(text)) throw errors.badRequest('restricted_species', 'Posts about protected wildlife are not allowed');
  const animal = animalId ? await animalSnapshot(req, animalId) : undefined;
  if (animal && (await isRestricted(`${animal.name || ''} ${animal.breed || ''}`))) {
    throw errors.badRequest('restricted_species', 'Posts about protected wildlife are not allowed');
  }
  const p = await Post.create({ author: req.user._id, text, photos, animal });
  await p.populate('author', AUTHOR_FIELDS);
  created(res, presentPost(p.toObject(), new Set(), req.user._id));
}));

router.delete('/posts/:id', validId(), ah(async (req, res) => {
  const p = await Post.findOne({ _id: req.params.id, author: req.user._id, status: 'active' });
  if (!p) throw errors.notFound('Post');
  await Promise.all([p.deleteOne(), PostLike.deleteMany({ post: p._id }), Comment.deleteMany({ post: p._id })]);
  ok(res, { deleted: true });
}));

router.put('/posts/:id/like', validId(), ah(async (req, res) => {
  const p = await Post.findOne({ _id: req.params.id, status: 'active' }).select('author text');
  if (!p) throw errors.notFound('Post');
  const r = await PostLike.updateOne({ post: p._id, user: req.user._id }, {}, { upsert: true });
  if (r.upsertedCount) await Post.updateOne({ _id: p._id }, { $inc: { likeCount: 1 } });
  const fresh = await Post.findById(p._id).select('likeCount').lean();
  ok(res, { liked: true, likeCount: fresh.likeCount });
}));

router.delete('/posts/:id/like', validId(), ah(async (req, res) => {
  const r = await PostLike.deleteOne({ post: req.params.id, user: req.user._id });
  if (r.deletedCount) await Post.updateOne({ _id: req.params.id, likeCount: { $gt: 0 } }, { $inc: { likeCount: -1 } });
  const fresh = await Post.findById(req.params.id).select('likeCount').lean();
  ok(res, { liked: false, likeCount: fresh?.likeCount || 0 });
}));

router.get('/posts/:id/comments', validId(), ah(async (req, res) => {
  const { page, limit, skip } = paging(req.query, 30, 50);
  const filter = { post: req.params.id, status: 'active' };
  if (req.user.blockedUsers?.length) filter.author = { $nin: req.user.blockedUsers };
  const [items, total] = await Promise.all([
    Comment.find(filter).sort({ createdAt: 1 }).skip(skip).limit(limit).populate('author', 'name').lean(),
    Comment.countDocuments(filter),
  ]);
  ok(res, items.map((c) => presentComment(c, req.user._id)), pageMeta(page, limit, total));
}));

router.post('/posts/:id/comments', limits.writes, validId(), validate(z.object({ text: z.string().trim().min(1).max(1000) })), ah(async (req, res) => {
  const p = await Post.findOne({ _id: req.params.id, status: 'active' }).select('author text');
  if (!p) throw errors.notFound('Post');
  if (await isRestricted(req.body.text)) throw errors.badRequest('restricted_species', 'Comments about protected wildlife are not allowed');
  const c = await Comment.create({ post: p._id, author: req.user._id, text: req.body.text });
  await Post.updateOne({ _id: p._id }, { $inc: { commentCount: 1 } });
  await c.populate('author', 'name');
  if (String(p.author) !== String(req.user._id)) notifyAuthor(p, req.user).catch(() => {});
  created(res, presentComment(c.toObject(), req.user._id));
}));

router.delete('/comments/:id', validId(), ah(async (req, res) => {
  const c = await Comment.findOne({ _id: req.params.id, author: req.user._id, status: 'active' });
  if (!c) throw errors.notFound('Comment');
  await c.deleteOne();
  await Post.updateOne({ _id: c.post, commentCount: { $gt: 0 } }, { $inc: { commentCount: -1 } });
  ok(res, { deleted: true });
}));

const reportBody = z.object({
  reason: z.enum(['scam', 'prohibited_species', 'welfare', 'wrong_info', 'offensive', 'other']),
  details: z.string().trim().max(500).optional(),
});

async function report(req, targetType, Model) {
  const doc = await Model.findById(req.params.id).select('author');
  if (!doc) throw errors.notFound();
  if (String(doc.author) === String(req.user._id)) throw errors.badRequest('own_content', 'You cannot report your own post');
  try {
    await Report.create({ reporter: req.user._id, targetType, targetId: doc._id, ...req.body });
    if (targetType === 'post') await Post.updateOne({ _id: doc._id }, { $inc: { reportCount: 1 } });
  } catch (err) {
    if (err.code !== 11000) throw err;
  }
}

router.post('/posts/:id/report', limits.reports, validId(), validate(reportBody), ah(async (req, res) => {
  await report(req, 'post', Post);
  created(res, { reported: true });
}));

router.post('/comments/:id/report', limits.reports, validId(), validate(reportBody), ah(async (req, res) => {
  await report(req, 'comment', Comment);
  created(res, { reported: true });
}));

/** "X commented on your post" (only if the author enabled marketplace/community updates). */
async function notifyAuthor(post, commenter) {
  const author = await User.findById(post.author).select('+fcmTokens notificationPrefs language status');
  if (!author || author.status !== 'active' || !author.notificationPrefs?.market || !author.fcmTokens?.length) return;
  const title = author.language === 'en' ? `${commenter.name || 'Someone'} commented on your post` : `${commenter.name || 'کسی'} نے آپ کی پوسٹ پر تبصرہ کیا`;
  const body = (post.text || '').slice(0, 80);
  const { invalid } = await sendPush(author.fcmTokens, { title, body, data: { type: 'social', postId: String(post._id) } });
  if (invalid.length) await User.updateOne({ _id: author._id }, { $pull: { fcmTokens: { $in: invalid } } });
  await Notification.create({ user: author._id, type: 'social', title, body, data: { postId: String(post._id) } });
}

module.exports = router;
