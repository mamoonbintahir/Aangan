const { setup, teardown, api, auth, makeUser, yearsAgo } = require('./helpers');
const { Reminder } = require('../src/models');
const User = require('../src/models/User');
const { dispatchDueReminders } = require('../src/jobs/reminders');

const OWNER = '03005550000';
const STRANGER = '03006660000';

beforeAll(async () => {
  await setup('animals');
  await makeUser(OWNER);
  await makeUser(STRANGER);
});
afterAll(teardown);

describe('My Animals', () => {
  let id;

  test('age (birth date) and sex are required', async () => {
    await api().post('/api/v1/animals').set(auth(OWNER)).send({ categoryKey: 'lovebirds' }).expect(400);
    await api().post('/api/v1/animals').set(auth(OWNER)).send({ categoryKey: 'lovebirds', sex: 'female' }).expect(400);
    const future = new Date(Date.now() + 10 * 86400000).toISOString();
    await api().post('/api/v1/animals').set(auth(OWNER)).send({ categoryKey: 'lovebirds', sex: 'female', birthDate: future }).expect(400);
  });

  test('create minimal, then with all fields', async () => {
    const a = await api().post('/api/v1/animals').set(auth(OWNER)).send({ categoryKey: 'lovebirds', sex: 'female', birthDate: yearsAgo(1) }).expect(201);
    expect(a.body.data).toMatchObject({ categoryKey: 'lovebirds', quantity: 1, sex: 'female' });
    const b = await api().post('/api/v1/animals').set(auth(OWNER)).send({
      categoryKey: 'goats', breed: 'Beetal', name: 'Raja', quantity: 3, sex: 'mixed', birthDate: yearsAgo(1.5), acquiredOn: '2026-01-15', notes: 'Eats well',
    }).expect(201);
    id = b.body.data.id;
    expect(b.body.data.owner).toBeTruthy();
  });

  test('validation', async () => {
    await api().post('/api/v1/animals').set(auth(OWNER)).send({ categoryKey: 'unicorns', sex: 'female', birthDate: yearsAgo(1) }).expect(400);
    await api().post('/api/v1/animals').set(auth(OWNER)).send({ categoryKey: 'goats', sex: 'female', birthDate: yearsAgo(1), quantity: 0 }).expect(400);
  });

  test('list, get and update own animals', async () => {
    const list = await api().get('/api/v1/animals').set(auth(OWNER)).expect(200);
    expect(list.body.data).toHaveLength(2);
    const upd = await api().patch(`/api/v1/animals/${id}`).set(auth(OWNER)).send({ notes: 'Vaccinated by vet in March' }).expect(200);
    expect(upd.body.data.notes).toBe('Vaccinated by vet in March');
    // regression: a partial update must not reset other fields to defaults
    expect(upd.body.data.quantity).toBe(3);
    expect(upd.body.data.breed).toBe('Beetal');
  });

  test('animals are private: strangers get 404 and an empty list', async () => {
    await api().get(`/api/v1/animals/${id}`).set(auth(STRANGER)).expect(404);
    await api().patch(`/api/v1/animals/${id}`).set(auth(STRANGER)).send({ name: 'x' }).expect(404);
    await api().delete(`/api/v1/animals/${id}`).set(auth(STRANGER)).expect(404);
    expect((await api().get('/api/v1/animals').set(auth(STRANGER))).body.data).toHaveLength(0);
  });

  describe('reminders', () => {
    let rid;

    test('create linked to an animal', async () => {
      const at = new Date(Date.now() + 3600000).toISOString();
      const r = await api().post('/api/v1/reminders').set(auth(OWNER)).send({ title: 'Clean water', at, repeat: 'daily', animalId: id }).expect(201);
      rid = r.body.data.id;
      expect(r.body.data).toMatchObject({ title: 'Clean water', repeat: 'daily', animalId: id, enabled: true });
    });

    test('cannot link someone else\'s animal or set a past one-off time', async () => {
      await api().post('/api/v1/reminders').set(auth(STRANGER)).send({ title: 'x1', at: new Date(Date.now() + 3600000), animalId: id }).expect(400);
      const res = await api().post('/api/v1/reminders').set(auth(OWNER)).send({ title: 'Past', at: '2020-01-01T00:00:00Z' }).expect(400);
      expect(res.body.error.code).toBe('past_time');
    });

    test('filter by animal, update and privacy', async () => {
      const list = await api().get('/api/v1/reminders').query({ animalId: id }).set(auth(OWNER)).expect(200);
      expect(list.body.data).toHaveLength(1);
      await api().patch(`/api/v1/reminders/${rid}`).set(auth(OWNER)).send({ enabled: false }).expect(200);
      expect((await Reminder.findById(rid)).nextRunAt).toBeNull();
      const back = await api().patch(`/api/v1/reminders/${rid}`).set(auth(OWNER)).send({ enabled: true }).expect(200);
      expect(back.body.data.repeat).toBe('daily'); // regression: defaults not re-applied
      await api().patch(`/api/v1/reminders/${rid}`).set(auth(STRANGER)).send({ enabled: false }).expect(404);
    });

    test('dispatcher sends due reminders once and reschedules repeating ones', async () => {
      await User.updateOne({ phone: '+923005550000' }, { $set: { fcmTokens: ['token-good-123456', 'token-dead-123456'] } });
      await Reminder.updateOne({ _id: rid }, { nextRunAt: new Date(Date.now() - 1000) });
      const sent = [];
      const push = async (tokens, msg) => {
        sent.push({ tokens, msg });
        return { sent: 1, invalid: ['token-dead-123456'] };
      };
      expect(await dispatchDueReminders(new Date(), { push })).toBe(1);
      expect(sent).toHaveLength(1);
      expect(sent[0].msg.body).toBe('Clean water');
      // second run: nothing due
      expect(await dispatchDueReminders(new Date(), { push })).toBe(0);
      const r = await Reminder.findById(rid);
      expect(r.nextRunAt.getTime()).toBeGreaterThan(Date.now());
      const u = await User.findOne({ phone: '+923005550000' }).select('+fcmTokens');
      expect(u.fcmTokens).toEqual(['token-good-123456']); // invalid token removed
    });

    test('one-off reminders are disabled after sending; prefs respected', async () => {
      const r = await Reminder.create({ owner: (await User.findOne({ phone: '+923005550000' }))._id, title: 'Vet', at: new Date(Date.now() - 500), nextRunAt: new Date(Date.now() - 500) });
      await User.updateOne({ phone: '+923005550000' }, { 'notificationPrefs.reminders': false });
      const push = jest.fn(async () => ({ sent: 1, invalid: [] }));
      await dispatchDueReminders(new Date(), { push });
      expect(push).not.toHaveBeenCalled();
      const after = await Reminder.findById(r._id);
      expect(after.enabled).toBe(false);
      expect(after.nextRunAt).toBeNull();
    });

    test('deleting an animal deletes its reminders', async () => {
      await api().delete(`/api/v1/animals/${id}`).set(auth(OWNER)).expect(200);
      expect(await Reminder.countDocuments({ animal: id })).toBe(0);
    });
  });
});
