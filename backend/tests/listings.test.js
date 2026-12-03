const { setup, teardown, api, auth, makeUser, listing } = require('./helpers');

const SELLER = '03001110000';
const BUYER = '03002220000';
const OTHER = '03003330000';

beforeAll(async () => {
  await setup('listings');
  await makeUser(SELLER, { name: 'Ahmed Seller' });
  await makeUser(BUYER, { name: 'Bilal Buyer', city: 'Karachi', interest: 'birds' });
  await makeUser(OTHER, { name: 'Other' });
});
afterAll(teardown);

const post = (body, phone = SELLER) => api().post('/api/v1/listings').set(auth(phone)).send(body);

describe('create', () => {
  test('publishes a valid listing with seller info and group', async () => {
    const res = await post(listing()).expect(201);
    expect(res.body.data).toMatchObject({ status: 'active', group: 'livestock', price: 85000, sellerVerified: false });
    expect(res.body.data.seller).toMatchObject({ name: 'Ahmed Seller', phone: '+923001110000' });
  });

  test('requires a photo to publish (sale)', async () => {
    const res = await post(listing({ photos: [] })).expect(400);
    expect(res.body.error.code).toBe('photo_required');
  });

  test('wanted posts do not need photos', async () => {
    await post(listing({ photos: [], type: 'wanted', title: 'Wanted: Kamori goat' })).expect(201);
  });

  test('rejects protected species (English and Urdu)', async () => {
    expect((await post(listing({ title: 'Peregrine falcon for sale', categoryKey: 'parrots' })).expect(400)).body.error.code).toBe('restricted_species');
    expect((await post(listing({ description: 'پہاڑی طوطا کا جوڑا', categoryKey: 'parrots' })).expect(400)).body.error.code).toBe('restricted_species');
  });

  test('rejects unknown category, bad price and bad city', async () => {
    expect((await post(listing({ categoryKey: 'dragons' })).expect(400)).body.error.code).toBe('unknown_category');
    await post(listing({ price: 0 })).expect(400);
    await post(listing({ city: 'Gotham 123!' })).expect(400);
  });

  test('drafts can be incomplete and are private', async () => {
    await post({ categoryKey: 'parrots', status: 'draft', title: 'Go' }).expect(201); // short titles ok in drafts
    const d = await post({ categoryKey: 'parrots', status: 'draft' }).expect(201);
    expect(d.body.data.status).toBe('draft');
    await api().get(`/api/v1/listings/${d.body.data.id}`).set(auth(BUYER)).expect(404);
    await api().get(`/api/v1/listings/${d.body.data.id}`).set(auth(SELLER)).expect(200);
    const mine = await api().get('/api/v1/listings/mine').set(auth(SELLER)).expect(200);
    expect(mine.body.data.some((l) => l.status === 'draft')).toBe(true);
  });
});

describe('search, filter, sort, paginate', () => {
  beforeAll(async () => {
    await post(listing({ title: 'Cockatiel pair hand tamed', categoryKey: 'parrots', breed: 'Cockatiel', price: 18000, city: 'Karachi' }));
    await post(listing({ title: 'Sahiwal cow second lactation', categoryKey: 'cows', breed: 'Sahiwal', price: 320000, city: 'Multan' }));
    await post(listing({ title: 'Zebra finches ten birds', categoryKey: 'finches', breed: 'Zebra Finch', price: 6000, city: 'Lahore' }));
  });

  const search = (q) => api().get('/api/v1/listings').query(q).set(auth(BUYER)).expect(200);

  test('text search by breed', async () => {
    const res = await search({ q: 'sahiwal' });
    expect(res.body.data).toHaveLength(1);
    expect(res.body.data[0].breed).toBe('Sahiwal');
  });

  test('filters combine', async () => {
    const res = await search({ group: 'livestock', maxPrice: 100000 });
    expect(res.body.data.length).toBeGreaterThan(0);
    expect(res.body.data.every((l) => l.group === 'livestock' && l.price <= 100000)).toBe(true);
    const city = await search({ city: 'Karachi' });
    expect(city.body.data.every((l) => l.city === 'Karachi')).toBe(true);
    const wanted = await search({ type: 'wanted' });
    expect(wanted.body.data.every((l) => l.type === 'wanted')).toBe(true);
  });

  test('sorts by price', async () => {
    const asc = (await search({ sort: 'price_asc' })).body.data.map((l) => l.price);
    expect(asc).toEqual([...asc].sort((a, b) => a - b));
    const desc = (await search({ sort: 'price_desc' })).body.data.map((l) => l.price);
    expect(desc).toEqual([...desc].sort((a, b) => b - a));
  });

  test('paginates with meta', async () => {
    const p1 = await search({ limit: 2, page: 1 });
    expect(p1.body.data).toHaveLength(2);
    expect(p1.body.meta).toMatchObject({ page: 1, limit: 2, hasMore: true });
    const p2 = await search({ limit: 2, page: 2 });
    expect(p2.body.data[0].id).not.toBe(p1.body.data[0].id);
  });

  test('drafts never appear in search', async () => {
    const all = await search({ limit: 50 });
    expect(all.body.data.every((l) => l.status === 'active')).toBe(true);
  });

  test('recommended prefers interest and city', async () => {
    const res = await api().get('/api/v1/listings/recommended').set(auth(BUYER)).expect(200);
    expect(res.body.data.length).toBeGreaterThan(0);
    expect(res.body.data.every((l) => l.group === 'birds')).toBe(true);
    expect(res.body.data[0].city).toBe('Karachi');
  });

  test('invalid query values are rejected', async () => {
    await api().get('/api/v1/listings').query({ sort: 'random' }).set(auth(BUYER)).expect(400);
  });
});

describe('edit, sold, delete & ownership', () => {
  let id;
  beforeAll(async () => {
    id = (await post(listing({ title: 'Teddy goat pair for sale' }))).body.data.id;
  });

  test('owner can edit', async () => {
    const res = await api().patch(`/api/v1/listings/${id}`).set(auth(SELLER)).send({ price: 99000 }).expect(200);
    expect(res.body.data.price).toBe(99000);
  });

  test('others cannot edit, sell or delete', async () => {
    await api().patch(`/api/v1/listings/${id}`).set(auth(OTHER)).send({ price: 1 }).expect(403);
    await api().post(`/api/v1/listings/${id}/sold`).set(auth(OTHER)).expect(403);
    await api().delete(`/api/v1/listings/${id}`).set(auth(OTHER)).expect(403);
  });

  test('edits are re-checked for restricted species', async () => {
    const res = await api().patch(`/api/v1/listings/${id}`).set(auth(SELLER)).send({ description: 'comes with a falcon' }).expect(400);
    expect(res.body.error.code).toBe('restricted_species');
  });

  test('mark as sold, then cannot edit', async () => {
    const res = await api().post(`/api/v1/listings/${id}/sold`).set(auth(SELLER)).expect(200);
    expect(res.body.data.status).toBe('sold');
    await api().patch(`/api/v1/listings/${id}`).set(auth(SELLER)).send({ price: 1 }).expect(400);
  });

  test('delete', async () => {
    await api().delete(`/api/v1/listings/${id}`).set(auth(SELLER)).expect(200);
    await api().get(`/api/v1/listings/${id}`).set(auth(SELLER)).expect(404);
  });

  test('malformed ids are 404', async () => {
    await api().get('/api/v1/listings/not-an-id').set(auth(BUYER)).expect(404);
  });
});

describe('saved, report, block', () => {
  let id;
  beforeAll(async () => {
    id = (await post(listing({ title: 'Nili-Ravi buffalo healthy', categoryKey: 'buffaloes', breed: 'Nili-Ravi', price: 450000 }))).body.data.id;
  });

  test('save / unsave is idempotent', async () => {
    await api().put(`/api/v1/saved/${id}`).set(auth(BUYER)).expect(200);
    await api().put(`/api/v1/saved/${id}`).set(auth(BUYER)).expect(200);
    const ids = await api().get('/api/v1/saved/ids').set(auth(BUYER)).expect(200);
    expect(ids.body.data).toEqual([id]);
    const saved = await api().get('/api/v1/saved').set(auth(BUYER)).expect(200);
    expect(saved.body.data[0]).toMatchObject({ id, saved: true });
    const detail = await api().get(`/api/v1/listings/${id}`).set(auth(BUYER)).expect(200);
    expect(detail.body.data.saved).toBe(true);
    await api().delete(`/api/v1/saved/${id}`).set(auth(BUYER)).expect(200);
    expect((await api().get('/api/v1/saved/ids').set(auth(BUYER))).body.data).toEqual([]);
  });

  test('report: valid reason, duplicates ok, not own listing', async () => {
    await api().post(`/api/v1/listings/${id}/report`).set(auth(BUYER)).send({ reason: 'scam', details: 'asks advance' }).expect(201);
    await api().post(`/api/v1/listings/${id}/report`).set(auth(BUYER)).send({ reason: 'scam' }).expect(201);
    await api().post(`/api/v1/listings/${id}/report`).set(auth(BUYER)).send({ reason: 'whatever' }).expect(400);
    await api().post(`/api/v1/listings/${id}/report`).set(auth(SELLER)).send({ reason: 'scam' }).expect(400);
  });

  test('blocking a seller hides their listings', async () => {
    const detail = await api().get(`/api/v1/listings/${id}`).set(auth(OTHER)).expect(200);
    const sellerId = detail.body.data.seller.id;
    await api().post(`/api/v1/users/${sellerId}/block`).set(auth(OTHER)).expect(200);
    const res = await api().get('/api/v1/listings').query({ limit: 50 }).set(auth(OTHER)).expect(200);
    expect(res.body.data.some((l) => l.seller.id === sellerId)).toBe(false);
  });
});
