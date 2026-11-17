import { ConflictException, ForbiddenException, Injectable, InternalServerErrorException, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Booking, Category, Notification, Product, Slot, SlotMember, SlotStatus } from '../database/schemas/marketplace.schemas';
import { CreateSlotDto } from './dto/slot.dto';
import { currentDiscountPercent, effectiveFinalDiscountPercent, formatDiscountPercent, perDayIncreasePercent } from './discount.util';

@Injectable()
export class SlotsService {
  private readonly baseDiscountPercent: number;
  private readonly configuredFinalDiscountPercent: number;

  constructor(
    @InjectModel(Slot.name) private readonly slots: Model<Slot>,
    @InjectModel(SlotMember.name) private readonly members: Model<SlotMember>,
    @InjectModel(Booking.name) private readonly bookings: Model<Booking>,
    @InjectModel(Product.name) private readonly products: Model<Product>,
    @InjectModel(Category.name) private readonly categories: Model<Category>,
    @InjectModel(Notification.name) private readonly notifications: Model<Notification>,
    config: ConfigService,
  ) {
    this.baseDiscountPercent = this.configPercent(config, 'BASE_DISCOUNT_PERCENT', 1);
    this.configuredFinalDiscountPercent = this.configPercent(config, 'FINAL_DISCOUNT_PERCENT', 1.5);
  }

  async list(categoryId?: string, city?: string) {
    const now = new Date();
    const filter: any = { status: SlotStatus.OPEN, deadline: { $gt: now } };
    if (categoryId) filter.categoryId = categoryId;
    if (city?.trim()) filter.city = new RegExp(`^${this.escape(city.trim())}$`, 'i');
    const rows = await this.slots.find(filter).sort({ deadline: 1 }).populate('categoryId', 'name slug').populate('creatorId', 'fullName').populate('productId', 'name description regularPrice maxDiscountPercent stockQuantity').lean();
    return Promise.all(rows.map((slot: any) => this.enrich(slot, now)));
  }

  async get(id: string, userId?: string) {
    const slot: any = await this.slots.findById(id).populate('categoryId', 'name slug').populate('creatorId', 'fullName').populate('productId', 'name description regularPrice maxDiscountPercent stockQuantity').lean();
    if (!slot) throw new NotFoundException('Slot not found');
    const detail = await this.enrich(slot, new Date());
    if (userId) {
      const [member, booking] = await Promise.all([
        this.members.exists({ slotId: id, userId }),
        this.bookings.findOne({ slotId: id, userId }).select('_id').lean(),
      ]);
      detail.isMember = !!member;
      detail.myBookingId = booking ? String(booking._id) : null;
    } else {
      detail.isMember = false;
      detail.myBookingId = null;
    }
    return detail;
  }

  async create(userId: string, dto: CreateSlotDto) {
    const deadline = new Date(dto.deadline);
    const duration = deadline.getTime() - Date.now();
    if (duration < 60 * 60 * 1000 || duration > 30 * 24 * 60 * 60 * 1000) {
      throw new ConflictException('Deadline must be between 1 hour and 30 days from now');
    }
    if (!(await this.categories.exists({ _id: dto.categoryId, isActive: true }))) throw new NotFoundException('Active category not found');
    const product = dto.productId ? await this.products.findOne({ _id: dto.productId, categoryId: dto.categoryId, status: 'ACTIVE' }).lean() : null;
    if (dto.productId && !product) throw new NotFoundException('Active product not found in this category');

    const session = await this.slots.db.startSession();
    let created: any;
    try {
      await this.inTransactionOrFallback(session, async (activeSession) => {
        const rows = await this.slots.create([{
          ...dto, creatorId: userId, deadline, city: dto.city.trim(), productName: dto.productName.trim(),
          description: dto.description.trim(), brandModel: dto.brandModel?.trim(), participantCount: 1, status: SlotStatus.OPEN,
        }], activeSession ? { session: activeSession } : {});
        created = rows[0];
        await this.members.create([{ slotId: created._id, userId, quantityPerUser: dto.quantityPerUser }], activeSession ? { session: activeSession } : {});
        const finalPercent = this.effectiveFinal(product?.maxDiscountPercent);
        const currentPercent = currentDiscountPercent(new Date(), created.createdAt, created.deadline, this.baseDiscountPercent, finalPercent);
        await this.notifyCongratulations(created, userId, currentPercent, finalPercent, activeSession);
      });
      const slot = await this.get(String(created._id), userId);
      return { slot, congratulation: this.congratulation(slot) };
    } finally { await session.endSession(); }
  }

  async join(slotId: string, userId: string, requestedQuantity?: number) {
    const now = new Date();
    const session = await this.slots.db.startSession();
    try {
      await this.inTransactionOrFallback(session, async (activeSession) => {
        const slot: any = await this.slots.findOne({ _id: slotId, status: SlotStatus.OPEN, deadline: { $gt: now } }).session(activeSession ?? null);
        if (!slot) {
          if (!(await this.slots.exists({ _id: slotId }))) throw new NotFoundException('Slot not found');
          throw new ConflictException('Slot is closed or past its deadline');
        }
        const quantity = requestedQuantity ?? slot.quantityPerUser;
        if (quantity !== slot.quantityPerUser) throw new ConflictException('This slot has a fixed quantity per user');
        try {
          await this.members.create([{ slotId, userId, quantityPerUser: quantity }], activeSession ? { session: activeSession } : {});
        } catch (error: any) {
          if (error?.code === 11000) throw new ConflictException('You have already joined this slot');
          throw error;
        }
        const updated = await this.slots.updateOne({ _id: slotId, status: SlotStatus.OPEN, deadline: { $gt: new Date() } }, { $inc: { participantCount: 1 } }, activeSession ? { session: activeSession } : {});
        if (!updated.modifiedCount) throw new ConflictException('Slot closed while you were joining');
        const product = await this.getProduct(slot, activeSession);
        const finalPercent = this.effectiveFinal(product?.maxDiscountPercent);
        const currentPercent = currentDiscountPercent(new Date(), slot.createdAt, slot.deadline, this.baseDiscountPercent, finalPercent);
        await this.notifyCongratulations(slot, userId, currentPercent, finalPercent, activeSession);
      });
      const slot = await this.get(slotId, userId);
      return { slot, congratulation: this.congratulation(slot) };
    } finally { await session.endSession(); }
  }

  async leave(slotId: string, userId: string) {
    const now = new Date();
    const session = await this.slots.db.startSession();
    try {
      await this.inTransactionOrFallback(session, async (activeSession) => {
        const slot = await this.slots.findOne({ _id: slotId, status: SlotStatus.OPEN, deadline: { $gt: now } }).session(activeSession ?? null);
        if (!slot) {
          if (!(await this.slots.exists({ _id: slotId }))) throw new NotFoundException('Slot not found');
          throw new ConflictException('You can leave only while the slot is open and before its deadline');
        }
        const removed = await this.members.findOneAndDelete({ slotId, userId }, activeSession ? { session: activeSession } : {});
        if (!removed) throw new ConflictException('You have not joined this slot');
        const updated = await this.slots.updateOne({ _id: slotId, status: SlotStatus.OPEN, deadline: { $gt: new Date() }, participantCount: { $gt: 0 } }, { $inc: { participantCount: -1 } }, activeSession ? { session: activeSession } : {});
        if (!updated.modifiedCount) throw new ConflictException('Slot closed while you were leaving');
      });
      return this.get(slotId, userId);
    } finally { await session.endSession(); }
  }

  async closeExpiredSlots(now = new Date()) {
    const due = await this.slots.find({ $or: [
      { status: SlotStatus.OPEN, deadline: { $lte: now } },
      { status: SlotStatus.CLOSED, bookingsCreatedAt: { $exists: false } },
      { status: SlotStatus.CANCELLED, cancellationNotifiedAt: { $exists: false } },
    ] }).select('_id').lean();
    let processed = 0;
    for (const row of due) if (await this.closeOne(String(row._id), now)) processed++;
    return { processed };
  }

  async closeOne(slotId: string, now = new Date()) {
    const session = await this.slots.db.startSession();
    try {
      let didProcess = false;
      await this.inTransactionOrFallback(session, async (activeSession) => {
        const options: any = activeSession ? { new: true, session } : { new: true };
        const due: any = await this.slots.findOne({ _id: slotId, status: SlotStatus.OPEN, deadline: { $lte: now } }).session(activeSession ?? null).lean();
        let slot: any;
        let members: any[] | undefined;
        if (due) {
          members = await this.members.find({ slotId }).session(activeSession ?? null).lean();
          const minimum = Number(due.minParticipants ?? 1);
          if (members.length < minimum) {
            const cancelReason = `Minimum of ${minimum} participants was not reached before the deadline.`;
            slot = await this.slots.findOneAndUpdate(
              { _id: slotId, status: SlotStatus.OPEN, deadline: { $lte: now } },
              { $set: { status: SlotStatus.CANCELLED, cancelReason, cancelledAt: now, participantCount: members.length } },
              options,
            );
            if (!slot) return;
            await this.notifyCancelledMembers(slot, members, activeSession);
            await this.slots.updateOne(
              { _id: slot._id, status: SlotStatus.CANCELLED, cancellationNotifiedAt: { $exists: false } },
              { $set: { cancellationNotifiedAt: new Date() } },
              activeSession ? { session: activeSession } : {},
            );
            didProcess = true;
            return;
          }
          const product = await this.getProduct(due, activeSession);
          const lockedDiscountPercent = this.effectiveFinal(product?.maxDiscountPercent);
          slot = await this.slots.findOneAndUpdate(
            { _id: slotId, status: SlotStatus.OPEN, deadline: { $lte: now } },
            { $set: { status: SlotStatus.CLOSED, closedAt: now, lockedDiscountPercent } }, options,
          );
        } else {
          slot = await this.slots.findOne({ _id: slotId, status: SlotStatus.CLOSED, bookingsCreatedAt: { $exists: false } }).session(activeSession ?? null).lean();
          if (!slot) {
            slot = await this.slots.findOne({ _id: slotId, status: SlotStatus.CANCELLED, cancellationNotifiedAt: { $exists: false } }).session(activeSession ?? null).lean();
            if (slot) {
              members = await this.members.find({ slotId }).session(activeSession ?? null).lean();
              await this.notifyCancelledMembers(slot, members, activeSession);
              await this.slots.updateOne(
                { _id: slot._id, status: SlotStatus.CANCELLED, cancellationNotifiedAt: { $exists: false } },
                { $set: { cancellationNotifiedAt: new Date() } },
                activeSession ? { session: activeSession } : {},
              );
              didProcess = true;
              return;
            }
          }
        }
        if (!slot) return;

        members ??= await this.members.find({ slotId }).session(activeSession ?? null).lean();
        const count = members.length;
        const product = await this.getProduct(slot, activeSession);
        const lockedDiscountPercent = slot.lockedDiscountPercent ?? this.effectiveFinal(product?.maxDiscountPercent);
        const bookingFields = (member: any) => {
          const originalPrice = product?.regularPrice == null ? undefined : Number(product.regularPrice);
          const finalPrice = originalPrice == null ? undefined : originalPrice * member.quantityPerUser * (1 - lockedDiscountPercent / 100);
          return {
            slotId: slot._id, userId: member.userId, categoryId: slot.categoryId, productName: slot.productName,
            quantityPerUser: member.quantityPerUser, lockedDiscountPercent, slotDeadline: slot.deadline,
            ...(originalPrice != null && { productUnitPrice: originalPrice }),
            ...(finalPrice != null && { finalPrice }),
          };
        };
        if (members.length) {
          await this.bookings.bulkWrite(members.map((member: any) => ({ updateOne: {
            filter: { slotId: slot._id, userId: member.userId },
            update: { $setOnInsert: bookingFields(member) }, upsert: true,
          } })), { ordered: false, ...(activeSession && { session: activeSession }) });
          const bookings = await this.bookings.find({ slotId: slot._id }).session(activeSession ?? null).lean();
          await this.notifications.bulkWrite(bookings.map((booking: any) => ({ updateOne: {
            filter: { dedupeKey: `booking-confirmed:${booking._id}` },
            update: { $setOnInsert: {
              userId: booking.userId, title: 'Booking confirmed',
              message: `Booking confirmed, final discount ${formatDiscountPercent(lockedDiscountPercent)}%`,
              type: 'BOOKING_CONFIRMED', data: { bookingId: String(booking._id), slotId: String(slot._id) }, dedupeKey: `booking-confirmed:${booking._id}`,
            } }, upsert: true,
          } })), { ordered: false, ...(activeSession && { session: activeSession }) });
        }
        await this.slots.updateOne({ _id: slot._id, status: SlotStatus.CLOSED, bookingsCreatedAt: { $exists: false } }, { $set: { participantCount: count, lockedDiscountPercent, bookingsCreatedAt: new Date() } }, activeSession ? { session: activeSession } : {});
        didProcess = true;
      });
      return didProcess;
    } finally { await session.endSession(); }
  }

  private async enrich(slot: any, now: Date) {
    const product = await this.getProduct(slot);
    const finalPercent = slot.lockedDiscountPercent ?? this.effectiveFinal(product?.maxDiscountPercent);
    const currentPercent = slot.lockedDiscountPercent ?? currentDiscountPercent(now, slot.createdAt, slot.deadline, this.baseDiscountPercent, finalPercent);
    return {
      ...slot,
      participantCount: Number(slot.participantCount ?? 0),
      minParticipants: Number(slot.minParticipants ?? 1),
      cancelReason: slot.cancelReason ?? null,
      serverTime: now,
      linkedProductName: product?.name ?? null,
      linkedProductDescription: product?.description ?? null,
      stockQuantity: product ? Number(product.stockQuantity ?? 0) : null,
      baseDiscountPercent: this.baseDiscountPercent,
      currentDiscountPercent: currentPercent,
      finalDiscountPercent: finalPercent,
      perDayIncreasePercent: perDayIncreasePercent(slot.createdAt, slot.deadline, this.baseDiscountPercent, finalPercent),
      timeLeftMs: Math.max(0, new Date(slot.deadline).getTime() - now.getTime()),
    };
  }

  private async getProduct(slot: any, session?: any): Promise<any | null> {
    if (!slot.productId) return null;
    if (typeof slot.productId === 'object' && slot.productId.regularPrice !== undefined) return slot.productId;
    let query: any = this.products.findById(slot.productId).select('name description regularPrice maxDiscountPercent stockQuantity');
    if (session) query = query.session(session);
    return query.lean();
  }

  private effectiveFinal(productCap?: number | null) {
    return effectiveFinalDiscountPercent(this.configuredFinalDiscountPercent, productCap);
  }

  private congratulation(slot: any) {
    const discountPercent = Number(slot.currentDiscountPercent);
    const finalDiscountPercent = Number(slot.finalDiscountPercent);
    return {
      discountPercent,
      finalDiscountPercent,
      message: `Congrats! You got ${formatDiscountPercent(discountPercent)}% discount on ${slot.productName}. It keeps increasing daily and will reach ${formatDiscountPercent(finalDiscountPercent)}% by the deadline.`,
    };
  }

  private async notifyCongratulations(slot: any, userId: string, discountPercent: number, finalDiscountPercent: number, session?: any) {
    const key = `slot-congrats:${slot._id}:${userId}`;
    const message = `Congrats! You got ${formatDiscountPercent(discountPercent)}% discount on ${slot.productName}. It keeps increasing daily and will reach ${formatDiscountPercent(finalDiscountPercent)}% by the deadline.`;
    await this.notifications.updateOne({ dedupeKey: key }, { $setOnInsert: {
      userId, title: 'Congratulations!', message, type: 'SLOT_CONGRATULATIONS', data: { slotId: String(slot._id) }, dedupeKey: key,
    } }, { upsert: true, ...(session && { session }) });
  }

  private async notifyCancelledMembers(slot: any, members: any[], session?: any) {
    if (!members.length) return;
    await this.notifications.bulkWrite(members.map((member: any) => {
      const dedupeKey = `slot-cancelled:${slot._id}:${member.userId}`;
      return { updateOne: {
        filter: { dedupeKey },
        update: { $setOnInsert: {
          userId: member.userId,
          title: 'Slot cancelled',
          message: slot.cancelReason ?? 'This slot was cancelled.',
          type: 'SLOT_CANCELLED',
          data: { slotId: String(slot._id) },
          dedupeKey,
        } },
        upsert: true,
      } };
    }), { ordered: false, ...(session && { session }) });
  }

  private configPercent(config: ConfigService, key: string, fallback: number) {
    const value = Number(config.get(key, fallback));
    return Number.isFinite(value) && value > 0 ? value : fallback;
  }

  private async inTransactionOrFallback(session: any, work: (activeSession?: any) => Promise<void>) {
    try { await session.withTransaction(async () => work(session)); }
    catch (error: any) {
      if (error?.code === 20 || /replica set|transactions are not supported/i.test(error?.message ?? '')) return work();
      throw error;
    }
  }
  private escape(value: string) { return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'); }
}
