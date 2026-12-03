#!/usr/bin/env node
// Creates or updates an admin-panel account.
// Usage: ADMIN_EMAIL=you@example.com ADMIN_PASSWORD='long-password' npm run create-admin
const bcrypt = require('bcryptjs');
const { connectDb, disconnectDb } = require('../src/db');
const User = require('../src/models/User');

(async () => {
  const email = (process.env.ADMIN_EMAIL || '').toLowerCase().trim();
  const password = process.env.ADMIN_PASSWORD || '';
  const name = process.env.ADMIN_NAME || 'Admin';
  if (!email || password.length < 10) {
    console.error('Set ADMIN_EMAIL and ADMIN_PASSWORD (at least 10 characters).');
    process.exit(1);
  }
  await connectDb();
  const passwordHash = await bcrypt.hash(password, 12);
  const user = await User.findOneAndUpdate(
    { email },
    { email, name, role: 'admin', status: 'active', passwordHash },
    { upsert: true, new: true, setDefaultsOnInsert: true },
  );
  console.log(`Admin ready: ${user.email} (${user.id})`);
  await disconnectDb();
})().catch((err) => {
  console.error(err.message);
  process.exit(1);
});
