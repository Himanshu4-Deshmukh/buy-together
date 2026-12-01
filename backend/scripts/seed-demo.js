require('dotenv').config();
const mongoose = require('mongoose');
const bcrypt = require('bcrypt');
const { assertSafeDatabaseUri, OVERRIDE_FLAG } = require('./database-safety');

const DAY = 24 * 60 * 60 * 1000;
const now = new Date();
const inDays = (days) => new Date(now.getTime() + days * DAY);
const CATEGORIES = [
  ['Electronics & Gadgets', 'electronics-gadgets'], ['Automobile', 'automobile'],
  ['Machinery', 'machinery'], ['Construction Material', 'construction-material'],
  ['Home & Furniture', 'home-furniture'], ['Fashion', 'fashion'],
  ['Flat and Plot', 'flat-and-plot'],
];
const BASE_DISCOUNT_PERCENT = Number(process.env.BASE_DISCOUNT_PERCENT || 1.0);
const FINAL_DISCOUNT_PERCENT = Number(process.env.FINAL_DISCOUNT_PERCENT || 1.5);
const DISCOUNT_REVEAL_DELAY_DAYS = Math.min(14, Math.max(1, Number(process.env.DISCOUNT_REVEAL_DELAY_DAYS || 7)));
const discountAt = (createdAt, deadline, now) => {
  const progress = Math.min(1, Math.max(0, (now.getTime() - createdAt.getTime()) / (deadline.getTime() - createdAt.getTime())));
  return BASE_DISCOUNT_PERCENT + (FINAL_DISCOUNT_PERCENT - BASE_DISCOUNT_PERCENT) * progress;
};

async function run() {
  if (!process.env.MONGODB_URI) throw new Error('Set MONGODB_URI in backend/.env');
  assertSafeDatabaseUri(process.env.MONGODB_URI, process.argv.includes(OVERRIDE_FLAG));
  if (!process.env.SEED_DEMO_PASSWORD || !process.env.SEED_ADMIN_PASSWORD) {
    throw new Error('Set SEED_DEMO_PASSWORD and SEED_ADMIN_PASSWORD in backend/.env');
  }
  const adminEmail = (process.env.SEED_ADMIN_EMAIL || 'admin@buytogether.com').toLowerCase().trim();
  const adminPassword = process.env.SEED_ADMIN_PASSWORD;
  if (adminPassword.length < 16) throw new Error('SEED_ADMIN_PASSWORD must be at least 16 characters');
  await mongoose.connect(process.env.MONGODB_URI);
  const db = mongoose.connection.db;
  for (const legacy of ['campaigns', 'campaign_members', 'orders', 'group_requests', 'seller_offers', 'reviews']) {
    try { await db.dropCollection(legacy); }
    catch (error) { if (error.codeName !== 'NamespaceNotFound' && error.code !== 26) throw error; }
  }
  const categories = {};
  for (const [name, slug] of CATEGORIES) {
    await db.collection('categories').updateOne({ slug }, { $set: { name, slug, isActive: true, kind: slug === 'flat-and-plot' ? 'LISTING' : 'SLOT', updatedAt: now }, $setOnInsert: { createdAt: now } }, { upsert: true });
    categories[slug] = (await db.collection('categories').findOne({ slug }))._id;
  }
  try { await db.dropCollection('discount_tiers'); }
  catch (error) { if (error.codeName !== 'NamespaceNotFound' && error.code !== 26) throw error; }

  const passwordHash = await bcrypt.hash(process.env.SEED_DEMO_PASSWORD, 12);
  const userDefs = [
    { key: 'admin', name: process.env.SEED_ADMIN_NAME || 'Super Admin', email: adminEmail, roles: ['CUSTOMER', 'ADMIN', 'SUPER_ADMIN'], passwordHash: await bcrypt.hash(adminPassword, 12) },
    { key: 'aarav', name: 'Aarav Sharma', email: 'aarav@example.com', roles: ['CUSTOMER'], passwordHash },
    { key: 'diya', name: 'Diya Patel', email: 'diya@example.com', roles: ['CUSTOMER'], passwordHash },
    { key: 'kabir', name: 'Kabir Singh', email: 'kabir@example.com', roles: ['CUSTOMER'], passwordHash },
    { key: 'nisha', name: 'Nisha Rao', email: 'nisha@example.com', roles: ['CUSTOMER'], passwordHash },
  ];
  const users = {};
  for (const user of userDefs) {
    const email = user.email.toLowerCase();
    await db.collection('users').updateOne({ email }, { $set: { fullName: user.name, email, roles: user.roles, passwordHash: user.passwordHash, status: 'ACTIVE', updatedAt: now }, $setOnInsert: { createdAt: now } }, { upsert: true });
    users[user.key] = (await db.collection('users').findOne({ email }))._id;
  }

  const previousSlots = await db.collection('slots').find({ creatorId: { $in: Object.values(users) } }, { projection: { _id: 1 } }).toArray();
  const oldSlotIds = previousSlots.map((slot) => slot._id);
  if (oldSlotIds.length) {
    await db.collection('notifications').deleteMany({ 'data.slotId': { $in: oldSlotIds.map(String) }, type: { $in: ['SLOT_CONGRATULATIONS', 'BOOKING_CONFIRMED', 'DISCOUNT_REVEALED'] } });
    const oldBookings = await db.collection('bookings').find({ slotId: { $in: oldSlotIds } }, { projection: { _id: 1 } }).toArray();
    if (oldBookings.length) await db.collection('notifications').deleteMany({ dedupeKey: { $in: oldBookings.map((booking) => `booking-confirmed:${booking._id}`) } });
    await Promise.all(['slot_members', 'bookings'].map((collection) => db.collection(collection).deleteMany({ slotId: { $in: oldSlotIds } })));
    await db.collection('slots').deleteMany({ _id: { $in: oldSlotIds } });
  }

  const slotDefs = [
    { key: 'openElectronics', creator: 'aarav', category: 'electronics-gadgets', productName: 'Noise cancelling headphones', description: 'A sample slot at 25% of its lifetime.', brandModel: 'Sony WH-1000XM5', quantityPerUser: 1, city: 'New Delhi', elapsed: 0.25, members: ['aarav', 'diya'], status: 'OPEN' },
    { key: 'openFurniture', creator: 'diya', category: 'home-furniture', productName: 'Ergonomic office chairs', description: 'A sample slot at 50% of its lifetime.', brandModel: 'Adjustable mesh chair', quantityPerUser: 2, city: 'Mumbai', elapsed: 0.5, members: ['diya'], status: 'OPEN' },
    { key: 'openMachinery', creator: 'kabir', category: 'machinery', productName: 'Mini excavator', description: 'A sample slot at 75% of its lifetime.', brandModel: 'Compact excavator', quantityPerUser: 1, city: 'Pune', elapsed: 0.75, members: ['kabir', 'nisha'], status: 'OPEN' },
    { key: 'closed', creator: 'nisha', category: 'electronics-gadgets', productName: '4K Smart TV', description: 'Sample slot that recently ended.', brandModel: 'Samsung 55 inch', quantityPerUser: 1, city: 'New Delhi', elapsed: 1, members: ['nisha', 'aarav', 'diya', 'kabir'], status: 'CLOSED' },
    { key: 'revealed', creator: 'aarav', category: 'electronics-gadgets', productName: 'Wireless speaker', description: 'Sample booking with its final discount revealed.', brandModel: 'JBL Charge', quantityPerUser: 1, city: 'New Delhi', elapsed: 1, members: ['aarav', 'diya'], status: 'CLOSED', revealImmediately: true },
    { key: 'cancelled', creator: 'aarav', category: 'construction-material', productName: 'PPC cement bags', description: 'Sample cancelled slot.', brandModel: '50 kg bag', quantityPerUser: 1, city: 'Mumbai', elapsed: 0.5, members: ['aarav'], status: 'CANCELLED' },
  ];
  for (const def of slotDefs) {
    const slotId = new mongoose.Types.ObjectId();
    const count = def.members.length;
    const lifetime = 20 * DAY;
    const createdAt = new Date(now.getTime() - lifetime * def.elapsed);
    const closedAt = def.status === 'CLOSED'
      ? inDays(def.revealImmediately ? -(DISCOUNT_REVEAL_DELAY_DAYS + 1) : -1 / 1440)
      : undefined;
    const deadline = closedAt ?? new Date(createdAt.getTime() + lifetime);
    const discountRevealAt = closedAt
      ? new Date(closedAt.getTime() + DISCOUNT_REVEAL_DELAY_DAYS * DAY)
      : undefined;
    const discountVisible = Boolean(discountRevealAt && discountRevealAt <= now);
    const currentDiscount = def.status === 'OPEN'
      ? discountAt(createdAt, deadline, now)
      : BASE_DISCOUNT_PERCENT;
    await db.collection('slots').insertOne({ _id: slotId, creatorId: users[def.creator], categoryId: categories[def.category], productName: def.productName, description: def.description, brandModel: def.brandModel, quantityPerUser: def.quantityPerUser, city: def.city, createdAt, deadline, participantCount: count, status: def.status, ...(def.status === 'CLOSED' ? { lockedDiscountPercent: FINAL_DISCOUNT_PERCENT, bookingsCreatedAt: now, closedAt, discountRevealAt } : {}), updatedAt: now });
    const memberDocs = def.members.map((key) => ({ slotId, userId: users[key], quantityPerUser: def.quantityPerUser, joinedAt: createdAt, createdAt, updatedAt: now }));
    if (memberDocs.length) await db.collection('slot_members').insertMany(memberDocs);
    for (const member of memberDocs) {
      const congratulation = `Congrats! You got ${currentDiscount.toFixed(2)}% discount on ${def.productName}. It keeps growing every day during the buying period.`;
      const dedupeKey = `slot-congrats:${slotId}:${member.userId}`;
      await db.collection('notifications').updateOne({ dedupeKey }, { $setOnInsert: { userId: member.userId, title: 'Congratulations!', message: congratulation, type: 'SLOT_CONGRATULATIONS', data: { slotId: String(slotId) }, dedupeKey, isRead: false, createdAt: now, updatedAt: now } }, { upsert: true });
    }
    if (def.status === 'CLOSED') {
      for (const member of memberDocs) {
        const bookingId = new mongoose.Types.ObjectId();
        const originalPrice = 100;
        const finalPrice = originalPrice * member.quantityPerUser * (1 - FINAL_DISCOUNT_PERCENT / 100);
        await db.collection('bookings').insertOne({ _id: bookingId, slotId, userId: member.userId, categoryId: categories[def.category], productName: def.productName, quantityPerUser: member.quantityPerUser, lockedDiscountPercent: FINAL_DISCOUNT_PERCENT, productUnitPrice: originalPrice, finalPrice, slotDeadline: deadline, discountRevealAt, discountVisible, discountRevealNotified: discountVisible, createdAt: now, updatedAt: now });
        const dedupeKey = `booking-confirmed:${bookingId}`;
        await db.collection('notifications').updateOne({ dedupeKey }, { $setOnInsert: { userId: member.userId, title: 'Buying period ended', message: `Buying period ended for ${def.productName}. Your final discount will appear in My Bookings within ${DISCOUNT_REVEAL_DELAY_DAYS} days.`, type: 'BOOKING_CONFIRMED', data: { bookingId: String(bookingId), slotId: String(slotId) }, dedupeKey, isRead: false, createdAt: now, updatedAt: now } }, { upsert: true });
        if (discountVisible) {
          const revealKey = `discount-revealed:${bookingId}`;
          await db.collection('notifications').updateOne({ dedupeKey: revealKey }, { $setOnInsert: { userId: member.userId, title: 'Your final discount is ready', message: `Your final discount for ${def.productName} is ready: ${FINAL_DISCOUNT_PERCENT.toFixed(2)}%. See My Bookings.`, type: 'DISCOUNT_REVEALED', data: { bookingId: String(bookingId), slotId: String(slotId) }, dedupeKey: revealKey, isRead: false, createdAt: now, updatedAt: now } }, { upsert: true });
        }
      }
    }
  }
  const sampleProperties = [
    {
      type: 'FLAT', title: '2 BHK Flat', locality: 'Dharampeth, Nagpur', city: 'Nagpur',
      priceInr: 4500000, areaSqFt: 1050, bedrooms: 2,
      description: 'East-facing flat on the 3rd floor with covered parking, lift and 24x7 security. Close to schools and the market.',
    },
    {
      type: 'PLOT', title: 'Corner plot', locality: 'Wardha Road, Nagpur', city: 'Nagpur',
      priceInr: 1800000, areaSqFt: 1500,
      description: 'Corner residential plot with a clear title, a 30 ft road and a water connection nearby. Ideal for building your own home.',
    },
  ];
  for (const property of sampleProperties) {
    await db.collection('properties').updateOne(
      { isSample: true, title: property.title, locality: property.locality, city: property.city },
      { $set: { ...property, images: [], isFeatured: true, isSample: true, status: 'PUBLISHED', createdBy: users.admin, updatedAt: now }, $setOnInsert: { createdAt: now } },
      { upsert: true },
    );
  }
  console.log('Slot demo data ready.');
  console.log(`Admin account: ${adminEmail}`);
  console.log('Demo customer accounts are ready. Credentials are configured in the environment.');
  console.log(`Categories: ${Object.keys(categories).length}; slots: ${await db.collection('slots').countDocuments()}; properties: ${await db.collection('properties').countDocuments()}`);
}

run().catch((error) => { console.error(error?.code === 'UNSAFE_DATABASE' ? error.message : 'Demo seeding failed. Check the database and seed configuration.'); process.exitCode = 1; }).finally(() => mongoose.disconnect());
