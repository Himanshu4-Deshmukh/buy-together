require('dotenv').config();
const mongoose = require('mongoose');
const { assertSafeDatabaseUri, OVERRIDE_FLAG } = require('./database-safety');

const categories = [
  ['Automobile', 'automobile'],
  ['Electronics & Gadgets', 'electronics-gadgets'],
  ['Machinery', 'machinery'],
  ['Construction Material', 'construction-material'],
  ['Property Buying', 'property-buying'],
  ['Flat and Plot', 'flat-and-plot'],
];

async function run() {
  if (!process.env.MONGODB_URI) throw new Error('Set MONGODB_URI in backend/.env');
  assertSafeDatabaseUri(process.env.MONGODB_URI, process.argv.includes(OVERRIDE_FLAG));
  await mongoose.connect(process.env.MONGODB_URI);
  const collection = mongoose.connection.collection('categories');
  await collection.createIndex({ slug: 1 }, { unique: true });
  for (const [sortOrder, [name, slug]] of categories.entries()) {
    const timestamp = new Date();
    await collection.updateOne(
      { slug },
      {
        $set: { name, description: slug === 'flat-and-plot' ? 'Flat and plot property listings' : `${name} group buying deals`, isActive: true, sortOrder, kind: slug === 'flat-and-plot' ? 'LISTING' : 'SLOT', updatedAt: timestamp },
        $setOnInsert: { createdAt: timestamp },
      },
      { upsert: true },
    );
  }
  await collection.updateMany(
    { slug: { $nin: categories.map(([, slug]) => slug) } },
    { $set: { isActive: false, kind: 'SLOT', updatedAt: new Date() } },
  );
  console.log(`Ensured ${categories.length} starter categories exist.`);
}

run().catch((error) => { console.error(error?.code === 'UNSAFE_DATABASE' ? error.message : 'Category seeding failed. Check the database configuration.'); process.exitCode = 1; }).finally(() => mongoose.disconnect());
