process.env.NODE_ENV = 'test';
process.env.AUTH_MODE = 'dev';
process.env.OPENAI_API_KEY = process.env.OPENAI_API_KEY_TEST || '';
process.env.GEMINI_API_KEY = '';
process.env.UPLOAD_DIR = process.env.UPLOAD_DIR || require('path').join(require('os').tmpdir(), 'aangan-test-uploads');

const mongoose = require('mongoose');
const request = require('supertest');
const bcrypt = require('bcryptjs');
const { connectDb } = require('../src/db');
const { createApp } = require('../src/app');
const { ensureSeedData, clearCatalogCache } = require('../src/services/catalog.service');
const { clearRestrictedCache } = require('../src/utils/restricted');

let app;

/** Each test file gets its own database so files can't interfere. */
async function setup(name) {
  const base = process.env.MONGODB_URI_TEST || 'mongodb://127.0.0.1:27017/aangan_test';
  const uri = base.replace(/\/([^/?]*)(\?|$)/, `/$1_${name}$2`);
  await connectDb(uri);
  await mongoose.connection.db.dropDatabase();
  await Promise.all(Object.values(mongoose.models).map((m) => m.syncIndexes()));
  clearCatalogCache();
  clearRestrictedCache();
  await ensureSeedData();
  app = createApp();
  return app;
}

async function teardown() {
  await mongoose.connection.db.dropDatabase();
  await mongoose.disconnect();
}

const api = () => request(app);
const auth = (phone = '03001234567') => ({ Authorization: `Bearer dev:${phone}` });

/** Signs a user in and completes onboarding. */
async function makeUser(phone = '03001234567', profile = {}) {
  await api().post('/api/v1/auth/session').set(auth(phone)).expect(200);
  const res = await api()
    .patch('/api/v1/me')
    .set(auth(phone))
    .send({ name: 'Test User', city: 'Lahore', interest: 'both', onboardingDone: true, ...profile })
    .expect(200);
  return res.body.data;
}

async function makeStaff(role = 'admin', email = `${role}@aangan.test`, password = 'correct-horse-battery') {
  const User = require('../src/models/User');
  await User.create({ email, name: role, role, passwordHash: await bcrypt.hash(password, 4) });
  const res = await api().post('/api/v1/admin/login').send({ email, password }).expect(200);
  return { Authorization: `Bearer ${res.body.data.token}` };
}

const PHOTO = 'https://res.cloudinary.com/demo/image/upload/sample.jpg';
const yearsAgo = (y) => new Date(Date.now() - y * 365.25 * 86400000).toISOString();
const animal = (over = {}) => ({ categoryKey: 'goats', sex: 'female', birthDate: yearsAgo(2), ...over });

const listing = (over = {}) => ({
  title: 'Beetal goat, healthy eater',
  categoryKey: 'goats',
  breed: 'Beetal',
  age: '1 year',
  quantity: 1,
  price: 85000,
  city: 'Lahore',
  description: 'Home raised.',
  photos: [PHOTO],
  type: 'sale',
  ...over,
});

/** Replaces global fetch with a router of fake responses. */
function mockFetch(handler) {
  const original = global.fetch;
  global.fetch = jest.fn(async (url, init) => {
    const r = await handler(String(url), init);
    if (r instanceof Error) throw r;
    const { status = 200, json, body, headers = {} } = r;
    return {
      ok: status >= 200 && status < 300,
      status,
      headers: { get: (k) => headers[String(k).toLowerCase()] ?? null },
      json: async () => json,
      text: async () => (json ? JSON.stringify(json) : String(body || '')),
      arrayBuffer: async () => Buffer.from(body || 'ID3fake-mp3'),
    };
  });
  return () => {
    global.fetch = original;
  };
}

module.exports = { setup, teardown, api, auth, makeUser, makeStaff, listing, mockFetch, PHOTO, animal, yearsAgo };
