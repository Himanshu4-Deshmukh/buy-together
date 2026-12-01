require('dotenv').config();
const mongoose = require('mongoose');
const { assertSafeDatabaseUri, OVERRIDE_FLAG } = require('./database-safety');

async function run() {
  if (!process.env.MONGODB_URI) throw new Error('Set MONGODB_URI in backend/.env');
  assertSafeDatabaseUri(process.env.MONGODB_URI, process.argv.includes(OVERRIDE_FLAG));
  await mongoose.connect(process.env.MONGODB_URI);
  const categories = mongoose.connection.collection('categories');
  await categories.updateMany({}, { $set: { kind: 'SLOT', updatedAt: new Date() } });
  const result = await categories.updateMany(
    { $or: [{ slug: 'flat-and-plot' }, { name: /^flat and plot$/i }] },
    { $set: { kind: 'LISTING', updatedAt: new Date() } },
  );
  console.log(`Set LISTING on ${result.modifiedCount} Flat and Plot category record(s); all others are SLOT.`);
}

run()
  .catch((error) => { console.error(error?.code === 'UNSAFE_DATABASE' ? error.message : 'Category migration failed. Check the database configuration.'); process.exitCode = 1; })
  .finally(() => mongoose.disconnect());
