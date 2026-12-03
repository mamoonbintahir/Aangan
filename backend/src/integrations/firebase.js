const { env } = require('../config/env');
const { logger } = require('../utils/logger');

let app = null;
let initTried = false;

/** Lazily initialises firebase-admin from FIREBASE_SERVICE_ACCOUNT_BASE64. */
function getFirebase() {
  if (initTried) return app;
  initTried = true;
  if (!env.firebaseServiceAccount) return null;
  try {
    const admin = require('firebase-admin');
    const creds = JSON.parse(Buffer.from(env.firebaseServiceAccount, 'base64').toString('utf8'));
    app = admin.initializeApp({ credential: admin.credential.cert(creds) });
    logger.info('Firebase Admin initialised');
  } catch (err) {
    logger.error({ err: err.message }, 'Firebase Admin initialisation failed');
    app = null;
  }
  return app;
}

/** Verifies a Firebase ID token. Returns { uid, phone }. */
async function verifyIdToken(token) {
  const fb = getFirebase();
  if (!fb) throw new Error('firebase_not_configured');
  const decoded = await fb.auth().verifyIdToken(token, true);
  return {
    uid: decoded.uid,
    phone: decoded.phone_number || null,
    email: decoded.email || null,
    name: decoded.name || null,
  };
}

async function deleteFirebaseUser(uid) {
  const fb = getFirebase();
  if (!fb || !uid) return;
  try {
    await fb.auth().deleteUser(uid);
  } catch (err) {
    if (err.code !== 'auth/user-not-found') logger.warn({ err: err.message }, 'Firebase user delete failed');
  }
}

/**
 * Sends a push notification to the given tokens. Returns tokens that are
 * no longer valid so the caller can remove them.
 */
async function sendPush(tokens, { title, body, data = {} }) {
  const fb = getFirebase();
  if (!fb || !tokens?.length) return { sent: 0, invalid: [] };
  const res = await fb.messaging().sendEachForMulticast({
    tokens,
    notification: { title, body },
    data: Object.fromEntries(Object.entries(data).map(([k, v]) => [k, String(v)])),
    android: { priority: 'high' },
  });
  const invalid = [];
  res.responses.forEach((r, i) => {
    const code = r.error?.code || '';
    if (code.includes('registration-token-not-registered') || code.includes('invalid-argument')) invalid.push(tokens[i]);
  });
  return { sent: res.successCount, invalid };
}

module.exports = { getFirebase, verifyIdToken, deleteFirebaseUser, sendPush };
