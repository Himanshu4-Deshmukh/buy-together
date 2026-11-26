require('dotenv').config();
const mongoose = require('mongoose');
const bcrypt = require('bcrypt');

const DEMO_PASSWORD = 'Demo@12345';
const sellers = [
  {
    key: 'sellerOne', name: 'Rohan Mehta', email: 'rohan.seller@example.com',
    businessName: 'Mehta Electronics', businessType: 'Retailer', businessAddress: '12 Demo Market Road',
    city: 'New Delhi', state: 'Delhi', pincode: '110001',
  },
  {
    key: 'sellerTwo', name: 'Anaya Kapoor', email: 'anaya.seller@example.com',
    businessName: 'Kapoor Home & Industrial', businessType: 'Wholesaler', businessAddress: '44 Sample Trade Avenue',
    city: 'Mumbai', state: 'Maharashtra', pincode: '400001',
  },
];

const products = [
  { slug: 'demo-noise-cancelling-headphones', seller: 'sellerOne', category: 'electronics-gadgets', name: 'Noise cancelling headphones', description: 'Demo over-ear wireless headphones for a group purchase.', brand: 'Sony', regularPrice: 24990, maxDiscountPercent: 1.5, stockQuantity: 20, city: 'New Delhi' },
  { slug: 'demo-ergonomic-office-chair', seller: 'sellerTwo', category: 'home-furniture', name: 'Ergonomic office chairs', description: 'Demo adjustable mesh office chair for a group purchase.', brand: 'WorkSpace', regularPrice: 12999, maxDiscountPercent: 1.5, stockQuantity: 30, city: 'Mumbai' },
  { slug: 'demo-mini-excavator', seller: 'sellerTwo', category: 'machinery', name: 'Mini excavator', description: 'Demo compact excavator listing for a group purchase.', brand: 'EarthWorks', regularPrice: 1250000, maxDiscountPercent: 1.5, stockQuantity: 3, city: 'Pune' },
  { slug: 'demo-4k-smart-tv', seller: 'sellerOne', category: 'electronics-gadgets', name: '4K Smart TV', description: 'Demo 4K smart television for a group purchase.', brand: 'Samsung', regularPrice: 54990, maxDiscountPercent: 1.5, stockQuantity: 12, city: 'New Delhi' },
  { slug: 'demo-wireless-speaker', seller: 'sellerOne', category: 'electronics-gadgets', name: 'Wireless speaker', description: 'Demo portable Bluetooth speaker for a group purchase.', brand: 'JBL', regularPrice: 14999, maxDiscountPercent: 1.5, stockQuantity: 18, city: 'New Delhi' },
  { slug: 'demo-ppc-cement-bags', seller: 'sellerTwo', category: 'construction-material', name: 'PPC cement bags', description: 'Demo 50 kg cement bags for a group purchase.', brand: 'BuildStrong', regularPrice: 420, maxDiscountPercent: 1.5, stockQuantity: 500, city: 'Mumbai' },
];

async function run() {
  if (!process.env.MONGODB_URI) throw new Error('Set MONGODB_URI in backend/.env');
  await mongoose.connect(process.env.MONGODB_URI);
  const db = mongoose.connection.db;
  const passwordHash = await bcrypt.hash(DEMO_PASSWORD, 12);
  const sellerIds = {};

  for (const seller of sellers) {
    const email = seller.email.toLowerCase();
    await db.collection('users').updateOne(
      { email },
      {
        $set: { fullName: seller.name, email, passwordHash, status: 'ACTIVE', updatedAt: new Date() },
        $addToSet: { roles: { $each: ['CUSTOMER', 'SELLER'] } },
        $setOnInsert: { createdAt: new Date() },
      },
      { upsert: true },
    );
    const user = await db.collection('users').findOne({ email });
    sellerIds[seller.key] = user._id;
    await db.collection('seller_profiles').updateOne(
      { userId: user._id },
      {
        $set: {
          userId: user._id, businessName: seller.businessName, businessType: seller.businessType,
          businessAddress: seller.businessAddress, city: seller.city, state: seller.state,
          pincode: seller.pincode, verificationStatus: 'APPROVED', documents: [], updatedAt: new Date(),
        },
        $setOnInsert: { createdAt: new Date() },
      },
      { upsert: true },
    );
  }

  const categorySlugs = [...new Set(products.map((product) => product.category))];
  const categoryDocs = await db.collection('categories').find({ slug: { $in: categorySlugs } }).toArray();
  const categoryIds = Object.fromEntries(categoryDocs.map((category) => [category.slug, category._id]));
  for (const slug of categorySlugs) if (!categoryIds[slug]) throw new Error(`Missing category required by marketplace seed: ${slug}`);

  const productIds = {};
  for (const product of products) {
    const seller = sellers.find((item) => item.key === product.seller);
    const document = {
      sellerId: sellerIds[product.seller], categoryId: categoryIds[product.category], name: product.name,
      slug: product.slug, description: product.description, brand: product.brand, images: [], specifications: {},
      regularPrice: product.regularPrice, maxDiscountPercent: product.maxDiscountPercent,
      stockQuantity: product.stockQuantity, city: product.city, status: 'ACTIVE', updatedAt: new Date(),
    };
    await db.collection('products').updateOne(
      { slug: product.slug },
      { $set: document, $setOnInsert: { createdAt: new Date() } },
      { upsert: true },
    );
    productIds[product.name] = (await db.collection('products').findOne({ slug: product.slug }))._id;
  }

  const demoUserIds = await findDemoUserIds(db);
  for (const [productName, productId] of Object.entries(productIds)) {
    await db.collection('slots').updateMany({ productName, creatorId: { $in: demoUserIds } }, { $set: { productId, updatedAt: new Date() } });
  }

  const demoEmails = ['aarav@example.com', 'diya@example.com', 'kabir@example.com', 'nisha@example.com'];
  for (const email of demoEmails) {
    const user = await db.collection('users').findOne({ email });
    if (!user) continue;
    await db.collection('addresses').updateOne(
      { userId: user._id, label: 'Demo Home' },
      {
        $set: {
          userId: user._id, label: 'Demo Home', recipientName: user.fullName, phone: '9999999999',
          line1: '123 Sample Street', city: 'New Delhi', state: 'Delhi', pincode: '110001',
          isDefault: true, updatedAt: new Date(),
        },
        $setOnInsert: { createdAt: new Date() },
      },
      { upsert: true },
    );
  }

  console.log(`Marketplace demo data ready. Sellers: ${await db.collection('seller_profiles').countDocuments({ userId: { $in: Object.values(sellerIds) } })}; products: ${Object.keys(productIds).length}; customer addresses: ${await db.collection('addresses').countDocuments({ label: 'Demo Home' })}.`);
}

async function findDemoUserIds(db) {
  const users = await db.collection('users').find({ email: { $in: ['aarav@example.com', 'diya@example.com', 'kabir@example.com', 'nisha@example.com'] } }, { projection: { _id: 1 } }).toArray();
  return users.map((user) => user._id);
}

run().catch((error) => { console.error(error.message); process.exitCode = 1; }).finally(() => mongoose.disconnect());
