const jwt = require('jsonwebtoken');
const User = require('../models/User');
const { env } = require('../config/env');
const { errors } = require('../utils/http');
const { normalizePkPhone } = require('../utils/phone');
const { verifyIdToken } = require('../integrations/firebase');

function bearer(req) {
  const h = req.headers.authorization || '';
  return h.startsWith('Bearer ') ? h.slice(7).trim() : null;
}

/**
 * Resolves the caller's identity from the bearer token.
 *  - firebase mode: Firebase ID token (phone auth)
 *  - dev mode:      "dev:+923001234567" (development/tests only)
 */
async function resolveIdentity(token) {
  if (env.authMode === 'dev' && !env.isProd && token.startsWith('dev:')) {
    const phone = normalizePkPhone(token.slice(4));
    if (!phone) throw errors.unauthorized('Invalid dev token');
    return { uid: `dev-${phone}`, phone };
  }
  try {
    return await verifyIdToken(token);
  } catch (err) {
    if (err.message === 'firebase_not_configured') {
      throw errors.unavailable('auth_not_configured', 'Authentication is not configured on the server');
    }
    throw errors.unauthorized('Invalid or expired token');
  }
}

/** Finds or creates the user for a verified identity. */
async function upsertUser({ uid, phone, email, name }) {
  let user = await User.findOne({ firebaseUid: uid });
  if (!user) {
    user = await User.create({
      firebaseUid: uid,
      phone: phone || undefined,
      authEmail: email || undefined,
      name: (name || '').slice(0, 40),
    });
  } else if (phone && !user.phone) {
    user.phone = phone; // verified phone from the token fills an empty contact number
    await user.save();
  }
  return user;
}

/** Requires a signed-in, non-suspended app user. Sets req.user. */
async function requireUser(req, _res, next) {
  if (req.user) return next(); // already authenticated by an earlier router
  try {
    const token = bearer(req);
    if (!token) throw errors.unauthorized();
    const identity = await resolveIdentity(token);
    const user = await upsertUser(identity);
    if (user.status === 'suspended') throw errors.forbidden('Account suspended');
    req.user = user;
    next();
  } catch (err) {
    next(err);
  }
}

/** Same as requireUser but never fails; anonymous requests continue. */
async function optionalUser(req, res, next) {
  if (!bearer(req)) return next();
  return requireUser(req, res, (err) => next(err && err.status === 401 ? undefined : err));
}

/** Admin panel: JWT issued by POST /admin/login. */
function requireStaff(...roles) {
  const allowed = roles.length ? roles : ['admin', 'moderator'];
  return async (req, _res, next) => {
    try {
      const token = bearer(req);
      if (!token) throw errors.unauthorized();
      let payload;
      try {
        payload = jwt.verify(token, env.adminJwtSecret, { audience: 'aangan-admin' });
      } catch {
        throw errors.unauthorized('Invalid or expired admin session');
      }
      const user = await User.findById(payload.sub);
      if (!user || user.status !== 'active' || !allowed.includes(user.role)) throw errors.forbidden();
      req.staff = user;
      next();
    } catch (err) {
      next(err);
    }
  };
}

function signStaffToken(user) {
  return jwt.sign({ sub: String(user._id), role: user.role }, env.adminJwtSecret, {
    audience: 'aangan-admin',
    expiresIn: env.adminJwtTtl,
  });
}

module.exports = { requireUser, optionalUser, requireStaff, signStaffToken, upsertUser };
