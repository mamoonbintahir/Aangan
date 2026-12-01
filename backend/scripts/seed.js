#!/usr/bin/env node
// Seeds reference data. Knowledge notes are inserted as DRAFTS: an admin
// must review them (and ideally add a vet-reviewed source) before the AI uses them.
const { connectDb, disconnectDb } = require('../src/db');
const { ensureSeedData } = require('../src/services/catalog.service');
const { Knowledge } = require('../src/models');

const notes = [
  {
    title: 'Heat stress in birds — general signs and prevention',
    categories: ['parrots', 'lovebirds', 'finches', 'pigeons', 'doves', 'poultry'],
    body: 'Signs of heat stress include panting with open beak, wings held away from the body and lethargy. Prevention: shade, airflow without direct drafts, frequent fresh water, avoid handling in afternoon heat. Severe signs need a veterinarian.',
  },
  {
    title: 'Heat stress in goats, sheep and cattle — general prevention',
    categories: ['goats', 'sheep', 'cows', 'bulls', 'buffaloes'],
    body: 'Provide shade, clean cool water at all times, airflow in sheds, and avoid transport or heavy work during the hottest hours. Buffaloes benefit from wallowing or water sprinkling. Collapse or very rapid breathing requires a veterinarian urgently.',
  },
  {
    title: 'Monsoon housing basics',
    categories: [],
    body: 'Keep floors raised or well drained, repair roof leaks, keep bedding dry, remove standing water to reduce flies and mosquitoes, and store feed off the ground to avoid mould.',
  },
  {
    title: 'Introducing new animals (quarantine)',
    categories: [],
    body: 'Keep newly bought animals separate from existing ones for a period recommended by your veterinarian, watch for illness, and use separate feeders and water. This reduces the risk of spreading disease.',
  },
];

(async () => {
  await connectDb();
  await ensureSeedData();
  for (const n of notes) {
    await Knowledge.updateOne(
      { title: n.title },
      { $setOnInsert: { ...n, language: 'en', status: 'draft', source: 'Starter note — review before activating' } },
      { upsert: true },
    );
  }
  console.log('Seed complete (categories, restricted list, draft knowledge notes).');
  await disconnectDb();
})().catch((err) => {
  console.error(err.message);
  process.exit(1);
});
