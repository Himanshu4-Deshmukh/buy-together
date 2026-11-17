import { Types } from 'mongoose';
import mongoose from 'mongoose';
import { Booking, BookingSchema, Category, CategorySchema, Notification, NotificationSchema, Product, ProductSchema, Slot, SlotMember, SlotMemberSchema, SlotSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { SlotsService } from './slots.service';

const integration = process.env.MONGODB_URI ? describe : describe.skip;

integration('slot booking integration', () => {
  let connection: mongoose.Connection;
  let service: SlotsService;
  let slots: any;
  let members: any;
  let bookings: any;
  let products: any;
  let categories: any;
  let notifications: any;
  let categoryId: Types.ObjectId;
  const prefix = `slot_it_${Date.now()}`;

  const useCollection = (schema: mongoose.Schema, collection: string) => {
    const copy = schema.clone();
    copy.set('collection', `${prefix}_${collection}`);
    return copy;
  };

  beforeAll(async () => {
    connection = await mongoose.createConnection(process.env.MONGODB_URI!).asPromise();
    slots = connection.model(Slot.name, useCollection(SlotSchema, 'slots'));
    members = connection.model(SlotMember.name, useCollection(SlotMemberSchema, 'members'));
    bookings = connection.model(Booking.name, useCollection(BookingSchema, 'bookings'));
    products = connection.model(Product.name, useCollection(ProductSchema, 'products'));
    categories = connection.model(Category.name, useCollection(CategorySchema, 'categories'));
    notifications = connection.model(Notification.name, useCollection(NotificationSchema, 'notifications'));
    connection.model(User.name, useCollection(UserSchema, 'users'));
    service = new SlotsService(slots, members, bookings, products, categories, notifications, { get: (_key: string, fallback: number) => fallback } as any);
    categoryId = new Types.ObjectId();
    await categories.create({ _id: categoryId, name: prefix, slug: prefix, isActive: true });
  }, 30000);

  afterAll(async () => {
    if (connection) {
      for (const model of [slots, members, bookings, products, categories, notifications]) if (model) await model.deleteMany({});
      await connection.close();
    }
  });

  const createSlot = (userId = new Types.ObjectId().toString(), productId?: string, minParticipants = 1) => service.create(userId, {
    categoryId: categoryId.toString(), ...(productId && { productId }), minParticipants, productName: 'Integration test item',
    description: 'Slot lifecycle test item', quantityPerUser: 1, city: 'Test City',
    deadline: new Date(Date.now() + 2 * 60 * 60 * 1000).toISOString(),
  });

  it('admits concurrent unique joins and keeps the participant counter in sync', async () => {
    const creatorId = new Types.ObjectId().toString();
    const slot: any = await createSlot(creatorId);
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

  it('does not book a member who leaves, and rejects leave/join after deadline', async () => {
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
    await expect(service.join(String(slot.slot._id), new Types.ObjectId().toString())).rejects.toThrow('closed or past');
    await expect(service.leave(String(slot.slot._id), owner)).rejects.toThrow('before its deadline');
    await service.closeOne(String(slot.slot._id));
    expect(await bookings.countDocuments({ slotId: slot.slot._id })).toBe(1);
    expect(await bookings.exists({ slotId: slot.slot._id, userId: guest })).toBeFalsy();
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

  it('closes twice without duplicate bookings or notifications and locks final discount', async () => {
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
    await service.closeOne(String(slot.slot._id));
    expect(await bookings.countDocuments({ slotId: slot.slot._id })).toBe(5);
    expect(await notifications.countDocuments({ type: 'BOOKING_CONFIRMED', 'data.slotId': String(slot.slot._id) })).toBe(5);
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
