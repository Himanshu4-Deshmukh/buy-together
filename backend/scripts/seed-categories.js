require('dotenv').config();
const mongoose = require('mongoose');

const categories = [
  ['Cars', 'cars'],
  ['Bikes', 'bikes'],
  ['Electronics', 'electronics'],
  ['Home Appliances', 'home-appliances'],
  ['Furniture', 'furniture'],
  ['Home and Kitchen', 'home-and-kitchen'],
  ['Smartphones', 'smartphones'],
  ['Laptops', 'laptops'],
];

async function run() {
  if (!process.env.MONGODB_URI) throw new Error('Set MONGODB_URI in backend/.env');
  await mongoose.connect(process.env.MONGODB_URI);
  const collection = mongoose.connection.collection('categories');
  await collection.createIndex({ slug: 1 }, { unique: true });
  for (const [name, slug] of categories) {
    await collection.updateOne({ slug }, { $setOnInsert: { name, slug, description: `${name} group buying deals`, isActive: true, createdAt: new Date(), updatedAt: new Date() } }, { upsert: true });
  }
  console.log(`Ensured ${categories.length} starter categories exist.`);
}

run().catch((error) => { console.error(error.message); process.exitCode = 1; }).finally(() => mongoose.disconnect());
