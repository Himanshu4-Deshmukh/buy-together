require('dotenv').config();
const mongoose = require('mongoose');
const bcrypt = require('bcrypt');

async function run() {
  const { MONGODB_URI, SEED_ADMIN_EMAIL, SEED_ADMIN_PASSWORD, SEED_ADMIN_NAME } = process.env;
  if (!MONGODB_URI || !SEED_ADMIN_EMAIL || !SEED_ADMIN_PASSWORD) {
    throw new Error('Set MONGODB_URI, SEED_ADMIN_EMAIL, and SEED_ADMIN_PASSWORD in backend/.env');
  }
  if (SEED_ADMIN_PASSWORD.length < 16) throw new Error('SEED_ADMIN_PASSWORD must be at least 16 characters');
  const promote = process.argv.includes('--promote') || process.env.SEED_ADMIN_PROMOTE === 'true';

  await mongoose.connect(MONGODB_URI);
  const users = mongoose.connection.collection('users');
  await users.createIndex({ email: 1 }, { unique: true });

  const email = SEED_ADMIN_EMAIL.toLowerCase().trim();
  const passwordHash = await bcrypt.hash(SEED_ADMIN_PASSWORD, 12);
  const existing = await users.findOne({ email });

  if (existing) {
    if (!promote) {
      throw new Error('That email already exists; re-run with --promote to grant admin roles and reset its password');
    }
    const roles = [...new Set([...(existing.roles || []), 'CUSTOMER', 'ADMIN', 'SUPER_ADMIN'])];
    await users.updateOne(
      { _id: existing._id },
      {
        $set: {
          roles,
          passwordHash,
          status: 'ACTIVE',
          updatedAt: new Date(),
          ...(SEED_ADMIN_NAME && SEED_ADMIN_NAME.trim() ? { fullName: SEED_ADMIN_NAME.trim() } : {}),
        },
        $unset: { refreshTokenHash: 1 },
      },
    );
    console.log(`Promoted existing account to super admin and reset its password: ${email}`);
    return;
  }

  if (!SEED_ADMIN_NAME || !SEED_ADMIN_NAME.trim()) {
    throw new Error('Set SEED_ADMIN_NAME to create a new admin account');
  }
  await users.insertOne({
    fullName: SEED_ADMIN_NAME.trim(), email, passwordHash,
    roles: ['CUSTOMER', 'ADMIN', 'SUPER_ADMIN'], status: 'ACTIVE', createdAt: new Date(), updatedAt: new Date(),
  });
  console.log(`Created the initial super admin account: ${email}`);
}

run().catch(() => { console.error('Admin seeding failed. Check the seed configuration.'); process.exitCode = 1; }).finally(() => mongoose.disconnect());
