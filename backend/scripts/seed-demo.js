/**
 * Seeds a complete BuyTogether demo dataset into the database in MONGODB_URI.
 *
 * Usage (from backend/):
 *   npm run seed:demo
 *
 * Safe to re-run: demo users, products, campaigns, memberships, orders,
 * requests, offers, addresses, reviews and notifications are upserted or
 * rebuilt. It never touches collections from other applications because the
 * database name must be part of MONGODB_URI (before the `?`).
 */
require('dotenv').config();
const mongoose = require('mongoose');
const bcrypt = require('bcrypt');

const { ObjectId } = mongoose.Types;
const DAY = 24 * 60 * 60 * 1000;
const now = new Date();
const days = (value) => new Date(now.getTime() + value * DAY);
const img = (seed) => `https://picsum.photos/seed/buytogether-${seed}/900/700`;
const DEMO_PASSWORD = 'Demo@12345';

const CATEGORY_DEFS = [
  ['Automobile', 'automobile'],
  ['Electronics & Gadgets', 'electronics-gadgets'],
  ['Machinery', 'machinery'],
  ['Construction Material', 'construction-material'],
  ['Property Buying', 'property-buying'],
  ['Flat', 'flat'],
];

const SELLER_DEFS = [
  {
    key: 'seller1',
    businessName: 'Adon Electronics',
    businessType: 'SHOWROOM',
    businessAddress: '12 Connaught Place',
    city: 'New Delhi',
    state: 'Delhi',
    pincode: '110001',
    gstNumber: '07AABCU9603R1ZM',
    verificationStatus: 'APPROVED',
  },
  {
    key: 'seller2',
    businessName: 'Urban Furniture Hub',
    businessType: 'SHOWROOM',
    businessAddress: '45 Linking Road, Bandra West',
    city: 'Mumbai',
    state: 'Maharashtra',
    pincode: '400050',
    gstNumber: '27AABCU9603R1ZN',
    verificationStatus: 'APPROVED',
  },
  {
    key: 'seller3',
    businessName: 'Pending Store',
    businessType: 'RETAILER',
    businessAddress: '9 MG Road',
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560001',
    verificationStatus: 'PENDING',
  },
];

const PRODUCT_DEFS = [
  {
    key: 'headphones',
    sellerKey: 'seller1',
    categorySlug: 'electronics-gadgets',
    name: 'Sony WH-1000XM5 Wireless Headphones',
    slug: 'demo-sony-wh-1000xm5',
    brand: 'Sony',
    description:
      'Industry-leading noise cancellation, 30-hour battery life and multipoint Bluetooth connection. Sealed units with manufacturer warranty.',
    images: [img('headphones-1'), img('headphones-2')],
    specifications: { Colour: 'Black', Battery: '30 hours', Warranty: '1 year' },
    regularPrice: 34990,
    stockQuantity: 50,
    city: 'New Delhi',
    status: 'ACTIVE',
  },
  {
    key: 'tv',
    sellerKey: 'seller1',
    categorySlug: 'electronics-gadgets',
    name: 'Samsung 55-inch 4K Smart TV',
    slug: 'demo-samsung-55-4k-tv',
    brand: 'Samsung',
    description:
      'Crystal UHD 4K panel, Tizen smart apps, 3 HDMI ports and built-in voice assistants.',
    images: [img('tv-1'), img('tv-2')],
    specifications: { Size: '55 inch', Resolution: '4K UHD', Warranty: '1 year' },
    regularPrice: 54990,
    stockQuantity: 20,
    city: 'New Delhi',
    status: 'ACTIVE',
  },
  {
    key: 'iphone',
    sellerKey: 'seller1',
    categorySlug: 'electronics-gadgets',
    name: 'Apple iPhone 15 (128 GB)',
    slug: 'demo-apple-iphone-15',
    brand: 'Apple',
    description:
      'A16 Bionic chip, Dynamic Island, USB-C and a 48 MP main camera. India warranty.',
    images: [img('iphone-1'), img('iphone-2')],
    specifications: { Storage: '128 GB', Colour: 'Blue', Warranty: '1 year' },
    regularPrice: 79900,
    stockQuantity: 15,
    city: 'New Delhi',
    status: 'ACTIVE',
  },
  {
    key: 'laptop',
    sellerKey: 'seller1',
    categorySlug: 'electronics-gadgets',
    name: 'HP Pavilion 14 Laptop (16 GB RAM)',
    slug: 'demo-hp-pavilion-14',
    brand: 'HP',
    description:
      '13th-gen Intel Core i5, 16 GB RAM, 512 GB SSD and a 14-inch full-HD display. Good for office and student bulk purchases.',
    images: [img('laptop-1'), img('laptop-2')],
    specifications: { RAM: '16 GB', Storage: '512 GB SSD', Warranty: '1 year' },
    regularPrice: 68990,
    stockQuantity: 25,
    city: 'New Delhi',
    status: 'ACTIVE',
  },
  {
    key: 'chair',
    sellerKey: 'seller2',
    categorySlug: 'construction-material',
    name: 'UltraTech PPC Cement (50 kg bag)',
    slug: 'demo-ergonomic-office-chair',
    brand: 'UltraTech',
    description:
      'PPC cement for residential construction, supplied in sealed 50 kg bags for bulk building projects.',
    images: [img('cement-1'), img('cement-2')],
    specifications: { Weight: '50 kg', Type: 'PPC', Packaging: 'Sealed bag' },
    regularPrice: 420,
    stockQuantity: 1000,
    city: 'Mumbai',
    status: 'ACTIVE',
  },
  {
    key: 'dining',
    sellerKey: 'seller2',
    categorySlug: 'flat',
    name: '2 BHK Flat in Mumbai',
    slug: 'demo-sheesham-dining-table',
    brand: 'Urban Homes',
    description:
      'Ready-to-move two-bedroom flat in Mumbai with covered parking and society amenities.',
    images: [img('flat-1'), img('flat-2')],
    specifications: { Bedrooms: '2', Bathrooms: '2', Parking: 'Covered' },
    regularPrice: 6500000,
    stockQuantity: 1,
    city: 'Mumbai',
    status: 'ACTIVE',
  },
  {
    key: 'vacuum',
    sellerKey: 'seller1',
    categorySlug: 'electronics-gadgets',
    name: 'Dyson V12 Detect Slim Vacuum',
    slug: 'demo-dyson-v12',
    brand: 'Dyson',
    description:
      'Cordless vacuum with laser dust detection, HEPA filtration and up to 60 minutes of run time.',
    images: [img('vacuum-1'), img('vacuum-2')],
    specifications: { RunTime: '60 min', Filter: 'HEPA', Warranty: '2 years' },
    regularPrice: 52900,
    stockQuantity: 12,
    city: 'New Delhi',
    status: 'ACTIVE',
  },
  {
    key: 'fridge',
    sellerKey: 'seller2',
    categorySlug: 'electronics-gadgets',
    name: 'Godrej 260 L Frost-Free Refrigerator',
    slug: 'demo-godrej-260l-fridge',
    brand: 'Godrej',
    description:
      '260 L frost-free double-door refrigerator with inverter compressor and 10-year compressor warranty.',
    images: [img('fridge-1'), img('fridge-2')],
    specifications: { Capacity: '260 L', Type: 'Frost-free', Warranty: '1 year' },
    regularPrice: 28990,
    stockQuantity: 18,
    city: 'Mumbai',
    status: 'ACTIVE',
  },
  {
    key: 'automobile',
    sellerKey: 'seller1',
    categorySlug: 'automobile',
    name: 'Tata Nexon EV',
    slug: 'demo-tata-nexon-ev',
    brand: 'Tata Motors',
    description: 'Electric compact SUV with a long-range battery and connected features.',
    images: [img('nexon-ev-1'), img('nexon-ev-2')],
    specifications: { Fuel: 'Electric', Body: 'SUV', Warranty: '8 years battery' },
    regularPrice: 1499000,
    stockQuantity: 4,
    city: 'New Delhi',
    status: 'ACTIVE',
  },
  {
    key: 'machinery',
    sellerKey: 'seller1',
    categorySlug: 'machinery',
    name: 'Mini Excavator',
    slug: 'demo-mini-excavator',
    brand: 'JCB',
    description: 'Compact excavator for construction, landscaping and utility work.',
    images: [img('mini-excavator-1'), img('mini-excavator-2')],
    specifications: { OperatingWeight: '1.8 tonnes', Fuel: 'Diesel', Warranty: '1 year' },
    regularPrice: 1250000,
    stockQuantity: 2,
    city: 'New Delhi',
    status: 'ACTIVE',
  },
  {
    key: 'property',
    sellerKey: 'seller2',
    categorySlug: 'property-buying',
    name: 'Residential Plot in Pune',
    slug: 'demo-residential-plot-pune',
    brand: 'Urban Homes',
    description: 'Residential plot in a developing Pune neighbourhood with clear title.',
    images: [img('pune-plot-1'), img('pune-plot-2')],
    specifications: { Type: 'Residential plot', Area: '1,200 sq ft', Title: 'Clear' },
    regularPrice: 8500000,
    stockQuantity: 1,
    city: 'Pune',
    status: 'ACTIVE',
  },
  {
    key: 'pendingProduct',
    sellerKey: 'seller1',
    categorySlug: 'electronics-gadgets',
    name: 'Demo Product Awaiting Approval',
    slug: 'demo-pending-product',
    brand: 'Demo',
    description:
      'This product is intentionally left in PENDING_APPROVAL so you can test the admin review queue.',
    images: [img('pending-product')],
    specifications: { Status: 'Pending admin review' },
    regularPrice: 9999,
    stockQuantity: 5,
    city: 'New Delhi',
    status: 'PENDING_APPROVAL',
  },
];

const CAMPAIGN_DEFS = [
  {
    key: 'headphones',
    sellerKey: 'seller1',
    productKey: 'headphones',
    title: 'Sony headphones — Delhi bulk buy',
    description:
      'Join other buyers to unlock a lower price on sealed Sony WH-1000XM5 headphones. Price improves at 5, 10 and 20 buyers.',
    minimumBuyers: 5,
    maximumBuyers: 20,
    currentEligibleBuyers: 2,
    priceTiers: [
      { buyers: 5, unitPrice: 29990 },
      { buyers: 10, unitPrice: 27990 },
      { buyers: 20, unitPrice: 25990 },
    ],
    deadline: days(14),
    location: 'New Delhi',
    termsAndConditions:
      'The group price is locked when the campaign qualifies. Each buyer then confirms their own order.',
    status: 'ACTIVE',
  },
  {
    key: 'chairs',
    sellerKey: 'seller2',
    productKey: 'chair',
    title: 'Bulk cement for building projects',
    description:
      'Buy PPC cement in bulk for residential construction projects in Mumbai.',
    minimumBuyers: 3,
    maximumBuyers: 15,
    currentEligibleBuyers: 1,
    priceTiers: [
      { buyers: 3, unitPrice: 399 },
      { buyers: 6, unitPrice: 379 },
      { buyers: 10, unitPrice: 349 },
    ],
    deadline: days(10),
    location: 'Mumbai',
    termsAndConditions: 'Delivery within Mumbai. Sealed 50 kg bags.',
    status: 'ACTIVE',
  },
  {
    key: 'tvQualified',
    sellerKey: 'seller1',
    productKey: 'tv',
    title: 'Samsung 55-inch TV group deal',
    description:
      'This group has already qualified at 4 buyers. The ₹49,990 price is locked and buyers can confirm their individual orders.',
    minimumBuyers: 3,
    maximumBuyers: 10,
    currentEligibleBuyers: 4,
    priceTiers: [
      { buyers: 3, unitPrice: 49990 },
      { buyers: 5, unitPrice: 47990 },
      { buyers: 10, unitPrice: 44990 },
    ],
    deadline: days(7),
    location: 'New Delhi',
    termsAndConditions: 'Price locked at qualification. Confirm your order to continue.',
    status: 'QUALIFIED',
    qualifiedAt: days(-1),
    lockedUnitPrice: 49990,
  },
  {
    key: 'diningCompleted',
    sellerKey: 'seller2',
    productKey: 'dining',
    title: '2 BHK flat group buy in Mumbai',
    description:
      'A completed demo campaign for a ready-to-move two-bedroom flat in Mumbai.',
    minimumBuyers: 3,
    maximumBuyers: 10,
    currentEligibleBuyers: 3,
    priceTiers: [
      { buyers: 3, unitPrice: 6300000 },
      { buyers: 6, unitPrice: 6100000 },
      { buyers: 10, unitPrice: 5900000 },
    ],
    deadline: days(-5),
    location: 'Mumbai',
    termsAndConditions: 'Completed demo campaign.',
    status: 'COMPLETED',
    qualifiedAt: days(-12),
    lockedUnitPrice: 6300000,
  },
  {
    key: 'laptops',
    sellerKey: 'seller1',
    productKey: 'laptop',
    title: 'HP laptops for your office',
    description:
      'A fresh campaign with no buyers yet. Join it to watch the progress bar and qualification logic.',
    minimumBuyers: 4,
    maximumBuyers: 12,
    currentEligibleBuyers: 0,
    priceTiers: [
      { buyers: 4, unitPrice: 62990 },
      { buyers: 8, unitPrice: 58990 },
    ],
    deadline: days(21),
    location: 'New Delhi',
    termsAndConditions: 'Bulk invoice available for offices.',
    status: 'ACTIVE',
  },
  {
    key: 'iphonePending',
    sellerKey: 'seller1',
    productKey: 'iphone',
    title: 'iPhone 15 preorder group',
    description:
      'Waiting for admin approval. Approve it in the admin console to make it visible to customers.',
    minimumBuyers: 5,
    maximumBuyers: 15,
    currentEligibleBuyers: 0,
    priceTiers: [
      { buyers: 5, unitPrice: 74900 },
      { buyers: 10, unitPrice: 71900 },
    ],
    deadline: days(20),
    location: 'New Delhi',
    termsAndConditions: 'Pending admin approval.',
    status: 'PENDING_APPROVAL',
  },
  {
    key: 'fridgePending',
    sellerKey: 'seller2',
    productKey: 'fridge',
    title: 'Godrej refrigerator bulk deal',
    description:
      'Waiting for admin approval. Approve it to test the campaign moderation queue.',
    minimumBuyers: 4,
    maximumBuyers: 12,
    currentEligibleBuyers: 0,
    priceTiers: [
      { buyers: 4, unitPrice: 25990 },
      { buyers: 8, unitPrice: 23990 },
    ],
    deadline: days(18),
    location: 'Mumbai',
    termsAndConditions: 'Pending admin approval.',
    status: 'PENDING_APPROVAL',
  },
  {
    key: 'vacuum',
    sellerKey: 'seller1',
    productKey: 'vacuum',
    title: 'Dyson V12 vacuum group buy',
    description:
      'A small active campaign so the home page has another live deal to show.',
    minimumBuyers: 3,
    maximumBuyers: 8,
    currentEligibleBuyers: 1,
    priceTiers: [
      { buyers: 3, unitPrice: 47900 },
      { buyers: 5, unitPrice: 44900 },
    ],
    deadline: days(12),
    location: 'New Delhi',
    termsAndConditions: 'Price unlocks at 3 buyers.',
    status: 'ACTIVE',
  },
];

const MEMBER_DEFS = [
  { campaignKey: 'headphones', userKey: 'customer1', membershipStatus: 'ELIGIBLE' },
  { campaignKey: 'headphones', userKey: 'customer2', membershipStatus: 'ELIGIBLE' },
  { campaignKey: 'chairs', userKey: 'customer2', membershipStatus: 'ELIGIBLE' },
  { campaignKey: 'tvQualified', userKey: 'customer1', membershipStatus: 'ORDERED' },
  { campaignKey: 'tvQualified', userKey: 'customer2', membershipStatus: 'ORDERED' },
  { campaignKey: 'tvQualified', userKey: 'customer3', membershipStatus: 'ORDERED' },
  { campaignKey: 'tvQualified', userKey: 'customer4', membershipStatus: 'ORDERED' },
  { campaignKey: 'diningCompleted', userKey: 'customer1', membershipStatus: 'ORDERED' },
  { campaignKey: 'diningCompleted', userKey: 'customer2', membershipStatus: 'ORDERED' },
  { campaignKey: 'diningCompleted', userKey: 'customer3', membershipStatus: 'ORDERED' },
  { campaignKey: 'vacuum', userKey: 'customer3', membershipStatus: 'ELIGIBLE' },
];

const ORDER_DEFS = [
  {
    key: 'tv-customer1',
    campaignKey: 'tvQualified',
    userKey: 'customer1',
    unitPrice: 49990,
    orderStatus: 'PENDING_CONFIRMATION',
  },
  {
    key: 'tv-customer2',
    campaignKey: 'tvQualified',
    userKey: 'customer2',
    unitPrice: 49990,
    orderStatus: 'PENDING_CONFIRMATION',
  },
  {
    key: 'tv-customer3',
    campaignKey: 'tvQualified',
    userKey: 'customer3',
    unitPrice: 49990,
    orderStatus: 'CONFIRMED',
  },
  {
    key: 'tv-customer4',
    campaignKey: 'tvQualified',
    userKey: 'customer4',
    unitPrice: 49990,
    orderStatus: 'PENDING_CONFIRMATION',
  },
  {
    key: 'dining-customer1',
    campaignKey: 'diningCompleted',
    userKey: 'customer1',
    unitPrice: 6300000,
    orderStatus: 'COMPLETED',
  },
  {
    key: 'dining-customer2',
    campaignKey: 'diningCompleted',
    userKey: 'customer2',
    unitPrice: 6300000,
    orderStatus: 'COMPLETED',
  },
  {
    key: 'dining-customer3',
    campaignKey: 'diningCompleted',
    userKey: 'customer3',
    unitPrice: 6300000,
    orderStatus: 'CANCELLED',
  },
];

const REQUEST_DEFS = [
  {
    key: 'officeChairs',
    userKey: 'customer1',
    categorySlug: 'construction-material',
    productName: 'PPC cement bags for residential construction',
    brand: 'UltraTech',
    quantity: 100,
    targetPrice: 399,
    location: 'New Delhi',
    deadline: days(12),
    description:
      'We need 100 sealed 50 kg bags of PPC cement for a residential project in Delhi.',
    participants: ['customer1', 'customer2'],
  },
  {
    key: 'hostelTvs',
    userKey: 'customer2',
    categorySlug: 'electronics-gadgets',
    productName: '55-inch 4K TVs for hostel',
    brand: 'Samsung or LG',
    quantity: 6,
    targetPrice: 45000,
    location: 'Mumbai',
    deadline: days(9),
    description:
      'Six TVs for a student hostel common room. Prefer Samsung or LG with at least a one-year warranty.',
    participants: ['customer2', 'customer3'],
  },
  {
    key: 'fridges',
    userKey: 'customer3',
    categorySlug: 'machinery',
    productName: 'Mini excavator for construction work',
    brand: 'JCB',
    quantity: 2,
    targetPrice: 1200000,
    location: 'New Delhi',
    deadline: days(15),
    description:
      'Looking for two compact excavators for construction work in Delhi.',
    participants: ['customer3'],
  },
];

const OFFER_DEFS = [
  {
    requestKey: 'officeChairs',
    sellerKey: 'seller2',
    unitPrice: 399,
    minimumQuantity: 50,
    maximumQuantity: 150,
    description:
      'We can supply sealed PPC cement bags for bulk residential construction orders.',
    expiresAt: days(11),
  },
  {
    requestKey: 'officeChairs',
    sellerKey: 'seller1',
    unitPrice: 389,
    minimumQuantity: 50,
    maximumQuantity: 150,
    description:
      'Bulk cement delivery is available in Delhi within 7 working days.',
    expiresAt: days(10),
  },
  {
    requestKey: 'hostelTvs',
    sellerKey: 'seller1',
    unitPrice: 44999,
    minimumQuantity: 5,
    maximumQuantity: 8,
    description:
      'Samsung 55-inch 4K TVs at ₹44,999 each for 6 units, with a one-year onsite warranty.',
    expiresAt: days(8),
  },
  {
    requestKey: 'fridges',
    sellerKey: 'seller2',
    unitPrice: 1200000,
    minimumQuantity: 1,
    maximumQuantity: 3,
    description:
      'Godrej 260 L frost-free refrigerators at ₹24,999 each, delivered to two Delhi addresses.',
    expiresAt: days(14),
  },
];

async function createIndexes(db) {
  const jobs = [
    db.collection('users').createIndex({ email: 1 }, { unique: true }),
    db.collection('seller_profiles').createIndex({ userId: 1 }, { unique: true }),
    db.collection('categories').createIndex({ slug: 1 }, { unique: true }),
    db.collection('products').createIndex({ name: 'text' }),
    db.collection('campaign_members').createIndex(
      { campaignId: 1, userId: 1 },
      { unique: true },
    ),
    db.collection('seller_offers').createIndex(
      { groupRequestId: 1, sellerId: 1 },
      { unique: true },
    ),
    db.collection('orders').createIndex(
      { campaignId: 1, userId: 1 },
      { unique: true },
    ),
    db.collection('addresses').createIndex(
      { userId: 1, isDefault: 1 },
      { unique: true, partialFilterExpression: { isDefault: true } },
    ),
    db.collection('reviews').createIndex(
      { orderId: 1, userId: 1 },
      { unique: true },
    ),
  ];
  for (const job of jobs) {
    try {
      await job;
    } catch (error) {
      if (error.code !== 85 && error.code !== 86) throw error;
    }
  }
}

async function run() {
  const uri = process.env.MONGODB_URI;
  if (!uri) throw new Error('Set MONGODB_URI in backend/.env');

  const adminEmail = (process.env.SEED_ADMIN_EMAIL || 'admin@buytogether.com')
    .toLowerCase()
    .trim();
  const adminPassword = process.env.SEED_ADMIN_PASSWORD || 'Admin@1234567890';
  const adminName = process.env.SEED_ADMIN_NAME || 'Super Admin';
  if (adminPassword.length < 16) {
    throw new Error('SEED_ADMIN_PASSWORD must be at least 16 characters');
  }

  await mongoose.connect(uri, { serverSelectionTimeoutMS: 15000 });
  const db = mongoose.connection.db;
  console.log(`\nConnected to database: ${mongoose.connection.name}\n`);

  await createIndexes(db);

  const demoHash = await bcrypt.hash(DEMO_PASSWORD, 12);
  const adminHash = await bcrypt.hash(adminPassword, 12);

  const USER_DEFS = [
    {
      key: 'admin',
      fullName: adminName,
      email: adminEmail,
      roles: ['CUSTOMER', 'ADMIN', 'SUPER_ADMIN'],
      passwordHash: adminHash,
      phone: '+91 90000 00001',
    },
    {
      key: 'seller1',
      fullName: 'Raj Malhotra',
      email: 'raj@adonelectronics.com',
      roles: ['CUSTOMER', 'SELLER'],
      passwordHash: demoHash,
      phone: '+91 90000 00002',
    },
    {
      key: 'seller2',
      fullName: 'Meera Kapoor',
      email: 'meera@urbanfurniture.com',
      roles: ['CUSTOMER', 'SELLER'],
      passwordHash: demoHash,
      phone: '+91 90000 00003',
    },
    {
      key: 'seller3',
      fullName: 'Arjun Verma',
      email: 'arjun@pendingstore.com',
      roles: ['CUSTOMER'],
      passwordHash: demoHash,
      phone: '+91 90000 00004',
    },
    {
      key: 'customer1',
      fullName: 'Aarav Sharma',
      email: 'aarav@example.com',
      roles: ['CUSTOMER'],
      passwordHash: demoHash,
      phone: '+91 90000 00005',
    },
    {
      key: 'customer2',
      fullName: 'Diya Patel',
      email: 'diya@example.com',
      roles: ['CUSTOMER'],
      passwordHash: demoHash,
      phone: '+91 90000 00006',
    },
    {
      key: 'customer3',
      fullName: 'Kabir Singh',
      email: 'kabir@example.com',
      roles: ['CUSTOMER'],
      passwordHash: demoHash,
      phone: '+91 90000 00007',
    },
    {
      key: 'customer4',
      fullName: 'Nisha Rao',
      email: 'nisha@example.com',
      roles: ['CUSTOMER'],
      passwordHash: demoHash,
      phone: '+91 90000 00008',
    },
  ];

  const userIds = {};
  for (const user of USER_DEFS) {
    const email = user.email.toLowerCase().trim();
    await db.collection('users').updateOne(
      { email },
      {
        $set: {
          fullName: user.fullName,
          email,
          passwordHash: user.passwordHash,
          roles: user.roles,
          status: 'ACTIVE',
          phone: user.phone,
          updatedAt: now,
        },
        $setOnInsert: { createdAt: now, wishlist: [] },
        $unset: {
          refreshTokenHash: '',
          passwordResetTokenHash: '',
          passwordResetExpiresAt: '',
        },
      },
      { upsert: true },
    );
    const saved = await db.collection('users').findOne({ email }, { projection: { _id: 1 } });
    userIds[user.key] = saved._id;
  }
  const demoUserIds = Object.values(userIds);

  // Remove demo-authored reviews first so old orders can be rebuilt safely.
  await db.collection('reviews').deleteMany({ userId: { $in: demoUserIds } });

  const sellerIds = {};
  for (const seller of SELLER_DEFS) {
    const { key, ...fields } = seller;
    await db.collection('seller_profiles').updateOne(
      { userId: userIds[key] },
      {
        $set: { ...fields, documents: [], updatedAt: now },
        $setOnInsert: { createdAt: now },
      },
      { upsert: true },
    );
    const saved = await db
      .collection('seller_profiles')
      .findOne({ userId: userIds[key] }, { projection: { _id: 1 } });
    sellerIds[key] = saved._id;
  }

  for (const [sortOrder, [name, slug]] of CATEGORY_DEFS.entries()) {
    await db.collection('categories').updateOne(
      { slug },
      {
        $set: {
          name,
          description: `${name} group buying deals`,
          isActive: true,
          sortOrder,
          updatedAt: now,
        },
        $setOnInsert: { createdAt: now },
      },
      { upsert: true },
    );
  }
  await db.collection('categories').updateMany(
    { slug: { $nin: CATEGORY_DEFS.map(([, slug]) => slug) } },
    { $set: { isActive: false, updatedAt: now } },
  );
  const categoryDocs = await db.collection('categories').find({}).toArray();
  const categoryIds = Object.fromEntries(
    categoryDocs.map((category) => [category.slug, category._id]),
  );

  const productIds = {};
  for (const product of PRODUCT_DEFS) {
    const { key, sellerKey, categorySlug, ...fields } = product;
    await db.collection('products').updateOne(
      { slug: fields.slug },
      {
        $set: {
          ...fields,
          sellerId: sellerIds[sellerKey],
          categoryId: categoryIds[categorySlug],
          updatedAt: now,
        },
        $setOnInsert: { createdAt: now },
      },
      { upsert: true },
    );
    const saved = await db
      .collection('products')
      .findOne({ slug: fields.slug }, { projection: { _id: 1 } });
    productIds[key] = saved._id;
  }

  const campaignIds = {};
  const campaignDocs = {};
  for (const campaign of CAMPAIGN_DEFS) {
    const { key, sellerKey, productKey, ...fields } = campaign;
    const filter = { productId: productIds[productKey], sellerId: sellerIds[sellerKey] };
    await db.collection('campaigns').updateOne(
      filter,
      {
        $set: {
          ...fields,
          sellerId: sellerIds[sellerKey],
          productId: productIds[productKey],
          updatedAt: now,
        },
        $setOnInsert: { createdAt: now },
      },
      { upsert: true },
    );
    const saved = await db.collection('campaigns').findOne(filter);
    campaignIds[key] = saved._id;
    campaignDocs[key] = saved;
    await db.collection('campaign_members').deleteMany({ campaignId: saved._id });
    await db.collection('orders').deleteMany({ campaignId: saved._id });
  }

  for (const member of MEMBER_DEFS) {
    await db.collection('campaign_members').insertOne({
      campaignId: campaignIds[member.campaignKey],
      userId: userIds[member.userKey],
      quantity: 1,
      membershipStatus: member.membershipStatus,
      joinedAt: days(-3),
      createdAt: days(-3),
      updatedAt: now,
    });
  }

  const orderIds = {};
  for (const order of ORDER_DEFS) {
    const campaign = campaignDocs[order.campaignKey];
    const _id = new ObjectId();
    orderIds[order.key] = _id;
    await db.collection('orders').insertOne({
      _id,
      campaignId: campaignIds[order.campaignKey],
      userId: userIds[order.userKey],
      sellerId: campaign.sellerId,
      quantity: 1,
      unitPrice: order.unitPrice,
      totalAmount: order.unitPrice,
      orderStatus: order.orderStatus,
      paymentStatus: 'NOT_REQUIRED',
      createdAt: days(-2),
      updatedAt: now,
    });
  }

  await db.collection('reviews').insertMany([
    {
      productId: productIds.dining,
      userId: userIds.customer1,
      orderId: orderIds['dining-customer1'],
      rating: 5,
      comment:
      'The flat was as described and the group purchase process was straightforward.',
      createdAt: days(-2),
      updatedAt: days(-2),
    },
    {
      productId: productIds.dining,
      userId: userIds.customer2,
      orderId: orderIds['dining-customer2'],
      rating: 4,
      comment:
      'The location and society amenities are excellent. The seller answered our questions promptly.',
      createdAt: days(-1),
      updatedAt: days(-1),
    },
  ]);

  const previousRequests = await db
    .collection('group_requests')
    .find({ createdBy: { $in: demoUserIds } }, { projection: { _id: 1 } })
    .toArray();
  if (previousRequests.length) {
    await db.collection('seller_offers').deleteMany({
      groupRequestId: { $in: previousRequests.map((request) => request._id) },
    });
    await db.collection('group_requests').deleteMany({
      createdBy: { $in: demoUserIds },
    });
  }

  const requestIds = {};
  for (const request of REQUEST_DEFS) {
    const {
      key,
      userKey,
      categorySlug,
      participants,
      ...fields
    } = request;
    const _id = new ObjectId();
    requestIds[key] = _id;
    await db.collection('group_requests').insertOne({
      _id,
      ...fields,
      createdBy: userIds[userKey],
      categoryId: categoryIds[categorySlug],
      participants: participants.map((participant) => userIds[participant]),
      participantCount: participants.length,
      status: 'OPEN',
      createdAt: days(-4),
      updatedAt: now,
    });
  }

  for (const offer of OFFER_DEFS) {
    const { requestKey, sellerKey, ...fields } = offer;
    await db.collection('seller_offers').insertOne({
      ...fields,
      groupRequestId: requestIds[requestKey],
      sellerId: sellerIds[sellerKey],
      status: 'PENDING',
      createdAt: days(-2),
      updatedAt: now,
    });
  }

  const customerKeys = ['customer1', 'customer2', 'customer3', 'customer4'];
  const customerIds = customerKeys.map((key) => userIds[key]);
  await db.collection('addresses').deleteMany({ userId: { $in: customerIds } });
  await db.collection('addresses').insertMany([
    {
      userId: userIds.customer1,
      label: 'Home',
      recipientName: 'Aarav Sharma',
      phone: '+91 90000 00005',
      line1: 'B-42, Green Park Extension',
      line2: 'Near Metro Station',
      city: 'New Delhi',
      state: 'Delhi',
      pincode: '110016',
      isDefault: true,
      createdAt: now,
      updatedAt: now,
    },
    {
      userId: userIds.customer1,
      label: 'Office',
      recipientName: 'Aarav Sharma',
      phone: '+91 90000 00005',
      line1: '8th Floor, Cyber Hub',
      city: 'Gurugram',
      state: 'Haryana',
      pincode: '122002',
      isDefault: false,
      createdAt: now,
      updatedAt: now,
    },
    {
      userId: userIds.customer2,
      label: 'Home',
      recipientName: 'Diya Patel',
      phone: '+91 90000 00006',
      line1: '14, Hill Road, Bandra West',
      city: 'Mumbai',
      state: 'Maharashtra',
      pincode: '400050',
      isDefault: true,
      createdAt: now,
      updatedAt: now,
    },
    {
      userId: userIds.customer3,
      label: 'Home',
      recipientName: 'Kabir Singh',
      phone: '+91 90000 00007',
      line1: 'C-9, Lajpat Nagar II',
      city: 'New Delhi',
      state: 'Delhi',
      pincode: '110024',
      isDefault: true,
      createdAt: now,
      updatedAt: now,
    },
    {
      userId: userIds.customer4,
      label: 'Home',
      recipientName: 'Nisha Rao',
      phone: '+91 90000 00008',
      line1: '22, Indiranagar 100 Feet Road',
      city: 'Bengaluru',
      state: 'Karnataka',
      pincode: '560038',
      isDefault: true,
      createdAt: now,
      updatedAt: now,
    },
  ]);

  await db.collection('users').updateOne(
    { _id: userIds.customer1 },
    { $set: { wishlist: [productIds.headphones, productIds.chair] } },
  );
  await db.collection('users').updateOne(
    { _id: userIds.customer2 },
    { $set: { wishlist: [productIds.tv, productIds.dining] } },
  );
  await db.collection('users').updateOne(
    { _id: userIds.customer3 },
    { $set: { wishlist: [productIds.laptop] } },
  );
  await db.collection('users').updateOne(
    { _id: userIds.customer4 },
    { $set: { wishlist: [productIds.vacuum] } },
  );

  await db.collection('notifications').deleteMany({ userId: { $in: demoUserIds } });
  await db.collection('notifications').insertMany([
    {
      userId: userIds.customer1,
      title: 'Your group deal is unlocked',
      message:
        'Samsung 55-inch TV group deal qualified. Confirm your individual order to continue.',
      type: 'CAMPAIGN_QUALIFIED',
      data: { campaignId: String(campaignIds.tvQualified) },
      isRead: false,
      createdAt: days(-1),
      updatedAt: days(-1),
    },
    {
      userId: userIds.customer1,
      title: 'A seller responded to your group request',
      message:
        'Urban Furniture Hub sent an offer for PPC cement bags for residential construction.',
      type: 'SELLER_OFFER',
      data: {
        groupRequestId: String(requestIds.officeChairs),
      },
      isRead: false,
      createdAt: days(-2),
      updatedAt: days(-2),
    },
    {
      userId: userIds.customer1,
      title: 'Your order is completed',
      message: 'Your 2 BHK flat purchase is completed. You can leave a review.',
      type: 'ORDER_STATUS',
      data: { orderId: String(orderIds['dining-customer1']) },
      isRead: true,
      createdAt: days(-2),
      updatedAt: days(-2),
    },
    {
      userId: userIds.customer2,
      title: 'Your group deal is unlocked',
      message:
        'Samsung 55-inch TV group deal qualified. Confirm your individual order to continue.',
      type: 'CAMPAIGN_QUALIFIED',
      data: { campaignId: String(campaignIds.tvQualified) },
      isRead: false,
      createdAt: days(-1),
      updatedAt: days(-1),
    },
    {
      userId: userIds.customer3,
      title: 'Your group deal is unlocked',
      message:
        'Samsung 55-inch TV group deal qualified. Confirm your individual order to continue.',
      type: 'CAMPAIGN_QUALIFIED',
      data: { campaignId: String(campaignIds.tvQualified) },
      isRead: true,
      createdAt: days(-1),
      updatedAt: days(-1),
    },
    {
      userId: userIds.customer4,
      title: 'Your group deal is unlocked',
      message:
        'Samsung 55-inch TV group deal qualified. Confirm your individual order to continue.',
      type: 'CAMPAIGN_QUALIFIED',
      data: { campaignId: String(campaignIds.tvQualified) },
      isRead: false,
      createdAt: days(-1),
      updatedAt: days(-1),
    },
    {
      userId: userIds.seller1,
      title: 'A customer joined your campaign',
      message: 'A customer joined “Sony headphones — Delhi bulk buy”.',
      type: 'CAMPAIGN_MEMBER_JOINED',
      data: { campaignId: String(campaignIds.headphones) },
      isRead: false,
      createdAt: days(-2),
      updatedAt: days(-2),
    },
    {
      userId: userIds.seller1,
      title: 'A buyer confirmed an order',
      message: 'A buyer confirmed an order in “Samsung 55-inch TV group deal”.',
      type: 'ORDER_STATUS',
      data: { orderId: String(orderIds['tv-customer3']) },
      isRead: false,
      createdAt: days(-1),
      updatedAt: days(-1),
    },
    {
      userId: userIds.seller2,
      title: 'A customer joined your campaign',
      message: 'A customer joined “Bulk cement for building projects”.',
      type: 'CAMPAIGN_MEMBER_JOINED',
      data: { campaignId: String(campaignIds.chairs) },
      isRead: true,
      createdAt: days(-3),
      updatedAt: days(-3),
    },
    {
      userId: userIds.seller2,
      title: 'Your campaign completed',
      message: '“2 BHK flat group buy in Mumbai” has completed.',
      type: 'CAMPAIGN_COMPLETED',
      data: { campaignId: String(campaignIds.diningCompleted) },
      isRead: true,
      createdAt: days(-1),
      updatedAt: days(-1),
    },
  ]);

  const counts = {};
  for (const name of [
    'users',
    'seller_profiles',
    'categories',
    'products',
    'campaigns',
    'campaign_members',
    'orders',
    'reviews',
    'group_requests',
    'seller_offers',
    'addresses',
    'notifications',
  ]) {
    counts[name] = await db.collection(name).countDocuments();
  }

  console.log('Demo data ready.\n');
  console.log('Logins:');
  console.log(`  Admin     ${adminEmail} / (SEED_ADMIN_PASSWORD from backend/.env)`);
  console.log(`  Seller 1  raj@adonelectronics.com / ${DEMO_PASSWORD}`);
  console.log(`  Seller 2  meera@urbanfurniture.com / ${DEMO_PASSWORD}`);
  console.log(`  Seller 3  arjun@pendingstore.com / ${DEMO_PASSWORD}  (pending approval)`);
  console.log(`  Customer  aarav@example.com / ${DEMO_PASSWORD}`);
  console.log(`  Customer  diya@example.com / ${DEMO_PASSWORD}`);
  console.log(`  Customer  kabir@example.com / ${DEMO_PASSWORD}`);
  console.log(`  Customer  nisha@example.com / ${DEMO_PASSWORD}\n`);
  console.log('Collection counts:');
  for (const [name, count] of Object.entries(counts)) {
    console.log(`  ${name.padEnd(18)} ${count}`);
  }
  console.log('');
}

run()
  .catch((error) => {
    console.error(`\nSeed failed: ${error.message}\n`);
    process.exitCode = 1;
  })
  .finally(() => mongoose.disconnect());
