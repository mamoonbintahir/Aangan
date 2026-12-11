const { setup, teardown, api, auth, makeUser, mockFetch } = require('./helpers');
const { env } = require('../src/config/env');

beforeAll(() => setup('planner_image'));
afterAll(teardown);

const prompt = 'Realistic photo of a walk-in bird aviary for budgerigars, no people, no text';

describe('Planner sample pictures', () => {
  test('redirects to the free keyless image service by default', async () => {
    const res = await api().get('/api/v1/planner/image').query({ prompt, seed: 7 }).expect(302);
    expect(res.headers.location).toContain('image.pollinations.ai/prompt/');
    expect(res.headers.location).toContain('seed=7');
    expect(res.headers.location).toContain('nologo=true');
  });

  test('rejects missing or huge prompts', async () => {
    await api().get('/api/v1/planner/image').query({ prompt: 'x' }).expect(400);
    await api().get('/api/v1/planner/image').query({ prompt: 'a'.repeat(600) }).expect(400);
  });

  test('with a free key the server fetches the image itself', async () => {
    env.pollinationsKey = 'pk_test';
    let auth0 = null;
    const restore = mockFetch((url, opts) => {
      auth0 = opts?.headers?.Authorization;
      return { status: 200, headers: { 'content-type': 'image/jpeg' }, body: Buffer.from([0xff, 0xd8, 0xff]) };
    });
    const res = await api().get('/api/v1/planner/image').query({ prompt }).expect(200);
    expect(res.headers['content-type']).toBe('image/jpeg');
    expect(auth0).toBe('Bearer pk_test');
    restore();
    env.pollinationsKey = '';
  });

  test('planner accepts setup type and breed', async () => {
    await makeUser('03007778899');
    const res = await api().post('/api/v1/planner/generate').set(auth('03007778899')).send({
      categoryKey: 'parrots', lengthFt: 10, widthFt: 6, heightFt: 8, indoor: true, city: 'Lahore',
      setupType: 'cage_rack', breed: 'Budgerigar', lang: 'en',
    }).expect(200);
    expect(res.body.data.input.setupType).toBe('cage_rack');
    expect(res.body.data.input.breed).toBe('Budgerigar');
    await api().post('/api/v1/planner/generate').set(auth('03007778899')).send({
      categoryKey: 'parrots', lengthFt: 10, widthFt: 6, indoor: true, city: 'Lahore', setupType: 'spaceship',
    }).expect(400);
  });
});
