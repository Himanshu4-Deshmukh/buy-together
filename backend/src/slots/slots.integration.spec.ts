import { Types } from 'mongoose';
import mongoose from 'mongoose';
import { AutomobileBooking, AutomobileBookingSchema, Booking, BookingSchema, Category, CategorySchema, Notification, NotificationSchema, Product, ProductSchema, Slot, SlotMember, SlotMemberSchema, SlotSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { SlotsService } from './slots.service';
import { lastJoinDateFromDeadline } from './deadline.util';
import { BookingsService } from '../bookings/bookings.service';
const { assertSafeDatabaseUri, OVERRIDE_FLAG } = require('../../scripts/database-safety');

const testDatabaseUri = process.env.MONGODB_TEST_URI;
if (testDatabaseUri) assertSafeDatabaseUri(testDatabaseUri, process.argv.includes(OVERRIDE_FLAG), 'MONGODB_TEST_URI');
const integration = testDatabaseUri ? describe : describe.skip;

integration('slot booking integration', () => {
  let connection: mongoose.Connection;
  let service: SlotsService;
  let slots: any;
  let members: any;
  let bookings: any;
  let products: any;
  let categories: any;
  let notifications: any;
  let automobileBookings: any;
  let categoryId: Types.ObjectId;
  const prefix = `slot_it_${Date.now()}`;

  const useCollection = (schema: mongoose.Schema, collection: string) => {
    const copy = schema.clone();
    copy.set('collection', `${prefix}_${collection}`);
    return copy;
  };

  beforeAll(async () => {
    connection = await mongoose.createConnection(testDatabaseUri!).asPromise();
    slots = connection.model(Slot.name, useCollection(SlotSchema, 'slots'));
    members = connection.model(SlotMember.name, useCollection(SlotMemberSchema, 'members'));
    bookings = connection.model(Booking.name, useCollection(BookingSchema, 'bookings'));
    products = connection.model(Product.name, useCollection(ProductSchema, 'products'));
    categories = connection.model(Category.name, useCollection(CategorySchema, 'categories'));
    notifications = connection.model(Notification.name, useCollection(NotificationSchema, 'notifications'));
    automobileBookings = connection.model(AutomobileBooking.name, useCollection(AutomobileBookingSchema, 'automobile_bookings'));
    connection.model(User.name, useCollection(UserSchema, 'users'));
    service = new SlotsService(slots, members, bookings, products, categories, notifications, { get: (_key: string, fallback: number) => fallback } as any, { toUser: jest.fn(), toAdmins: jest.fn(), notification: jest.fn() } as any);
    categoryId = new Types.ObjectId();
    await categories.create({ _id: categoryId, name: prefix, slug: prefix, isActive: true });
  }, 30000);

  afterAll(async () => {
    if (connection) {
      for (const model of [slots, members, bookings, products, categories, notifications, automobileBookings]) if (model) await model.deleteMany({});
      await connection.close();
    }
  });

  const createSlot = (userId = new Types.ObjectId().toString(), productId?: string, minParticipants = 1) => service.create(userId, {
    categoryId: categoryId.toString(), ...(productId && { productId }), minParticipants, productName: 'Integration test item',
    description: 'Slot lifecycle test item', quantityPerUser: 1, city: 'Test City',
    lastDate: new Date(Date.now() + (5 * 60 + 30) * 60_000 + 7 * 86_400_000).toISOString().slice(0, 10),
  });

  const expectNoPrivateSlotDiscounts = (slot: any) => {
    for (const key of ['finalDiscountPercent', 'perDayIncreasePercent', 'baseDiscountPercent', 'lockedDiscountPercent']) {
      expect(slot).not.toHaveProperty(key);
    }
  };

  it('admits concurrent unique joins and keeps the participant counter in sync', async () => {
    const creatorId = new Types.ObjectId().toString();
    const slot: any = await createSlot(creatorId);
    expect(slot.slot.lastJoinDate).toMatch(/^\d{4}-\d{2}-\d{2}$/);
    expect(lastJoinDateFromDeadline(slot.slot.deadline)).toBe(slot.slot.lastJoinDate);
    expect(slot.congratulation.message).toContain('Congrats! You got 1.00% discount on Integration test item.');
    expect(await notifications.countDocuments({ dedupeKey: `slot-congrats:${slot.slot._id}:${creatorId}` })).toBe(1);
    const userIds = Array.from({ length: 12 }, () => new Types.ObjectId().toString());
    const results = await Promise.allSettled(userIds.map((userId) => service.join(String(slot.slot._id), userId)));
    expect(results.filter((result) => result.status === 'fulfilled')).toHaveLength(userIds.length);
    expect(await members.countDocuments({ slotId: slot.slot._id })).toBe(userIds.length + 1);
    expect((await slots.findById(slot.slot._id)).participantCount).toBe(userIds.length + 1);
    await expect(service.join(String(slot.slot._id), userIds[0])).rejects.toThrow('already joined');
    expect(await notifications.countDocuments({ type: 'SLOT_CONGRATULATIONS', 'data.slotId': String(slot.slot._id) })).toBe(userIds.length + 1);
  }, 30000);

  it('rejects slot creation for a listing category and excludes listing slots from public and personal lists', async () => {
    const listingCategory = await categories.create({
      name: `${prefix} Flat and Plot`, slug: `${prefix}-listing`, kind: 'LISTING', isActive: true,
    });
    const ownerId = new Types.ObjectId();
    const invalidCreate = {
      categoryId: String(listingCategory._id), productName: 'Listing category item',
      description: 'This category is for property listings only.', quantityPerUser: 1,
      city: 'Listing Test City', lastDate: new Date(Date.now() + 8 * 86_400_000).toISOString().slice(0, 10),
    };
    await expect(service.create(ownerId.toString(), invalidCreate as any))
      .rejects.toThrow('This category is for property listings and does not accept group slots');

    const listingSlot = await slots.create({
      creatorId: ownerId, categoryId: listingCategory._id, productName: 'Legacy property slot',
      description: 'A slot created before the category became a listing category.',
      quantityPerUser: 1, city: 'Listing Test City', deadline: new Date(Date.now() + 86_400_000),
      participantCount: 1, status: 'OPEN',
    });
    await members.create({ slotId: listingSlot._id, userId: ownerId, quantityPerUser: 1 });

    const publicRows = await service.list(undefined, 'Listing Test City');
    const mine = await service.mine(ownerId.toString());
    expect(publicRows).toEqual([]);
    expect(mine.items).toEqual([]);
    await expect(service.get(String(listingSlot._id))).rejects.toThrow('Slot not found');
  }, 30000);

  it('does not book a member who leaves, and rejects leave/join after the buying period', async () => {
    const owner = new Types.ObjectId().toString();
    const guest = new Types.ObjectId().toString();
    const slot: any = await createSlot(owner);
    const detail: any = await service.get(String(slot.slot._id), owner);
    expect(detail.isMember).toBe(true);
    expect(detail.myBookingId).toBeNull();
    expect(detail.minParticipants).toBe(1);
    expect(detail.serverTime).toBeInstanceOf(Date);
    await service.join(String(slot.slot._id), guest);
    await service.leave(String(slot.slot._id), guest);
    expect((await slots.findById(slot.slot._id)).participantCount).toBe(1);
    await slots.updateOne({ _id: slot.slot._id }, { $set: { deadline: new Date(Date.now() - 1000) } });
    await expect(service.join(String(slot.slot._id), new Types.ObjectId().toString())).rejects.toThrow('buying period has ended');
    await expect(service.leave(String(slot.slot._id), owner)).rejects.toThrow('buying period is open');
    await service.closeOne(String(slot.slot._id));
    expect(await bookings.countDocuments({ slotId: slot.slot._id })).toBe(1);
    expect(await bookings.exists({ slotId: slot.slot._id, userId: guest })).toBeFalsy();
  }, 30000);

  it('omits private discount fields from every slot response shape', async () => {
    const owner = new Types.ObjectId().toString();
    const guest = new Types.ObjectId().toString();
    const created: any = await createSlot(owner);
    expectNoPrivateSlotDiscounts(created.slot);
    expect(created.congratulation).not.toHaveProperty('finalDiscountPercent');
    expectNoPrivateSlotDiscounts(await service.get(String(created.slot._id), owner));
    const listed = await service.list(categoryId.toString());
    expectNoPrivateSlotDiscounts(listed.find((row: any) => String(row._id) === String(created.slot._id)));
    expect(listed.find((row: any) => String(row._id) === String(created.slot._id)).isMember).toBe(false);
    const joinedList = await service.list(categoryId.toString(), undefined, owner);
    expect(joinedList.find((row: any) => String(row._id) === String(created.slot._id)).isMember).toBe(true);
    const mine = await service.mine(owner);
    expectNoPrivateSlotDiscounts(mine.items.find((row: any) => row.id === String(created.slot._id)));
    const joined: any = await service.join(String(created.slot._id), guest);
    expectNoPrivateSlotDiscounts(joined.slot);
    expect(joined.congratulation).not.toHaveProperty('finalDiscountPercent');
    expect(joined.congratulation.message).toContain('keeps growing every day during the buying period');
    expectNoPrivateSlotDiscounts(await service.leave(String(created.slot._id), guest));
    expect(service.configuration()).not.toHaveProperty('finalDiscountPercent');
  }, 30000);

  it('returns only recent member slots in state order with cursor pagination', async () => {
    const owner = new Types.ObjectId();
    const otherUser = new Types.ObjectId();
    const now = new Date();
    const addMemberSlot = async (
      userId: Types.ObjectId,
      status: 'OPEN' | 'CLOSED' | 'CANCELLED',
      options: { deadline?: Date; joinedAt?: Date; cancelledAt?: Date; revealedAt?: Date; hidden?: boolean } = {},
    ) => {
      const slotId = new Types.ObjectId();
      const joinedAt = options.joinedAt ?? new Date(now.getTime() - 60_000);
      const deadline = options.deadline ?? new Date(now.getTime() + 4 * 86_400_000);
      await slots.create({
        _id: slotId,
        creatorId: new Types.ObjectId(),
        categoryId,
        productName: `Mine ${status} ${slotId.toString().slice(-4)}`,
        description: 'My slot pagination fixture',
        quantityPerUser: 1,
        city: 'Test City',
        deadline,
        participantCount: 1,
        status,
        ...(status === 'CLOSED' && { closedAt: new Date(now.getTime() - 2 * 86_400_000) }),
        ...(status === 'CANCELLED' && { cancelledAt: options.cancelledAt }),
      });
      await members.create({ slotId, userId, quantityPerUser: 1, joinedAt });
      if (status === 'CLOSED') {
        const discountRevealAt = options.revealedAt ?? new Date(now.getTime() + 86_400_000);
        await bookings.create({
          slotId,
          userId,
          categoryId,
          productName: 'Closed member slot',
          quantityPerUser: 1,
          lockedDiscountPercent: 1.5,
          slotDeadline: deadline,
          discountRevealAt,
          discountVisible: options.hidden !== true,
        });
      }
      return String(slotId);
    };

    const openSoon = await addMemberSlot(owner, 'OPEN', { deadline: new Date(now.getTime() + 86_400_000) });
    const openLater = await addMemberSlot(owner, 'OPEN', { deadline: new Date(now.getTime() + 3 * 86_400_000) });
    const hiddenClosed = await addMemberSlot(owner, 'CLOSED', { hidden: true, deadline: new Date(now.getTime() + 5 * 86_400_000), joinedAt: new Date(now.getTime() - 2 * 60_000) });
    const freshRevealed = await addMemberSlot(owner, 'CLOSED', { revealedAt: new Date(now.getTime() - 6 * 86_400_000), deadline: new Date(now.getTime() + 6 * 86_400_000), joinedAt: new Date(now.getTime() - 3 * 60_000) });
    const oldRevealed = await addMemberSlot(owner, 'CLOSED', { revealedAt: new Date(now.getTime() - 8 * 86_400_000) });
    const recentCancelled = await addMemberSlot(owner, 'CANCELLED', { cancelledAt: new Date(now.getTime() - 2 * 86_400_000), joinedAt: new Date(now.getTime() - 4 * 60_000) });
    const oldCancelled = await addMemberSlot(owner, 'CANCELLED', { cancelledAt: new Date(now.getTime() - 4 * 86_400_000) });
    await addMemberSlot(otherUser, 'OPEN');

    const first = await service.mine(String(owner), 2);
    expect(first.items.map((row: any) => row.id)).toEqual([openSoon, openLater]);
    expect(first.hasMore).toBe(true);
    expect(first.nextCursor).toBe(openLater);
    const second = await service.mine(String(owner), 2, first.nextCursor);
    expect(second.items.map((row: any) => row.id)).toEqual([freshRevealed, hiddenClosed]);

    const all = await service.mine(String(owner), 50);
    const byId = new Map(all.items.map((row: any) => [row.id, row]));
    expect([...byId.keys()]).toEqual([openSoon, openLater, freshRevealed, hiddenClosed, recentCancelled]);
    expect(byId.get(hiddenClosed)).toMatchObject({ status: 'CLOSED', discountStatus: 'BEING_FINALISED', myBookingId: expect.any(String) });
    expect(byId.get(freshRevealed)).toMatchObject({ status: 'CLOSED', discountStatus: 'READY', myBookingId: expect.any(String) });
    expect(byId.get(recentCancelled)).toMatchObject({ status: 'CANCELLED', cancelReason: null });
    for (const slot of all.items) expectNoPrivateSlotDiscounts(slot);
    expect(byId.has(oldRevealed)).toBe(false);
    expect(byId.has(oldCancelled)).toBe(false);
  }, 30000);

  it('cancels below the minimum and sends no booking', async () => {
    const owner = new Types.ObjectId().toString();
    const slot: any = await createSlot(owner, undefined, 2);
    await slots.updateOne({ _id: slot.slot._id }, { $set: { deadline: new Date(Date.now() - 1000) } });
    await service.closeOne(String(slot.slot._id));
    const cancelled = await slots.findById(slot.slot._id);
    expect(cancelled.status).toBe('CANCELLED');
    expect(cancelled.cancelReason).toContain('Minimum of 2 participants');
    expect(await bookings.countDocuments({ slotId: slot.slot._id })).toBe(0);
    expect(await notifications.countDocuments({ type: 'SLOT_CANCELLED', 'data.slotId': String(slot.slot._id) })).toBe(1);
    expect((await service.get(String(slot.slot._id), owner)).cancelReason).toContain('Minimum of 2 participants');
  }, 30000);

  it('closes twice without duplicate bookings or secret-bearing notifications', async () => {
    const slot: any = await createSlot();
    for (let i = 0; i < 4; i++) await service.join(String(slot.slot._id), new Types.ObjectId().toString());
    await slots.updateOne({ _id: slot.slot._id }, { $set: { deadline: new Date(Date.now() - 1000) } });
    await Promise.all([service.closeOne(String(slot.slot._id)), service.closeOne(String(slot.slot._id))]);
    expect(await bookings.countDocuments({ slotId: slot.slot._id })).toBe(5);
    expect(await notifications.countDocuments({ type: 'BOOKING_CONFIRMED', 'data.slotId': String(slot.slot._id) })).toBe(5);
    expect(await notifications.countDocuments({ type: 'SLOT_CONGRATULATIONS', 'data.slotId': String(slot.slot._id) })).toBe(5);
    const closed = await slots.findById(slot.slot._id);
    expect(closed.status).toBe('CLOSED');
    expect(closed.lockedDiscountPercent).toBe(1.5);
    expect(closed.discountRevealAt.getTime()).toBe(closed.closedAt.getTime() + 7 * 24 * 60 * 60 * 1000);
    expectNoPrivateSlotDiscounts(await service.get(String(slot.slot._id)));
    const closeNotice = await notifications.findOne({ type: 'BOOKING_CONFIRMED', 'data.slotId': String(slot.slot._id) }).lean();
    expect(closeNotice.message).toContain('Your final discount will appear in My Bookings within 7 days.');
    expect(closeNotice.message).not.toMatch(/\d+(?:\.\d+)?%/);
    await service.closeOne(String(slot.slot._id));
    expect(await bookings.countDocuments({ slotId: slot.slot._id })).toBe(5);
    expect(await notifications.countDocuments({ type: 'BOOKING_CONFIRMED', 'data.slotId': String(slot.slot._id) })).toBe(5);
  }, 30000);

  it('admin close finalizes joined users with the chosen discount and rejects a second close', async () => {
    const created: any = await createSlot();
    const participant = new Types.ObjectId().toString();
    await service.join(String(created.slot._id), participant);
    await service.closeAndFinalize(String(created.slot._id), 4.25);
    expect(await bookings.countDocuments({ slotId: created.slot._id })).toBe(2);
    expect(await bookings.countDocuments({ slotId: created.slot._id, fulfillmentStatus: 'PENDING', lockedDiscountPercent: 4.25 })).toBe(2);
    expect(await notifications.countDocuments({ type: 'BOOKING_CONFIRMED', 'data.slotId': String(created.slot._id) })).toBe(2);
    await expect(service.closeAndFinalize(String(created.slot._id))).rejects.toThrow('already CLOSED');
    expect(await bookings.countDocuments({ slotId: created.slot._id })).toBe(2);
  }, 30000);

  it('rejects admin close for a cancelled slot', async () => {
    const created: any = await createSlot();
    await slots.updateOne({ _id: created.slot._id }, { $set: { status: 'CANCELLED' } });
    await expect(service.closeAndFinalize(String(created.slot._id))).rejects.toThrow('already CANCELLED');
    expect(await bookings.countDocuments({ slotId: created.slot._id })).toBe(0);
  }, 30000);

  it('hides booking discounts until reveal and sends one reveal notification across repeated cron runs', async () => {
    const owner = new Types.ObjectId().toString();
    const productId = new Types.ObjectId();
    await products.create({ _id: productId, sellerId: new Types.ObjectId(), categoryId, name: 'Reveal item', slug: `${prefix}_reveal`, description: 'Reveal test item', regularPrice: 100, city: 'Test City', status: 'ACTIVE', maxDiscountPercent: 1.5 });
    const created: any = await createSlot(owner, productId.toString());
    await slots.updateOne({ _id: created.slot._id }, { $set: { deadline: new Date(Date.now() - 1000) } });
    await service.closeOne(String(created.slot._id));
    const raw = await bookings.findOne({ slotId: created.slot._id }).lean();
    expect(raw.discountVisible).toBe(false);
    expect(raw.lockedDiscountPercent).toBe(1.5);
    const api = new BookingsService(bookings, slots, categories, connection.model(User.name) as any, notifications, {} as any, { toUser: jest.fn(), toAdmins: jest.fn(), notification: jest.fn() } as any, automobileBookings);
    const beforeList: any[] = await api.mine(owner);
    const before = beforeList[0];
    expect(before.discountStatus).toBe('BEING_FINALISED');
    expect(before.discountRevealAt).toBeTruthy();
    expect(before).not.toHaveProperty('lockedDiscountPercent');
    expect(before).not.toHaveProperty('finalPrice');
    const beforeDetail: any = await api.get(String(raw._id), owner);
    expect(beforeDetail).not.toHaveProperty('lockedDiscountPercent');
    expect(beforeDetail).not.toHaveProperty('finalPrice');

    const revealAt = new Date(raw.discountRevealAt.getTime() + 1);
    await service.revealDueBookingDiscounts(revealAt);
    await service.revealDueBookingDiscounts(revealAt);
    const after: any = await api.get(String(raw._id), owner);
    expect(after.discountStatus).toBe('READY');
    expect(after.lockedDiscountPercent).toBe(1.5);
    expect(after.finalPrice).toBeCloseTo(98.5, 8);
    expect(await notifications.countDocuments({ type: 'DISCOUNT_REVEALED', 'data.bookingId': String(raw._id) })).toBe(1);
  }, 30000);

  it('caps the final discount with a linked product and stores discounted final price', async () => {
    const productId = new Types.ObjectId();
    await products.create({ _id: productId, sellerId: new Types.ObjectId(), categoryId, name: 'Capped item', slug: prefix, description: 'Product with discount cap', regularPrice: 100, city: 'Test City', status: 'ACTIVE', maxDiscountPercent: 1.2 });
    const slot: any = await createSlot(new Types.ObjectId().toString(), productId.toString());
    await slots.updateOne({ _id: slot.slot._id }, { $set: { deadline: new Date(Date.now() - 1000) } });
    await service.closeOne(String(slot.slot._id));
    const booking = await bookings.findOne({ slotId: slot.slot._id });
    expect(booking.lockedDiscountPercent).toBe(1.2);
    expect(booking.productUnitPrice).toBe(100);
    expect(booking.finalPrice).toBeCloseTo(98.8, 8);
    const detail: any = await service.get(String(slot.slot._id), String(booking.userId));
    expect(detail.myBookingId).toBe(String(booking._id));
    expect(detail.linkedProductName).toBe('Capped item');
    expect(detail.linkedProductDescription).toBe('Product with discount cap');
    expect(detail.stockQuantity).toBe(0);
  }, 30000);
});
