import { BadRequestException, ConflictException, ForbiddenException, Injectable, InternalServerErrorException, NotFoundException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Booking, Category, Notification, Product, Slot, SlotMember, SlotStatus } from '../database/schemas/marketplace.schemas';
import { CreateSlotDto } from './dto/slot.dto';
import { currentDiscountPercent, effectiveFinalDiscountPercent, formatDiscountPercent } from './discount.util';
import { lastJoinDateFromDeadline, normalizeSlotDeadline } from './deadline.util';
import { presentSlot } from './slot-public.util';
import { WorkflowRealtimeService } from '../realtime/workflow-realtime.service';
import { automobileBuyingFlowEnabled, CATEGORY_FLOWS } from '../automobile/automobile.config';

@Injectable()
export class SlotsService {
  private readonly baseDiscountPercent: number;
  private readonly configuredFinalDiscountPercent: number;
  private readonly discountRevealDelayDays: number;
  private readonly automobileFlowEnabled: boolean;

  constructor(
    @InjectModel(Slot.name) private readonly slots: Model<Slot>,
    @InjectModel(SlotMember.name) private readonly members: Model<SlotMember>,
    @InjectModel(Booking.name) private readonly bookings: Model<Booking>,
    @InjectModel(Product.name) private readonly products: Model<Product>,
    @InjectModel(Category.name) private readonly categories: Model<Category>,
    @InjectModel(Notification.name) private readonly notifications: Model<Notification>,
    config: ConfigService,
    private readonly realtime: WorkflowRealtimeService,
  ) {
    this.baseDiscountPercent = this.configPercent(config, 'BASE_DISCOUNT_PERCENT', 1);
    this.configuredFinalDiscountPercent = this.configPercent(config, 'FINAL_DISCOUNT_PERCENT', 1.5);
    this.discountRevealDelayDays = this.configDays(config, 'DISCOUNT_REVEAL_DELAY_DAYS', 7);
    this.automobileFlowEnabled = automobileBuyingFlowEnabled(config.get<string>('AUTOMOBILE_BUYING_FLOW'));
  }

  async list(categoryId?: string, city?: string, userId?: string) {
    const now = new Date();
    const listingCategoryIds = await this.categories.find({ kind: 'LISTING' }).distinct('_id');
    const categoryFilter: any = { $nin: listingCategoryIds };
    if (categoryId) categoryFilter.$eq = categoryId;
    const filter: any = { status: SlotStatus.OPEN, deadline: { $gt: now }, categoryId: categoryFilter };
    if (city?.trim()) filter.city = new RegExp(`^${this.escape(city.trim())}$`, 'i');
    const rows = await this.slots.find(filter).sort({ deadline: 1 }).populate('categoryId', 'name slug kind').populate('creatorId', 'fullName').populate('productId', 'name description regularPrice maxDiscountPercent stockQuantity').lean();
    const memberIds = userId
      ? new Set((await this.members.find({ userId, slotId: { $in: rows.map((slot: any) => slot._id) } }).select('slotId').lean()).map((row: any) => String(row.slotId)))
      : new Set<string>();
    return Promise.all(rows.map(async (slot: any) => ({
      ...(await this.enrich(slot, now)),
      isMember: memberIds.has(String(slot._id)),
    })));
  }

  async mine(userId: string, limitInput?: string | number, cursor?: string) {
    const parsedLimit = Number(limitInput ?? 10);
    const limit = Number.isFinite(parsedLimit) ? Math.min(50, Math.max(1, Math.floor(parsedLimit))) : 10;
    const now = new Date();
    const memberships = await this.members.find({ userId })
      .sort({ joinedAt: -1 })
      .populate({ path: 'slotId', populate: [{ path: 'categoryId', select: 'name kind' }] })
      .lean();
    const liveMemberships = memberships.filter((membership: any) =>
      membership.slotId && typeof membership.slotId === 'object' &&
      membership.slotId.categoryId?.kind !== 'LISTING');
    const slotIds = liveMemberships.map((membership: any) => membership.slotId._id);
    const bookings = await this.bookings.find({ userId, slotId: { $in: slotIds } })
      .select('_id slotId discountVisible discountRevealAt')
      .lean();
    const bookingBySlot = new Map(bookings.map((booking: any) => [String(booking.slotId), booking]));
    const revealCutoff = new Date(now.getTime() - 7 * 24 * 60 * 60 * 1000);
    const cancelledCutoff = new Date(now.getTime() - 3 * 24 * 60 * 60 * 1000);

    const eligible = liveMemberships.filter((membership: any) => {
      const slot = membership.slotId;
      if (slot.status === SlotStatus.OPEN) return true;
      if (slot.status === SlotStatus.CLOSED) {
        const booking: any = bookingBySlot.get(String(slot._id));
        return !!booking && (booking.discountVisible !== true || new Date(booking.discountRevealAt).getTime() >= revealCutoff.getTime());
      }
      return slot.status === SlotStatus.CANCELLED && slot.cancelledAt && new Date(slot.cancelledAt).getTime() >= cancelledCutoff.getTime();
    });

    eligible.sort((left: any, right: any) => {
      const a = left.slotId;
      const b = right.slotId;
      const aOpen = a.status === SlotStatus.OPEN;
      const bOpen = b.status === SlotStatus.OPEN;
      if (aOpen !== bOpen) return aOpen ? -1 : 1;
      if (aOpen) {
        const byEnd = new Date(a.deadline).getTime() - new Date(b.deadline).getTime();
        if (byEnd !== 0) return byEnd;
      } else {
        const byNewestEnd = new Date(b.deadline).getTime() - new Date(a.deadline).getTime();
        if (byNewestEnd !== 0) return byNewestEnd;
      }
      const byJoined = new Date(right.joinedAt).getTime() - new Date(left.joinedAt).getTime();
      return byJoined || String(a._id).localeCompare(String(b._id));
    });

    let startIndex = 0;
    if (cursor) {
      startIndex = eligible.findIndex((membership: any) => String(membership.slotId._id) === cursor) + 1;
      if (startIndex === 0) throw new BadRequestException('Invalid slot cursor');
    }
    const page = eligible.slice(startIndex, startIndex + limit);
    const items = await Promise.all(page.map(async (membership: any) => {
      const slot: any = membership.slotId;
      const booking: any = bookingBySlot.get(String(slot._id));
      const enriched = await this.enrich(slot, now);
      return presentSlot({
        id: String(slot._id),
        productName: slot.productName,
        brandModel: slot.brandModel,
        materialKey: slot.materialKey,
        unitPrice: slot.unitPrice,
        discountTargetPercent: slot.discountTargetPercent,
        categoryName: slot.categoryId?.name ?? null,
        city: slot.city,
        status: slot.status,
        currentDiscountPercent: slot.status === SlotStatus.OPEN ? enriched.currentDiscountPercent : null,
        participantCount: enriched.participantCount,
        minParticipants: enriched.minParticipants,
        quantityPerUser: membership.quantityPerUser,
        lastJoinDate: enriched.lastJoinDate,
        createdAt: slot.createdAt,
        deadline: slot.deadline,
        serverTime: now,
        myBookingId: booking ? String(booking._id) : null,
        ...(booking && { discountStatus: booking.discountVisible === true ? 'READY' : 'BEING_FINALISED' }),
        cancelReason: slot.cancelReason ?? null,
        joinedAt: membership.joinedAt,
      });
    }));
    const hasMore = startIndex + items.length < eligible.length;
    return {
      items,
      nextCursor: hasMore && items.length ? items[items.length - 1].id : null,
      hasMore,
      limit,
      serverTime: now,
    };
  }

  configuration() {
    return { discountStartsPercent: this.baseDiscountPercent, discountRevealDelayDays: this.discountRevealDelayDays };
  }

  async get(id: string, userId?: string) {
    const slot: any = await this.slots.findById(id).populate('categoryId', 'name slug kind').populate('creatorId', 'fullName').populate('productId', 'name description regularPrice maxDiscountPercent stockQuantity').lean();
    if (!slot) throw new NotFoundException('Slot not found');
    if (slot.categoryId?.kind === 'LISTING') throw new NotFoundException('Slot not found');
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
    const productName = dto.productName.trim();
    if (productName.length < 3 || productName.length > 80 || productName.split(/\s+/).length < 2) {
      throw new ConflictException('Please write brand and model, e.g. Asus TUF F15');
    }
    let normalizedDeadline: ReturnType<typeof normalizeSlotDeadline>;
    try { normalizedDeadline = normalizeSlotDeadline(dto, new Date()); }
    catch (error: any) { throw new ConflictException(error?.message ?? 'Invalid buying period end date'); }
    const { deadline } = normalizedDeadline;
    const category = await this.categories
      .findOne({ _id: dto.categoryId, isActive: true })
      .select('slug kind')
      .lean();
    if (!category) throw new NotFoundException('Active category not found');
    if (category.kind === 'LISTING') {
      throw new BadRequestException('This category is for property listings and does not accept group slots');
    }
    if (category.slug === 'construction-material') {
      const minimums: Record<string, number> = { cement: 100, steel: 2, sand: 1200, aggregate: 1200, bricks: 6000 };
      const brands: Record<string, string[]> = {
        cement: ['UltraTech', 'Ambuja', 'Shree', 'ACC', 'Dalmia'],
        steel: ['Tata Tiscon', 'JSW Neosteel', 'SAIL TMT', 'Jindal Panther'],
        sand: [], aggregate: [], bricks: ['Red bricks', 'Fly ash bricks'],
      };
      const materialKey = dto.materialKey;
      const minimum = materialKey ? minimums[materialKey] : undefined;
      if (!materialKey || minimum == null || dto.unitPrice == null || dto.discountTargetPercent == null) {
        throw new BadRequestException('Choose a construction material and enter its unit price and discount target');
      }
      if (dto.discountTargetPercent < this.baseDiscountPercent) {
        throw new BadRequestException(`Discount target must be at least ${this.baseDiscountPercent}%`);
      }
      if (dto.quantityPerUser < minimum) {
        throw new BadRequestException(`Minimum quantity for ${materialKey} is ${minimum}`);
      }
      const allowedBrands = brands[materialKey];
      if (allowedBrands.length && !allowedBrands.includes(dto.brandModel ?? '')) {
        throw new BadRequestException('Choose a valid brand for this construction material');
      }
      if (!allowedBrands.length && dto.brandModel) {
        throw new BadRequestException('This construction material does not use a brand');
      }
    } else if (dto.materialKey || dto.unitPrice != null || dto.discountTargetPercent != null) {
      throw new BadRequestException('Construction material details require the Construction Material category');
    }

    const product = dto.productId ? await this.products.findOne({ _id: dto.productId, categoryId: dto.categoryId, status: 'ACTIVE' }).lean() : null;
    if (dto.productId && !product) throw new NotFoundException('Active product not found in this category');

    const session = await this.slots.db.startSession();
    let created: any;
    try {
      await this.inTransactionOrFallback(session, async (activeSession) => {
        const rows = await this.slots.create([{
          ...dto, creatorId: userId, deadline, city: dto.city.trim(), productName,
          description: dto.description?.trim() ?? '', brandModel: dto.brandModel?.trim(), participantCount: 1, status: SlotStatus.OPEN,
        }], activeSession ? { session: activeSession } : {});
        created = rows[0];
        await this.members.create([{ slotId: created._id, userId, quantityPerUser: dto.quantityPerUser }], activeSession ? { session: activeSession } : {});
        const finalPercent = this.effectiveFinal(product?.maxDiscountPercent, dto.discountTargetPercent);
        const currentPercent = currentDiscountPercent(new Date(), created.createdAt, created.deadline, this.baseDiscountPercent, finalPercent);
        await this.notifyCongratulations(created, userId, currentPercent, activeSession);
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
          throw new ConflictException('This buying period has ended');
        }
        if (await this.isListingCategory(slot.categoryId)) throw new NotFoundException('Slot not found');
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
        const finalPercent = this.effectiveFinal(product?.maxDiscountPercent, slot.discountTargetPercent);
        const currentPercent = currentDiscountPercent(new Date(), slot.createdAt, slot.deadline, this.baseDiscountPercent, finalPercent);
        await this.notifyCongratulations(slot, userId, currentPercent, activeSession);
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
          throw new ConflictException('You can leave only while the buying period is open');
        }
        if (await this.isListingCategory(slot.categoryId)) throw new NotFoundException('Slot not found');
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

  async closeAndFinalize(slotId: string, finalDiscount?: number, now = new Date()) {
    const didProcess = await this.closeOne(slotId, now, { requireExpired: false, finalDiscount, rejectClosed: true });
    return { closed: didProcess };
  }

  async closeOne(slotId: string, now = new Date(), options: { requireExpired?: boolean; finalDiscount?: number; rejectClosed?: boolean } = {}) {
    const session = await this.slots.db.startSession();
    try {
      let didProcess = false;
      await this.inTransactionOrFallback(session, async (activeSession) => {
        const updateOptions: any = activeSession ? { new: true, session: activeSession } : { new: true };
        const dueFilter: any = { _id: slotId, status: SlotStatus.OPEN };
        if (options.requireExpired !== false) dueFilter.deadline = { $lte: now };
        const due: any = await this.slots.findOne(dueFilter).session(activeSession ?? null).lean();
        let slot: any;
        let members: any[] | undefined;
        if (due) {
          members = await this.members.find({ slotId }).session(activeSession ?? null).lean();
          const minimum = Number(due.minParticipants ?? 1);
          if (options.requireExpired !== false && members.length < minimum) {
            const cancelReason = `Minimum of ${minimum} participants was not reached during the buying period.`;
            slot = await this.slots.findOneAndUpdate(
              dueFilter,
              { $set: { status: SlotStatus.CANCELLED, cancelReason, cancelledAt: now, participantCount: members.length } },
              updateOptions,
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
          const propertyWorkflow = await this.isPropertyWorkflow(due.categoryId, activeSession);
          const maxAllowed = Number(product?.maxDiscountPercent ?? due.discountTargetPercent ?? 100);
          if (options.finalDiscount !== undefined && options.finalDiscount > maxAllowed) {
            throw new BadRequestException(`Final discount cannot exceed ${maxAllowed}%`);
          }
          const lockedDiscountPercent = options.finalDiscount ?? (options.requireExpired === false
            ? currentDiscountPercent(now, due.createdAt, due.deadline, this.baseDiscountPercent, this.effectiveFinal(product?.maxDiscountPercent, due.discountTargetPercent))
            : this.effectiveFinal(product?.maxDiscountPercent, due.discountTargetPercent));
          slot = await this.slots.findOneAndUpdate(
            dueFilter,
            { $set: {
              status: SlotStatus.CLOSED,
              closedAt: now,
              discountRevealAt: this.discountRevealAt(now),
              lockedDiscountPercent,
            } }, updateOptions,
          );
          if (!slot && options.rejectClosed) {
            const existing = await this.slots.findById(slotId).session(activeSession ?? null).lean();
            if (!existing) throw new NotFoundException('Slot not found');
            if (existing.status === SlotStatus.CLOSED) throw new ConflictException('Slot is already CLOSED');
            if (existing.status === SlotStatus.CANCELLED) throw new ConflictException('Slot is already CANCELLED');
            throw new ConflictException('Slot is not OPEN');
          }
        } else {
          if (options.rejectClosed) {
            const existing = await this.slots.findById(slotId).session(activeSession ?? null).lean();
            if (!existing) throw new NotFoundException('Slot not found');
            if (existing.status === SlotStatus.CLOSED) throw new ConflictException('Slot is already CLOSED');
            if (existing.status === SlotStatus.CANCELLED) throw new ConflictException('Slot is already CANCELLED');
            throw new ConflictException('Slot is not OPEN');
          }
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

        slot.discountRevealAt ??= this.discountRevealAt(slot.closedAt ?? now);
        await this.slots.updateOne(
          { _id: slot._id, status: SlotStatus.CLOSED, discountRevealAt: { $exists: false } },
          { $set: { discountRevealAt: slot.discountRevealAt } },
          activeSession ? { session: activeSession } : {},
        );

        members ??= await this.members.find({ slotId }).session(activeSession ?? null).lean();
        const count = members.length;
        const propertyWorkflow = await this.isPropertyWorkflow(slot.categoryId, activeSession);
        const product = await this.getProduct(slot, activeSession);
        const lockedDiscountPercent = slot.lockedDiscountPercent ?? options.finalDiscount ?? this.effectiveFinal(product?.maxDiscountPercent, slot.discountTargetPercent);
        const bookingFields = (member: any) => {
          const originalPrice = slot.unitPrice ?? (product?.regularPrice == null ? undefined : Number(product.regularPrice));
          const finalPrice = originalPrice == null ? undefined : originalPrice * member.quantityPerUser * (1 - lockedDiscountPercent / 100);
          return {
            slotId: slot._id, userId: member.userId, categoryId: slot.categoryId, productName: slot.productName,
            quantityPerUser: member.quantityPerUser, lockedDiscountPercent, slotDeadline: slot.deadline,
            discountRevealAt: slot.discountRevealAt, discountVisible: false,
            manualDiscountReveal: propertyWorkflow,
            offerResponse: 'PENDING',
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
              userId: booking.userId, title: 'Buying period ended',
              message: `Buying period ended for ${booking.productName}. Your final discount will appear in My Bookings within ${this.discountRevealDelayDays} days.`,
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
    const automobileFlowKey = slot.categoryId?.slug === 'automobile'
      ? CATEGORY_FLOWS.automobile
      : undefined;
    const finalPercent = slot.lockedDiscountPercent ?? this.effectiveFinal(product?.maxDiscountPercent, slot.discountTargetPercent);
    const currentPercent = slot.status === SlotStatus.OPEN
      ? currentDiscountPercent(now, slot.createdAt, slot.deadline, this.baseDiscountPercent, finalPercent)
      : null;
    return {
      ...presentSlot(slot),
      ...(this.automobileFlowEnabled &&
          automobileFlowKey && {
            automobileFlowEnabled: true,
            automobileFlowKey,
          }),
      lastJoinDate: slot.lastJoinDate ?? lastJoinDateFromDeadline(slot.deadline),
      participantCount: Number(slot.participantCount ?? 0),
      minParticipants: Number(slot.minParticipants ?? 1),
      cancelReason: slot.cancelReason ?? null,
      serverTime: now,
      discountRevealDelayDays: this.discountRevealDelayDays,
      discountRevealAt: slot.discountRevealAt ?? (slot.closedAt ? this.discountRevealAt(slot.closedAt) : null),
      linkedProductName: product?.name ?? null,
      linkedProductDescription: product?.description ?? null,
      stockQuantity: product ? Number(product.stockQuantity ?? 0) : null,
      currentDiscountPercent: currentPercent,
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

  private effectiveFinal(productCap?: number | null, requestedTarget?: number | null) {
    return effectiveFinalDiscountPercent(requestedTarget ?? this.configuredFinalDiscountPercent, productCap);
  }

  private isListingCategory(categoryId: any) {
    return this.categories.exists({ _id: categoryId, kind: 'LISTING' });
  }

  private congratulation(slot: any) {
    const discountPercent = Number(slot.currentDiscountPercent);
    return {
      currentDiscountPercent: discountPercent,
      message: `Congrats! You got ${formatDiscountPercent(discountPercent)}% discount on ${slot.productName}. It keeps growing every day during the buying period.`,
    };
  }

  private async notifyCongratulations(slot: any, userId: string, discountPercent: number, session?: any) {
    const key = `slot-congrats:${slot._id}:${userId}`;
    const message = `Congrats! You got ${formatDiscountPercent(discountPercent)}% discount on ${slot.productName}. It keeps growing every day during the buying period.`;
    await this.notifications.updateOne({ dedupeKey: key }, {
      $set: { title: 'Congratulations!', message },
      $setOnInsert: { userId, type: 'SLOT_CONGRATULATIONS', data: { slotId: String(slot._id) }, dedupeKey: key },
    }, { upsert: true, ...(session && { session }) });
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

  async revealDueBookingDiscounts(now = new Date()) {
    await this.bookings.updateMany(
      { discountVisible: false, manualDiscountReveal: { $ne: true }, discountRevealAt: { $lte: now } },
      { $set: { discountVisible: true } },
    );
    const pending = await this.bookings.find({
      discountVisible: true,
      discountRevealAt: { $lte: now },
      discountRevealNotified: { $ne: true },
    }).lean();
    let notified = 0;
    for (const booking of pending as any[]) {
      const dedupeKey = `discount-revealed:${booking._id}`;
      const notice = await this.notifications.updateOne({ dedupeKey }, { $setOnInsert: {
        userId: booking.userId,
        title: 'Your final discount is ready',
        message: `Your final discount for ${booking.productName} is ready: ${formatDiscountPercent(booking.lockedDiscountPercent)}%. See My Bookings.`,
        type: 'DISCOUNT_REVEALED',
        data: { bookingId: String(booking._id), slotId: String(booking.slotId) },
        dedupeKey,
      } }, { upsert: true });
      if (notice.upsertedCount) {
        const saved = await this.notifications.findOne({ dedupeKey }).lean();
        this.realtime.notification(String(booking.userId), saved);
      }
      this.realtime.toUser(String(booking.userId), 'property:offer-ready', {
        bookingId: String(booking._id), slotId: String(booking.slotId),
        discountPercent: booking.lockedDiscountPercent, finalPrice: booking.finalPrice,
        revealedAt: booking.discountRevealAt, offerResponse: booking.offerResponse ?? 'PENDING',
      });
      this.realtime.toAdmins('property:discount-revealed', {
        bookingId: String(booking._id), slotId: String(booking.slotId),
        discountPercent: booking.lockedDiscountPercent, finalPrice: booking.finalPrice,
      });
      await this.bookings.updateOne(
        { _id: booking._id, discountVisible: true, discountRevealNotified: { $ne: true } },
        { $set: { discountRevealNotified: true } },
      );
      notified++;
    }
    return { notified };
  }

  private discountRevealAt(closedAt: Date) {
    return new Date(closedAt.getTime() + this.discountRevealDelayDays * 24 * 60 * 60 * 1000);
  }

  private async isPropertyWorkflow(categoryId: any, session?: any) {
    if (!categoryId) return false;
    let query: any = this.categories.findById(categoryId).select('slug');
    if (session) query = query.session(session);
    const category = await query.lean();
    return category?.slug === 'property-buying';
  }

  private configDays(config: ConfigService, key: string, fallback: number) {
    const value = Number(config.get(key, fallback));
    if (!Number.isInteger(value)) return fallback;
    return Math.min(14, Math.max(1, value));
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
