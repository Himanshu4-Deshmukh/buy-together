require('dotenv').config();
const mongoose = require('mongoose');

const categories = [
  ['Automobile', 'automobile'],
  ['Electronics & Gadgets', 'electronics-gadgets'],
  ['Machinery', 'machinery'],
  ['Construction Material', 'construction-material'],
  ['Property Buying', 'property-buying'],
  ['Flat', 'flat'],
];

async function run() {
  if (!process.env.MONGODB_URI) throw new Error('Set MONGODB_URI in backend/.env');
  await mongoose.connect(process.env.MONGODB_URI);
  const collection = mongoose.connection.collection('categories');
  await collection.createIndex({ slug: 1 }, { unique: true });
  for (const [sortOrder, [name, slug]] of categories.entries()) {
    const timestamp = new Date();
    await collection.updateOne(
      { slug },
      {
        $set: { name, description: `${name} group buying deals`, isActive: true, sortOrder, updatedAt: timestamp },
        $setOnInsert: { createdAt: timestamp },
      },
      { upsert: true },
    );
  }
  await collection.updateMany(
    { slug: { $nin: categories.map(([, slug]) => slug) } },
    { $set: { isActive: false, updatedAt: new Date() } },
  );
  console.log(`Ensured ${categories.length} starter categories exist.`);
}

run().catch((error) => { console.error(error.message); process.exitCode = 1; }).finally(() => mongoose.disconnect());
