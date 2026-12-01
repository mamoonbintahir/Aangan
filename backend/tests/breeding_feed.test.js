const { setup, teardown, api, auth, makeUser, makeStaff, mockFetch, animal, yearsAgo, PHOTO } = require('./helpers');
const { env } = require('../src/config/env');
const { thi, heatStress, birdStatus, seasonFor, enrich } = require('../src/integrations/weather');
const { reproFor } = require('../src/data/reproduction');

const A = '03002223330';
const B = '03002223331';
const day = 86400000;
const daysAgo = (n) => new Date(Date.now() - n * day).toISOString();

beforeAll(async () => {
  await setup('breeding');
  await makeUser(A, { name: 'Amna Farm', city: 'Okara' });
  await makeUser(B, { name: 'Bilal' });
});
afterAll(teardown);
afterEach(() => {
  env.geminiApiKey = '';
});

describe('reproduction reference data', () => {
  test('species and breed figures', () => {
    expect(reproFor('goats')).toMatchObject({ kind: 'birth', days: 150 });
    expect(reproFor('buffaloes').days).toBe(310);
    expect(reproFor('cows').days).toBe(283);
    expect(reproFor('parrots', 'Budgerigar')).toMatchObject({ kind: 'clutch', days: 18 });
    expect(reproFor('parrots', 'Cockatiel').days).toBe(19);
    expect(reproFor('lovebirds').days).toBe(23);
    expect(reproFor('poultry').days).toBe(21);
    expect(reproFor('bulls')).toBeNull();
  });
  test('catalog exposes reproduction info', async () => {
    const cat = await api().get('/api/v1/catalog').expect(200);
    const goats = cat.body.data.categories.find((c) => c.key === 'goats');
    expect(goats.repro).toMatchObject({ kind: 'birth', days: 150, min: 145, max: 155 });
    const parrots = cat.body.data.categories.find((c) => c.key === 'parrots');
    expect(parrots.repro.breeds.Budgerigar.days).toBe(18);
  });
});

describe('livestock breeding (goat)', () => {
  let goatId;
  let recId;

  beforeAll(async () => {
    const g = await api().post('/api/v1/animals').set(auth(A)).send(animal({ name: 'Rani', breed: 'Beetal', birthDate: yearsAgo(3) })).expect(201);
    goatId = g.body.data.id;
  });

  test('only female animals can have breeding records', async () => {
    const male = await api().post('/api/v1/animals').set(auth(A)).send(animal({ sex: 'male', name: 'Sultan' })).expect(201);
    const res = await api().post(`/api/v1/animals/${male.body.data.id}/breeding`).set(auth(A)).send({ startDate: daysAgo(10) }).expect(400);
    expect(res.body.error.code).toBe('not_female');
  });

  test('cross by artificial insemination → expected kidding date = +150 days (145–155)', async () => {
    const start = daysAgo(100);
    const res = await api().post(`/api/v1/animals/${goatId}/breeding`).set(auth(A))
      .send({ startDate: start, method: 'ai', sireBreed: 'Beetal', semenCode: 'BT-2231' }).expect(201);
    recId = res.body.data.id;
    const r = res.body.data;
    expect(r).toMatchObject({ kind: 'birth', status: 'expecting', method: 'ai', semenCode: 'BT-2231', animalId: goatId });
    expect(Math.round((Date.parse(r.expectedDate) - Date.parse(start)) / day)).toBe(150);
    expect(Math.round((Date.parse(r.expectedMin) - Date.parse(start)) / day)).toBe(145);
    expect(Math.round((Date.parse(r.expectedMax) - Date.parse(start)) / day)).toBe(155);
    const up = await api().get('/api/v1/breeding/upcoming').set(auth(A)).expect(200);
    expect(up.body.data.map((x) => x.id)).toContain(recId);
  });

  test('future mating date rejected; delivery needs young count and sane numbers', async () => {
    await api().post(`/api/v1/animals/${goatId}/breeding`).set(auth(A)).send({ startDate: new Date(Date.now() + 5 * day).toISOString() }).expect(400);
    expect((await api().patch(`/api/v1/breeding/${recId}`).set(auth(A)).send({ status: 'done' }).expect(400)).body.error.code).toBe('young_required');
    expect((await api().patch(`/api/v1/breeding/${recId}`).set(auth(A)).send({ status: 'done', youngCount: 1, males: 2 }).expect(400)).body.error.code).toBe('bad_counts');
  });

  test('history: births count and average kids per birth', async () => {
    await api().patch(`/api/v1/breeding/${recId}`).set(auth(A)).send({ status: 'done', outcomeDate: daysAgo(0), youngCount: 2, males: 1, females: 1, photos: [PHOTO] }).expect(200);
    // two earlier kiddings
    await api().post(`/api/v1/animals/${goatId}/breeding`).set(auth(A)).send({ startDate: daysAgo(500), status: 'done', outcomeDate: daysAgo(350), youngCount: 1, sireName: 'Sultan' }).expect(201);
    await api().post(`/api/v1/animals/${goatId}/breeding`).set(auth(A)).send({ startDate: daysAgo(800), status: 'done', outcomeDate: daysAgo(650), youngCount: 3 }).expect(201);
    await api().post(`/api/v1/animals/${goatId}/breeding`).set(auth(A)).send({ startDate: daysAgo(900), status: 'failed' }).expect(201);
    const res = await api().get(`/api/v1/animals/${goatId}/breeding`).set(auth(A)).expect(200);
    expect(res.body.data.repro.days).toBe(150);
    expect(res.body.data.stats).toMatchObject({ kind: 'birth', completed: 3, failed: 1, totalYoung: 6, avgYoung: 2 });
    expect(res.body.data.records).toHaveLength(4);
    expect(res.body.data.records[0].photos).toEqual([PHOTO]);
  });

  test('records are private', async () => {
    await api().get(`/api/v1/animals/${goatId}/breeding`).set(auth(B)).expect(404);
    await api().patch(`/api/v1/breeding/${recId}`).set(auth(B)).send({ notes: 'x' }).expect(404);
    await api().delete(`/api/v1/breeding/${recId}`).set(auth(B)).expect(404);
  });
});

describe('bird clutches (budgie)', () => {
  test('expected hatch = +18 days; eggs average and hatch rate', async () => {
    const hen = await api().post('/api/v1/animals').set(auth(A)).send(animal({ categoryKey: 'parrots', breed: 'Budgerigar', name: 'Pari', birthDate: yearsAgo(1) })).expect(201);
    const id = hen.body.data.id;
    const start = daysAgo(5);
    const c1 = await api().post(`/api/v1/animals/${id}/breeding`).set(auth(A)).send({ startDate: start, eggs: 6 }).expect(201);
    expect(c1.body.data.kind).toBe('clutch');
    expect(Math.round((Date.parse(c1.body.data.expectedDate) - Date.parse(start)) / day)).toBe(18);
    expect((await api().patch(`/api/v1/breeding/${c1.body.data.id}`).set(auth(A)).send({ status: 'done', youngCount: 7 }).expect(400)).body.error.code).toBe('bad_counts');
    await api().patch(`/api/v1/breeding/${c1.body.data.id}`).set(auth(A)).send({ status: 'done', youngCount: 5, outcomeDate: daysAgo(0) }).expect(200);
    await api().post(`/api/v1/animals/${id}/breeding`).set(auth(A)).send({ startDate: daysAgo(90), eggs: 4, status: 'done', outcomeDate: daysAgo(72), youngCount: 3 }).expect(201);
    const res = await api().get(`/api/v1/animals/${id}/breeding`).set(auth(A)).expect(200);
    expect(res.body.data.stats).toMatchObject({ kind: 'clutch', completed: 2, avgEggs: 5, avgYoung: 4, hatchRate: 80 });
  });
});

describe('community feed', () => {
  let postId;
  let goatId;

  beforeAll(async () => {
    const g = await api().post('/api/v1/animals').set(auth(A)).send(animal({ name: 'Moti', breed: 'Teddy' })).expect(201);
    goatId = g.body.data.id;
    await api().post(`/api/v1/animals/${goatId}/breeding`).set(auth(A)).send({ startDate: daysAgo(300), status: 'done', outcomeDate: daysAgo(150), youngCount: 2 }).expect(201);
  });

  test('empty posts and protected wildlife are rejected', async () => {
    expect((await api().post('/api/v1/posts').set(auth(A)).send({}).expect(400)).body.error.code).toBe('empty_post');
    expect((await api().post('/api/v1/posts').set(auth(A)).send({ text: 'Selling a falcon chick' }).expect(400)).body.error.code).toBe('restricted_species');
  });

  test('share an animal from the collection (snapshot with breeding summary)', async () => {
    const res = await api().post('/api/v1/posts').set(auth(A)).send({ text: 'Meet Moti!', photos: [PHOTO], animalId: goatId }).expect(201);
    postId = res.body.data.id;
    expect(res.body.data).toMatchObject({ text: 'Meet Moti!', mine: true, likeCount: 0, author: { name: 'Amna Farm', city: 'Okara' } });
    expect(res.body.data.animal).toMatchObject({ name: 'Moti', breed: 'Teddy', categoryKey: 'goats', births: 1, avgYoung: 2 });
    // cannot share someone else's animal
    await api().post('/api/v1/posts').set(auth(B)).send({ animalId: goatId }).expect(400);
  });

  test('feed, likes (idempotent) and comments with counters', async () => {
    const feed = await api().get('/api/v1/feed').set(auth(B)).expect(200);
    expect(feed.body.data[0]).toMatchObject({ id: postId, mine: false, likedByMe: false });
    expect((await api().put(`/api/v1/posts/${postId}/like`).set(auth(B)).expect(200)).body.data.likeCount).toBe(1);
    expect((await api().put(`/api/v1/posts/${postId}/like`).set(auth(B)).expect(200)).body.data.likeCount).toBe(1);
    const c = await api().post(`/api/v1/posts/${postId}/comments`).set(auth(B)).send({ text: 'Mashallah, very healthy!' }).expect(201);
    expect(c.body.data).toMatchObject({ mine: true, author: { name: 'Bilal' } });
    const detail = await api().get(`/api/v1/posts/${postId}`).set(auth(B)).expect(200);
    expect(detail.body.data).toMatchObject({ likeCount: 1, commentCount: 1, likedByMe: true });
    const list = await api().get(`/api/v1/posts/${postId}/comments`).set(auth(A)).expect(200);
    expect(list.body.data[0]).toMatchObject({ text: 'Mashallah, very healthy!', mine: false });
    await api().delete(`/api/v1/comments/${c.body.data.id}`).set(auth(A)).expect(404); // not the author
    await api().delete(`/api/v1/comments/${c.body.data.id}`).set(auth(B)).expect(200);
    expect((await api().delete(`/api/v1/posts/${postId}/like`).set(auth(B)).expect(200)).body.data.likeCount).toBe(0);
    expect((await api().get(`/api/v1/posts/${postId}`).set(auth(B))).body.data.commentCount).toBe(0);
  });

  test('report → admin removes the post; blocked authors are hidden', async () => {
    await api().post(`/api/v1/posts/${postId}/report`).set(auth(A)).send({ reason: 'offensive' }).expect(400); // own post
    await api().post(`/api/v1/posts/${postId}/report`).set(auth(B)).send({ reason: 'offensive' }).expect(201);
    const admin = await makeStaff('admin');
    const q = await api().get('/api/v1/admin/reports').set(admin).expect(200);
    const r = q.body.data.find((x) => x.targetType === 'post');
    expect(r.target.title).toBe('Meet Moti!');
    await api().patch(`/api/v1/admin/reports/${r.id}`).set(admin).send({ status: 'actioned', removeContent: true }).expect(200);
    await api().get(`/api/v1/posts/${postId}`).set(auth(B)).expect(404);
    const posts = await api().get('/api/v1/admin/posts').set(admin).expect(200);
    expect(posts.body.data[0]).toMatchObject({ status: 'removed', reportCount: 1 });

    const p2 = await api().post('/api/v1/posts').set(auth(A)).send({ text: 'Another one' }).expect(201);
    const authorId = p2.body.data.author.id;
    await api().post(`/api/v1/users/${authorId}/block`).set(auth(B)).expect(200);
    expect((await api().get('/api/v1/feed').set(auth(B))).body.data).toHaveLength(0);
    await api().delete(`/api/v1/posts/${p2.body.data.id}`).set(auth(A)).expect(200);
  });
});

describe('seasonal weather', () => {
  test('THI and heat-stress bands, bird comfort and seasons', () => {
    expect(thi(20, 50)).toBeCloseTo(65.3, 0);
    expect(heatStress(thi(20, 50))).toBe('none');
    expect(heatStress(thi(34, 75))).toBe('moderate'); // humid monsoon day
    expect(heatStress(thi(42, 40))).toBe('severe');
    expect(birdStatus(41, 30)).toBe('danger');
    expect(birdStatus(36, 25)).toBe('hot');
    expect(birdStatus(18, 4)).toBe('cold');
    expect(seasonFor('2026-05-10')).toBe('summer');
    expect(seasonFor('2026-08-10')).toBe('monsoon');
    expect(seasonFor('2026-10-10')).toBe('autumn');
    expect(seasonFor('2026-01-10')).toBe('winter');
  });

  test('humid heat triggers the heat tip even below 38 °C', () => {
    const w = enrich({ tempC: 33, humidity: 80, condition: 'cloudy', days: [{ date: '2026-08-01', maxC: 35, minC: 28, condition: 'cloudy', rhMean: 80 }] }, new Date('2026-08-01'));
    expect(w.season).toBe('monsoon');
    expect(w.heatStress).toBe('moderate');
    expect(w.tip).toBe('heat');
  });
});

describe('Gemini (free tier) provider', () => {
  test('chat uses systemInstruction, history and inline image bytes', async () => {
    env.geminiApiKey = 'g-test';
    const conv = await api().post('/api/v1/ai/conversations').set(auth(A)).send({}).expect(201);
    let body;
    const restore = mockFetch((url, init) => {
      if (url.includes('generativelanguage')) {
        expect(init.headers['x-goog-api-key']).toBe('g-test');
        body = JSON.parse(init.body);
        return { json: { candidates: [{ content: { parts: [{ text: 'Give shade and clean water.' }] } }] } };
      }
      if (url.startsWith(PHOTO)) return { body: 'fake-jpeg-bytes' };
      return { status: 404 };
    });
    const res = await api().post(`/api/v1/ai/conversations/${conv.body.data.id}/messages`).set(auth(A))
      .send({ text: 'Is my goat ok?', imageUrl: PHOTO, lang: 'en' }).expect(200);
    restore();
    expect(res.body.data.source).toBe('ai');
    expect(res.body.data.conversation.messages.at(-1).text).toBe('Give shade and clean water.');
    expect(body.systemInstruction.parts[0].text).toMatch(/Never prescribe/);
    expect(body.contents.at(-1).parts[1].inlineData.data).toBe(Buffer.from('fake-jpeg-bytes').toString('base64'));
    const status = await api().get('/api/v1/ai/status').set(auth(A)).expect(200);
    expect(status.body.data).toMatchObject({ provider: 'gemini', chat: true, voice: true, speech: false });
  });

  test('speech-to-text via Gemini', async () => {
    env.geminiApiKey = 'g-test';
    const restore = mockFetch(() => ({ json: { candidates: [{ content: { parts: [{ text: 'بکری کو کیا کھلاؤں؟' }] } }] } }));
    const res = await api().post('/api/v1/ai/transcribe').set(auth(A)).attach('file', Buffer.from('RIFFfake'), 'q.wav').expect(200);
    restore();
    expect(res.body.data.text).toBe('بکری کو کیا کھلاؤں؟');
  });
});

describe('free-hosting cron endpoint', () => {
  test('hidden without the secret; runs with it', async () => {
    await api().post('/internal/cron/daily').expect(404);
    env.cronSecret = 'cron-secret-1';
    await api().post('/internal/cron/daily').set('x-cron-secret', 'wrong').expect(404);
    const res = await api().post('/internal/cron/daily').set('x-cron-secret', 'cron-secret-1').expect(200);
    expect(res.body).toMatchObject({ ok: true, weatherAlerts: 0 });
    env.cronSecret = '';
  });
});

describe('account deletion cleans community data', () => {
  test('likes and comments counters stay correct for others', async () => {
    const p = await api().post('/api/v1/posts').set(auth(A)).send({ text: 'Counters' }).expect(201);
    const C = '03002223339';
    await makeUser(C);
    await api().put(`/api/v1/posts/${p.body.data.id}/like`).set(auth(C)).expect(200);
    await api().post(`/api/v1/posts/${p.body.data.id}/comments`).set(auth(C)).send({ text: 'Nice' }).expect(201);
    await api().delete('/api/v1/me').set(auth(C)).expect(200);
    const after = await api().get(`/api/v1/posts/${p.body.data.id}`).set(auth(A)).expect(200);
    expect(after.body.data).toMatchObject({ likeCount: 0, commentCount: 0 });
  });
});
