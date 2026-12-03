const { setup, teardown, api, auth, makeUser, listing, animal } = require('./helpers');
const User = require('../src/models/User');
const Listing = require('../src/models/Listing');
const { Animal, Conversation } = require('../src/models');

beforeAll(() => setup('auth'));
afterAll(teardown);

describe('health & catalog', () => {
  test('GET /health reports db ok', async () => {
    const res = await api().get('/health').expect(200);
    expect(res.body.db).toBe(true);
  });
  test('catalog is public and seeded', async () => {
    const res = await api().get('/api/v1/catalog').expect(200);
    expect(res.body.data.categories.map((c) => c.key)).toEqual(expect.arrayContaining(['parrots', 'goats', 'buffaloes']));
    expect(res.body.data.cities).toContain('Karachi');
  });
  test('legal pages for Google Play are public', async () => {
    for (const p of ['/privacy', '/terms', '/account-deletion']) {
      const res = await api().get(p).expect(200).expect('Content-Type', /html/);
      expect(res.text).not.toContain('{{SUPPORT_EMAIL}}');
    }
    const del = await api().get('/account-deletion');
    expect(del.text).toMatch(/Delete my account/);
  });

  test('unknown route returns 404 json', async () => {
    const res = await api().get('/api/v1/nope').set(auth()).expect(404);
    expect(res.body.success).toBe(false);
  });
});

describe('authentication', () => {
  test('rejects missing and invalid tokens', async () => {
    await api().get('/api/v1/me').expect(401);
    await api().get('/api/v1/me').set({ Authorization: 'Bearer dev:12345' }).expect(401);
    await api().get('/api/v1/me').set({ Authorization: 'Bearer garbage' }).expect(503); // firebase not configured in tests
  });

  test('session creates the user once (normalised phone)', async () => {
    const a = await api().post('/api/v1/auth/session').set(auth('0333 1112222')).expect(200);
    expect(a.body.data.user.phone).toBe('+923331112222');
    expect(a.body.data.isNew).toBe(true);
    await api().post('/api/v1/auth/session').set(auth('+923331112222')).expect(200);
    expect(await User.countDocuments({ phone: '+923331112222' })).toBe(1);
  });

  test('suspended users are blocked', async () => {
    await makeUser('03004445555');
    await User.updateOne({ phone: '+923004445555' }, { status: 'suspended' });
    await api().get('/api/v1/me').set(auth('03004445555')).expect(403);
  });
});

describe('profile', () => {
  test('onboarding fields are saved and private fields hidden', async () => {
    const u = await makeUser('03001112233', { language: 'en' });
    expect(u).toMatchObject({ name: 'Test User', city: 'Lahore', interest: 'both', onboardingDone: true, language: 'en' });
    expect(u.passwordHash).toBeUndefined();
    expect(u.fcmTokens).toBeUndefined();
    expect(u.firebaseUid).toBeUndefined();
  });

  test('validation errors are reported per field', async () => {
    const res = await api().patch('/api/v1/me').set(auth('03001112233')).send({ name: 'A', city: '<script>1</script>' }).expect(400);
    expect(res.body.error.code).toBe('validation_error');
    expect(res.body.error.details.map((d) => d.path)).toEqual(expect.arrayContaining(['name', 'city']));
  });

  test('cannot escalate role via profile update', async () => {
    await api().patch('/api/v1/me').set(auth('03001112233')).send({ role: 'admin' }).expect(400);
    expect((await User.findOne({ phone: '+923001112233' })).role).toBe('user');
  });

  test('notification prefs and fcm token', async () => {
    const res = await api().patch('/api/v1/me').set(auth('03001112233')).send({ notificationPrefs: { weather: true } }).expect(200);
    expect(res.body.data.notificationPrefs).toEqual({ reminders: true, weather: true, market: false });
    await api().post('/api/v1/me/fcm-token').set(auth('03001112233')).send({ token: 'fcm-token-abcdefghijk' }).expect(200);
    const u = await User.findOne({ phone: '+923001112233' }).select('+fcmTokens');
    expect(u.fcmTokens).toContain('fcm-token-abcdefghijk');
  });

  test('contact phone can be set and is normalised', async () => {
    const res = await api().patch('/api/v1/me').set(auth('03001112233')).send({ phone: '0321 7654321' }).expect(200);
    expect(res.body.data.phone).toBe('+923217654321');
    await api().patch('/api/v1/me').set(auth('03001112233')).send({ phone: '12345' }).expect(400);
  });

  test('feedback', async () => {
    await api().post('/api/v1/feedback').set(auth('03001112233')).send({ message: 'Great app!' }).expect(201);
  });
});

describe('account deletion', () => {
  test('removes the user and all their data', async () => {
    const phone = '03007778888';
    await makeUser(phone);
    await api().post('/api/v1/listings').set(auth(phone)).send(listing()).expect(201);
    await api().post('/api/v1/animals').set(auth(phone)).send(animal({ categoryKey: 'parrots' })).expect(201);
    const conv = await api().post('/api/v1/ai/conversations').set(auth(phone)).send({}).expect(201);
    expect(conv.body.data.id).toBeTruthy();

    await api().delete('/api/v1/me').set(auth(phone)).expect(200);
    const user = await User.findOne({ phone: '+923007778888' });
    expect(user).toBeNull();
    expect(await Listing.countDocuments({ title: listing().title, city: 'Lahore', price: 85000 })).toBe(0);
    expect(await Animal.countDocuments({})).toBe(0);
    expect(await Conversation.countDocuments({})).toBe(0);
  });
});
