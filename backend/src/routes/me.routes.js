const router = require('express').Router();
const { z } = require('zod');
const User = require('../models/User');
const Listing = require('../models/Listing');
const { Animal, Reminder, SavedListing, SavedDesign, Conversation, Report, Feedback, Notification, Breeding, Post, PostLike, Comment } = require('../models');
const { requireUser } = require('../middleware/auth');
const { validate, limits } = require('../middleware/common');
const { ok, created, ah } = require('../utils/http');
const { isValidCity, canonicalCity } = require('../data/catalog');
const { normalizePkPhone } = require('../utils/phone');
const { deleteFirebaseUser } = require('../integrations/firebase');
const { logger } = require('../utils/logger');

router.use(requireUser);

/** Called by the app right after Firebase sign-in. Creates the user if new. */
router.post('/auth/session', ah(async (req, res) => {
  req.user.lastSeenAt = new Date();
  await req.user.save();
  ok(res, { user: req.user.toJSON(), isNew: !req.user.onboardingDone });
}));

router.get('/me', ah(async (req, res) => ok(res, req.user.toJSON())));

const profileSchema = z.object({
  name: z.string().trim().min(2).max(40).optional(),
  phone: z.string().transform((p, ctx) => {
    const n = normalizePkPhone(p);
    if (!n) ctx.addIssue({ code: 'custom', message: 'Enter a valid Pakistani mobile number' });
    return n || p;
  }).optional(),
  city: z.string().trim().refine(isValidCity, 'Unsupported city').transform(canonicalCity).optional(),
  interest: z.enum(['birds', 'livestock', 'both']).optional(),
  language: z.enum(['en', 'ur']).optional(),
  onboardingDone: z.boolean().optional(),
  locationAllowed: z.boolean().optional(),
  notificationPrefs: z
    .object({ reminders: z.boolean().optional(), weather: z.boolean().optional(), market: z.boolean().optional() })
    .optional(),
}).strict();

router.patch('/me', limits.writes, validate(profileSchema), ah(async (req, res) => {
  const { notificationPrefs, ...rest } = req.body;
  Object.assign(req.user, rest);
  if (notificationPrefs) {
    for (const [k, v] of Object.entries(notificationPrefs)) req.user.notificationPrefs[k] = v;
  }
  await req.user.save();
  ok(res, req.user.toJSON());
}));

router.post('/me/fcm-token', validate(z.object({ token: z.string().min(10).max(4096) })), ah(async (req, res) => {
  await User.updateOne({ _id: req.user._id }, { $addToSet: { fcmTokens: req.body.token } });
  // Keep at most 5 devices per user.
  const u = await User.findById(req.user._id).select('+fcmTokens');
  if (u.fcmTokens.length > 5) {
    u.fcmTokens = u.fcmTokens.slice(-5);
    await u.save();
  }
  ok(res, { registered: true });
}));

router.delete('/me/fcm-token', validate(z.object({ token: z.string().min(10).max(4096) })), ah(async (req, res) => {
  await User.updateOne({ _id: req.user._id }, { $pull: { fcmTokens: req.body.token } });
  ok(res, { removed: true });
}));

/** Permanently deletes the account and all personal data. */
router.delete('/me', ah(async (req, res) => {
  const id = req.user._id;
  const listingIds = (await Listing.find({ seller: id }).select('_id').lean()).map((l) => l._id);
  const postIds = (await Post.find({ author: id }).select('_id').lean()).map((p) => p._id);
  // Keep counters on other people's posts correct.
  const likedPosts = (await PostLike.find({ user: id }).select('post').lean()).map((l) => l.post);
  const commented = await Comment.aggregate([{ $match: { author: id } }, { $group: { _id: '$post', n: { $sum: 1 } } }]);
  await Promise.all([
    Post.updateMany({ _id: { $in: likedPosts }, likeCount: { $gt: 0 } }, { $inc: { likeCount: -1 } }),
    ...commented.map((c) => Post.updateOne({ _id: c._id }, { $inc: { commentCount: -c.n } })),
  ]);
  await Promise.all([
    Breeding.deleteMany({ owner: id }),
    Post.deleteMany({ author: id }),
    PostLike.deleteMany({ $or: [{ user: id }, { post: { $in: postIds } }] }),
    Comment.deleteMany({ $or: [{ author: id }, { post: { $in: postIds } }] }),
    Animal.deleteMany({ owner: id }),
    Reminder.deleteMany({ owner: id }),
    SavedListing.deleteMany({ $or: [{ user: id }, { listing: { $in: listingIds } }] }),
    SavedDesign.deleteMany({ owner: id }),
    Conversation.deleteMany({ owner: id }),
    Notification.deleteMany({ user: id }),
    Report.deleteMany({ reporter: id }),
    Feedback.updateMany({ user: id }, { $unset: { user: 1 } }),
    Listing.deleteMany({ seller: id }),
  ]);
  const uid = req.user.firebaseUid;
  await User.deleteOne({ _id: id });
  if (uid && !uid.startsWith('dev-')) await deleteFirebaseUser(uid);
  logger.info({ user: String(id) }, 'Account deleted');
  ok(res, { deleted: true });
}));

router.post('/feedback', limits.writes, validate(z.object({ message: z.string().trim().min(3).max(2000) })), ah(async (req, res) => {
  const f = await Feedback.create({ user: req.user._id, message: req.body.message });
  created(res, { id: f.id });
}));

module.exports = router;
