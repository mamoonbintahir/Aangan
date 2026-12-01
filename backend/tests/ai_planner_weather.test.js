const { setup, teardown, api, auth, makeUser, mockFetch, animal } = require('./helpers');
const { env } = require('../src/config/env');
const { WeatherCache } = require('../src/models');

const U = '03007770000';
const STRANGER = '03008880000';

const openMeteo = (max = 41, code = 0) => ({
  current: { temperature_2m: max - 2, relative_humidity_2m: 35, weather_code: code },
  daily: {
    time: ['2026-06-01', '2026-06-02', '2026-06-03', '2026-06-04', '2026-06-05', '2026-06-06', '2026-06-07'],
    weather_code: [code, 1, 2, 3, 61, 0, 0],
    temperature_2m_max: [max, max, max - 1, 35, 33, 34, 36],
    temperature_2m_min: [29, 28, 27, 26, 25, 26, 27],
  },
});

beforeAll(async () => {
  await setup('ai');
  await makeUser(U, { city: 'Multan', language: 'en' });
  await makeUser(STRANGER);
});
afterAll(teardown);
afterEach(() => {
  env.openaiApiKey = '';
});

describe('weather', () => {
  test('fetches Open-Meteo, maps it and caches it', async () => {
    const restore = mockFetch((url) => (url.includes('open-meteo') ? { json: openMeteo(42) } : { status: 404 }));
    const res = await api().get('/api/v1/weather').set(auth(U)).expect(200);
    expect(res.body.data).toMatchObject({ city: 'Multan', tempC: 40, condition: 'sunny', tip: 'heat' });
    expect(res.body.data.days).toHaveLength(7);
    await api().get('/api/v1/weather').query({ city: 'Multan' }).set(auth(U)).expect(200);
    expect(global.fetch).toHaveBeenCalledTimes(1); // second call served from cache
    restore();
  });

  test('falls back to MET Norway when Open-Meteo fails', async () => {
    const t0 = '2026-06-01T00:00:00Z';
    const series = Array.from({ length: 30 }, (_, i) => ({
      time: new Date(Date.parse(t0) + i * 6 * 3600000).toISOString(),
      data: {
        instant: { details: { air_temperature: 30 + (i % 4) * 3, relative_humidity: 40 } },
        next_6_hours: { summary: { symbol_code: i === 5 ? 'rainshowers_day' : 'clearsky_day' } },
      },
    }));
    const restore = mockFetch((url, init) => {
      if (url.includes('open-meteo')) return { status: 503 };
      if (url.includes('met.no')) {
        expect(init.headers['User-Agent']).toMatch(/Aangan/);
        return { json: { properties: { timeseries: series } } };
      }
      return { status: 404 };
    });
    const res = await api().get('/api/v1/weather').query({ city: 'Lahore' }).set(auth(U)).expect(200);
    restore();
    expect(res.body.data).toMatchObject({ city: 'Lahore', source: 'met.no', tempC: 30 });
    expect(res.body.data.days.length).toBeGreaterThan(3);
    expect(res.body.data.days.some((d) => d.condition === 'rain')).toBe(true);
  });

  test('serves stale cache when provider fails, 503 when nothing cached', async () => {
    await WeatherCache.updateOne({ city: 'Multan' }, { fetchedAt: new Date(0) });
    const restore = mockFetch(() => new Error('network down'));
    const stale = await api().get('/api/v1/weather').query({ city: 'Multan' }).set(auth(U)).expect(200);
    expect(stale.body.data.stale).toBe(true);
    const none = await api().get('/api/v1/weather').query({ city: 'Quetta' }).set(auth(U)).expect(503);
    expect(none.body.error.code).toBe('weather_unavailable');
    restore();
  });

  test('unknown city', async () => {
    await api().get('/api/v1/weather').query({ city: 'Narnia' }).set(auth(U)).expect(400);
  });
});

describe('weather alerts job', () => {
  test('sends once per day, only to opted-in users in a city with a tip, in their language', async () => {
    const User = require('../src/models/User');
    const { sendWeatherAlerts } = require('../src/jobs/weatherAlerts');
    await makeUser('03001231231', { city: 'Jacobabad', language: 'en', notificationPrefs: { weather: true } });
    await makeUser('03001231232', { city: 'Jacobabad', notificationPrefs: { weather: false } });
    await User.updateMany({ city: 'Jacobabad' }, { $set: { fcmTokens: ['tok-1234567890'] } });
    const restore = mockFetch(() => ({ json: openMeteo(46) }));
    const pushes = [];
    const push = async (tokens, msg) => {
      pushes.push(msg);
      return { sent: 1, invalid: [] };
    };
    expect(await sendWeatherAlerts({ push })).toBe(1);
    expect(pushes[0]).toMatchObject({ title: 'Hot days ahead', data: { type: 'weather', tip: 'heat' } });
    expect(await sendWeatherAlerts({ push })).toBe(0); // not twice a day
    restore();
  });
});

describe('AI conversations', () => {
  let convId;

  test('works without an AI key (fallback) and flags urgent questions', async () => {
    const c = await api().post('/api/v1/ai/conversations').set(auth(U)).send({}).expect(201);
    convId = c.body.data.id;
    const res = await api().post(`/api/v1/ai/conversations/${convId}/messages`).set(auth(U))
      .send({ text: 'My goat is bleeding from the leg', lang: 'en' }).expect(200);
    expect(res.body.data.source).toBe('fallback');
    const msgs = res.body.data.conversation.messages;
    expect(msgs).toHaveLength(2);
    expect(msgs[1]).toMatchObject({ role: 'assistant', urgent: true });
    expect(msgs[1].text).toMatch(/veterinarian/);
    expect(res.body.data.conversation.title).toMatch(/goat is bleeding/);
  });

  test('uses OpenAI when configured, sends safety prompt + history, parses [URGENT]', async () => {
    env.openaiApiKey = 'sk-test';
    let captured;
    const restore = mockFetch((url, init) => {
      if (url.includes('/chat/completions')) {
        captured = JSON.parse(init.body);
        return { json: { choices: [{ message: { content: '[URGENT] Please call a vet now. Keep her calm and in shade.' } }] } };
      }
      return { status: 404 };
    });
    const res = await api().post(`/api/v1/ai/conversations/${convId}/messages`).set(auth(U))
      .send({ text: 'She also stopped eating', lang: 'en' }).expect(200);
    restore();
    expect(res.body.data.source).toBe('ai');
    const last = res.body.data.conversation.messages.at(-1);
    expect(last).toMatchObject({ urgent: true, text: 'Please call a vet now. Keep her calm and in shade.' });
    expect(captured.messages[0].role).toBe('system');
    expect(captured.messages[0].content).toMatch(/Never prescribe/);
    expect(captured.messages[0].content).toMatch(/Multan/);
    expect(captured.messages.filter((m) => m.role === 'user')).toHaveLength(2); // history included
  });

  test('provider failure falls back gracefully', async () => {
    env.openaiApiKey = 'sk-test';
    const restore = mockFetch(() => ({ status: 500, json: { error: 'boom' } }));
    const res = await api().post(`/api/v1/ai/conversations/${convId}/messages`).set(auth(U)).send({ text: 'What should I feed?' }).expect(200);
    restore();
    expect(res.body.data.source).toBe('fallback');
  });

  test('conversation list, privacy and delete', async () => {
    const list = await api().get('/api/v1/ai/conversations').set(auth(U)).expect(200);
    expect(list.body.data[0]).toMatchObject({ id: convId, messageCount: 6 });
    expect(list.body.data[0].messages).toBeUndefined();
    await api().get(`/api/v1/ai/conversations/${convId}`).set(auth(STRANGER)).expect(404);
    await api().post(`/api/v1/ai/conversations/${convId}/messages`).set(auth(STRANGER)).send({ text: 'hi' }).expect(404);
    await api().delete(`/api/v1/ai/conversations/${convId}`).set(auth(U)).expect(200);
    await api().get(`/api/v1/ai/conversations/${convId}`).set(auth(U)).expect(404);
  });

  test('conversation linked to an animal passes animal context', async () => {
    const a = await api().post('/api/v1/animals').set(auth(U)).send(animal({ breed: 'Beetal', quantity: 2, sex: 'mixed' })).expect(201);
    await api().post('/api/v1/ai/conversations').set(auth(STRANGER)).send({ animalId: a.body.data.id }).expect(400);
    const c = await api().post('/api/v1/ai/conversations').set(auth(U)).send({ animalId: a.body.data.id }).expect(201);
    env.openaiApiKey = 'sk-test';
    let sys;
    const restore = mockFetch((url, init) => {
      sys = JSON.parse(init.body).messages[0].content;
      return { json: { choices: [{ message: { content: 'ok' } }] } };
    });
    await api().post(`/api/v1/ai/conversations/${c.body.data.id}/messages`).set(auth(U)).send({ text: 'How much space?' }).expect(200);
    restore();
    expect(sys).toMatch(/2 × Goats, breed: Beetal/);
  });

  test('voice endpoints report unavailable without a key, work with one', async () => {
    await api().post('/api/v1/ai/speech').set(auth(U)).send({ text: 'سلام' }).expect(503);
    await api().post('/api/v1/ai/transcribe').set(auth(U)).attach('file', Buffer.from('fake-audio'), 'a.m4a').expect(503);
    env.openaiApiKey = 'sk-test';
    const restore = mockFetch((url) => {
      if (url.includes('/audio/transcriptions')) return { json: { text: 'گرمی میں کیا کروں؟' } };
      if (url.includes('/audio/speech')) return { body: 'ID3-mp3-bytes' };
      return { status: 404 };
    });
    const t = await api().post('/api/v1/ai/transcribe').set(auth(U)).attach('file', Buffer.from('fake-audio'), 'a.m4a').expect(200);
    expect(t.body.data.text).toBe('گرمی میں کیا کروں؟');
    const s = await api().post('/api/v1/ai/speech').set(auth(U)).send({ text: 'سلام' }).expect(200);
    expect(s.headers['content-type']).toMatch(/audio\/mpeg/);
    restore();
  });

  test('status endpoint', async () => {
    const res = await api().get('/api/v1/ai/status').set(auth(U)).expect(200);
    expect(res.body.data).toEqual({ provider: null, chat: false, voice: false, speech: false, vision: false });
  });
});

describe('listing assistant', () => {
  test('template never invents health/vaccination/pedigree claims', async () => {
    const res = await api().post('/api/v1/ai/listing-assistant').set(auth(U))
      .send({ title: 'Beetal goat', categoryKey: 'goats', breed: 'Beetal', lang: 'en' }).expect(200);
    const text = res.body.data.text.toLowerCase();
    for (const banned of ['vaccinat', 'healthy', 'pure', 'pedigree', 'certified']) expect(text).not.toContain(banned);
    expect(text).toContain('beetal');
    expect(text).toContain('as stated by seller');
  });
});

describe('space planner', () => {
  const input = { categoryKey: 'lovebirds', lengthFt: 6, widthFt: 4, indoor: true, city: 'Multan', lang: 'en' };

  test('rule-based plan without AI', async () => {
    const restore = mockFetch(() => ({ json: openMeteo(42) }));
    const res = await api().post('/api/v1/planner/generate').set(auth(U)).send(input).expect(200);
    restore();
    expect(res.body.data.plan.source).toBe('rules');
    expect(res.body.data.plan.zones.map((z) => z.key)).toContain('zone_perching');
    expect(res.body.data.plan.improvements.join(' ')).toMatch(/height/i);
  });

  test('AI plan is validated; invalid AI output falls back to rules', async () => {
    env.openaiApiKey = 'sk-test';
    let restore = mockFetch((url) => (url.includes('chat') ? {
      json: { choices: [{ message: { content: JSON.stringify({
        zones: [{ key: 'zone_perching', share: 0.6 }, { key: 'zone_feed_water', share: 0.4 }],
        ventilation: ['Cross ventilation'], shade: ['Avoid sun'], weather: ['Hot'], welfare: ['No crowding'], improvements: ['Add perches'],
      }) } }] },
    } : { json: openMeteo() }));
    const ok1 = await api().post('/api/v1/planner/generate').set(auth(U)).send(input).expect(200);
    restore();
    expect(ok1.body.data.plan).toMatchObject({ source: 'ai', ventilation: ['Cross ventilation'] });

    restore = mockFetch((url) => (url.includes('chat') ? { json: { choices: [{ message: { content: 'not json' } }] } } : { json: openMeteo() }));
    const ok2 = await api().post('/api/v1/planner/generate').set(auth(U)).send(input).expect(200);
    restore();
    expect(ok2.body.data.plan.source).toBe('rules');
  });

  test('validation', async () => {
    await api().post('/api/v1/planner/generate').set(auth(U)).send({ ...input, lengthFt: -1 }).expect(400);
    await api().post('/api/v1/planner/generate').set(auth(U)).send({ ...input, categoryKey: 'yeti' }).expect(400);
  });

  test('save, list, get, delete designs (private)', async () => {
    const restore = mockFetch(() => new Error('offline')); // weather down: still works
    const gen = await api().post('/api/v1/planner/generate').set(auth(U)).send(input).expect(200);
    restore();
    const saved = await api().post('/api/v1/planner/designs').set(auth(U)).send(gen.body.data).expect(201);
    const id = saved.body.data.id;
    expect((await api().get('/api/v1/planner/designs').set(auth(U))).body.data).toHaveLength(1);
    await api().get(`/api/v1/planner/designs/${id}`).set(auth(U)).expect(200);
    await api().get(`/api/v1/planner/designs/${id}`).set(auth(STRANGER)).expect(404);
    await api().delete(`/api/v1/planner/designs/${id}`).set(auth(STRANGER)).expect(404);
    await api().delete(`/api/v1/planner/designs/${id}`).set(auth(U)).expect(200);
  });
});
