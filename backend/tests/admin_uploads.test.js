const fs = require('fs');
const { setup, teardown, api, auth, makeUser, makeStaff, listing } = require('./helpers');

const SELLER = '03009990000';
const REPORTER = '03009991111';
let admin;
let moderator;

// 1×1 PNG
const PNG = Buffer.from('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNkYAAAAAYAAjCB0C8AAAAASUVORK5CYII=', 'base64');

beforeAll(async () => {
  await setup('admin');
  await makeUser(SELLER, { name: 'Seller' });
  await makeUser(REPORTER, { name: 'Reporter' });
  admin = await makeStaff('admin');
  moderator = await makeStaff('moderator');
});
afterAll(teardown);

describe('admin auth', () => {
  test('wrong password and app tokens are rejected', async () => {
    await api().post('/api/v1/admin/login').send({ email: 'admin@aangan.test', password: 'nope' }).expect(401);
    await api().get('/api/v1/admin/stats').set(auth(SELLER)).expect(401);
    await api().get('/api/v1/admin/stats').expect(401);
  });
  test('admin and moderator can see stats', async () => {
    const res = await api().get('/api/v1/admin/stats').set(admin).expect(200);
    expect(res.body.data.users).toBe(2);
    await api().get('/api/v1/admin/stats').set(moderator).expect(200);
  });
  test('moderators cannot change admin-only settings', async () => {
    await api().get('/api/v1/admin/ai-config').set(moderator).expect(403);
    await api().put('/api/v1/admin/restricted-keywords').set(moderator).send({ keywords: ['x1'] }).expect(403);
  });
});

describe('moderation', () => {
  let listingId;
  let sellerId;

  beforeAll(async () => {
    const res = await api().post('/api/v1/listings').set(auth(SELLER)).send(listing()).expect(201);
    listingId = res.body.data.id;
    sellerId = res.body.data.seller.id;
    await api().post(`/api/v1/listings/${listingId}/report`).set(auth(REPORTER)).send({ reason: 'scam' }).expect(201);
  });

  test('reports queue shows the listing; actioning can remove it', async () => {
    const q = await api().get('/api/v1/admin/reports').set(moderator).expect(200);
    expect(q.body.data).toHaveLength(1);
    expect(q.body.data[0]).toMatchObject({ reason: 'scam', target: expect.objectContaining({ title: listing().title }) });
    await api().patch(`/api/v1/admin/reports/${q.body.data[0].id}`).set(moderator).send({ status: 'actioned', removeListing: true }).expect(200);
    await api().get(`/api/v1/listings/${listingId}`).set(auth(REPORTER)).expect(404);
    expect((await api().get('/api/v1/admin/reports').set(admin)).body.data).toHaveLength(0);
  });

  test('restore a listing', async () => {
    await api().patch(`/api/v1/admin/listings/${listingId}`).set(admin).send({ status: 'active' }).expect(200);
    await api().get(`/api/v1/listings/${listingId}`).set(auth(REPORTER)).expect(200);
    const list = await api().get('/api/v1/admin/listings').query({ reported: 'true' }).set(admin).expect(200);
    expect(list.body.data[0].reportCount).toBe(1);
  });

  test('suspending a user blocks the app and hides their listings', async () => {
    const users = await api().get('/api/v1/admin/users').query({ q: 'Seller' }).set(admin).expect(200);
    expect(users.body.data[0].id).toBe(sellerId);
    await api().patch(`/api/v1/admin/users/${sellerId}`).set(moderator).send({ role: 'admin' }).expect(403);
    await api().patch(`/api/v1/admin/users/${sellerId}`).set(moderator).send({ status: 'suspended' }).expect(200);
    await api().get('/api/v1/me').set(auth(SELLER)).expect(403);
    await api().get(`/api/v1/listings/${listingId}`).set(auth(REPORTER)).expect(404);
  });
});

describe('catalog & AI settings', () => {
  test('add a category; it appears in the public catalog', async () => {
    await api().post('/api/v1/admin/categories').set(admin)
      .send({ key: 'ducks', group: 'birds', en: 'Ducks', ur: 'بطخیں', emoji: '🦆', breeds: ['Pekin'] }).expect(201);
    const cat = await api().get('/api/v1/catalog').expect(200);
    expect(cat.body.data.categories.map((c) => c.key)).toContain('ducks');
    await api().post('/api/v1/admin/categories').set(admin).send({ key: 'ducks', group: 'birds', en: 'Dup', ur: 'x' }).expect(409);
  });

  test('restricted keywords are admin-managed and enforced', async () => {
    await api().put('/api/v1/admin/restricted-keywords').set(admin).send({ keywords: ['falcon', 'peacock'] }).expect(200);
    const res = await api().post('/api/v1/listings').set(auth(REPORTER)).send(listing({ title: 'Peacock pair for sale', categoryKey: 'ducks' })).expect(400);
    expect(res.body.error.code).toBe('restricted_species');
  });

  test('AI config and knowledge base', async () => {
    const cfg = await api().put('/api/v1/admin/ai-config').set(admin).send({ temperature: 0.2, extraInstructions: 'Be brief' }).expect(200);
    expect(cfg.body.data).toMatchObject({ temperature: 0.2, extraInstructions: 'Be brief' });
    await api().put('/api/v1/admin/ai-config').set(admin).send({ hack: true }).expect(400);
    const k = await api().post('/api/v1/admin/knowledge').set(admin).send({ title: 'Goat heat care', body: 'Provide shade and water.', categories: ['goats'] }).expect(201);
    await api().patch(`/api/v1/admin/knowledge/${k.body.data.id}`).set(admin).send({ status: 'draft' }).expect(200);
    expect((await api().get('/api/v1/admin/knowledge').set(admin)).body.data).toHaveLength(1);
    await api().delete(`/api/v1/admin/knowledge/${k.body.data.id}`).set(admin).expect(200);
  });

  test('feedback list', async () => {
    await api().post('/api/v1/feedback').set(auth(REPORTER)).send({ message: 'Please add ducks' }).expect(201);
    const f = await api().get('/api/v1/admin/feedback').set(moderator).expect(200);
    expect(f.body.data[0]).toMatchObject({ message: 'Please add ducks', status: 'new' });
    await api().patch(`/api/v1/admin/feedback/${f.body.data[0].id}`).set(moderator).send({ status: 'read' }).expect(200);
  });
});

describe('uploads', () => {
  test('stores a real image locally and serves it', async () => {
    const res = await api().post('/api/v1/uploads/image').query({ folder: 'listings' }).set(auth(REPORTER))
      .attach('file', PNG, 'photo.png').expect(201);
    const url = res.body.data.url;
    expect(url).toMatch(/\/uploads\/listings\/.+\.png$/);
    const path = new URL(url).pathname;
    await api().get(path).expect(200).expect('Content-Type', /png/);
  });

  test('rejects non-images even with an image filename', async () => {
    const res = await api().post('/api/v1/uploads/image').set(auth(REPORTER))
      .attach('file', Buffer.from('<?php echo 1; ?>'), { filename: 'evil.jpg', contentType: 'image/jpeg' }).expect(400);
    expect(res.body.error.code).toBe('unsupported_image');
  });

  test('requires a file and a signed-in user', async () => {
    await api().post('/api/v1/uploads/image').set(auth(REPORTER)).expect(400);
    await api().post('/api/v1/uploads/image').attach('file', PNG, 'p.png').expect(401);
  });

  afterAll(() => fs.rmSync(process.env.UPLOAD_DIR, { recursive: true, force: true }));
});
