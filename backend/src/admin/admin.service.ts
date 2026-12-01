import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { FilterQuery, Model, Types } from 'mongoose';
import {
  Booking,
  Category,
  Notification,
  Product,
  Property,
  SellerProfile,
  Slot,
  SlotMember,
  User,
} from '../database/schemas/marketplace.schemas';
import { AdminAuditService } from './admin-audit.service';
import {
  AdminBookingListDto,
  AdminPaginationDto,
  AdminSlotListDto,
  AdminUserListDto,
} from './admin.dto';
import { presentSlot } from '../slots/slot-public.util';

@Injectable()
export class AdminService {
  constructor(
    @InjectModel(User.name) private readonly users: Model<User>,
    @InjectModel(SellerProfile.name) private readonly sellers: Model<SellerProfile>,
    @InjectModel(Slot.name) private readonly slots: Model<Slot>,
    @InjectModel(Product.name) private readonly products: Model<Product>,
    @InjectModel(Booking.name) private readonly bookings: Model<Booking>,
    @InjectModel(Property.name) private readonly properties: Model<Property>,
    @InjectModel(Category.name) private readonly categories: Model<Category>,
    @InjectModel(SlotMember.name) private readonly members: Model<SlotMember>,
    @InjectModel(Notification.name) private readonly notifications: Model<Notification>,
    private readonly audit: AdminAuditService,
  ) {}

  async dashboard() {
    const now = new Date();
    const [
      users,
      sellers,
      pendingSellers,
      products,
      pendingProducts,
      slots,
      openSlots,
      closedSlotsAwaitingReveal,
      bookings,
      properties,
      pendingFulfillment,
      confirmedFulfillment,
      deliveredFulfillment,
      cancelledFulfillment,
    ] = await Promise.all([
      this.users.countDocuments(),
      this.sellers.countDocuments(),
      this.sellers.countDocuments({ verificationStatus: 'PENDING' }),
      this.products.countDocuments(),
      this.products.countDocuments({ status: 'PENDING_APPROVAL' }),
      this.slots.countDocuments(),
      this.slots.countDocuments({ status: 'OPEN' }),
      this.slots.countDocuments({ status: 'CLOSED', discountRevealAt: { $gt: now } }),
      this.bookings.countDocuments(),
      this.properties.countDocuments(),
      this.bookings.countDocuments({ $or: [{ fulfillmentStatus: 'PENDING' }, { fulfillmentStatus: { $exists: false } }] }),
      this.bookings.countDocuments({ fulfillmentStatus: 'CONFIRMED' }),
      this.bookings.countDocuments({ fulfillmentStatus: 'DELIVERED' }),
      this.bookings.countDocuments({ fulfillmentStatus: 'CANCELLED' }),
    ]);
    return {
      users, sellers, pendingSellers, products, pendingProducts, slots, openSlots,
      closedSlotsAwaitingReveal, bookings, properties,
      bookingsByFulfillmentStatus: {
        PENDING: pendingFulfillment,
        CONFIRMED: confirmedFulfillment,
        DELIVERED: deliveredFulfillment,
        CANCELLED: cancelledFulfillment,
      },
    };
  }

  async listUsers(query: AdminUserListDto = new AdminUserListDto()) {
    const page = this.page(query);
    const filter: FilterQuery<User> = {};
    if (query.status) filter.status = query.status;
    if (query.role) filter.roles = query.role as any;
    if (query.q?.trim()) {
      const search = new RegExp(escapeRegex(query.q.trim()), 'i');
      filter.$or = [{ fullName: search }, { email: search }];
    }
    const [items, total] = await Promise.all([
      this.users.find(filter).select('fullName email phone roles status createdAt').sort({ createdAt: -1 }).skip(page.skip).limit(page.size).lean(),
      this.users.countDocuments(filter),
    ]);
    return this.pageResult(items, total, page);
  }

  async updateUserStatus(id: string, status: 'ACTIVE' | 'SUSPENDED', actorId: string) {
    const userId = objectId(id, 'User not found');
    if (String(userId) === actorId) throw new ForbiddenException('Administrators cannot change their own account status');
    const target = await this.users.findById(userId).select('roles fullName status').lean();
    if (!target) throw new NotFoundException('User not found');
    if (target.roles.some((role) => ['ADMIN', 'SUPER_ADMIN'].includes(role))) {
      throw new ForbiddenException('Use a separate super-admin process to manage administrator accounts');
    }
    const updated = await this.users.findByIdAndUpdate(userId, { $set: { status } }, { new: true, runValidators: true }).select('fullName email roles status').lean();
    if (!updated) throw new NotFoundException('User not found');
    if (target.status !== status) {
      await this.audit.write(actorId, status === 'SUSPENDED' ? 'USER_SUSPENDED' : 'USER_ACTIVATED', 'USER', String(userId));
    }
    return updated;
  }

  async listSellers(page = 1, limit = 20, verificationStatus?: string) {
    const pagination = this.pagination(page, limit);
    const filter = verificationStatus ? { verificationStatus } : {};
    const [items, total] = await Promise.all([
      this.sellers.find(filter).populate('userId', 'fullName email').sort({ createdAt: -1 }).skip(pagination.skip).limit(pagination.size).lean(),
      this.sellers.countDocuments(filter),
    ]);
    return this.pageResult(items, total, pagination);
  }

  async listSlots(query: AdminSlotListDto = new AdminSlotListDto()) {
    const page = this.page(query);
    const listingCategoryIds = await this.categories.find({ kind: 'LISTING' }).distinct('_id');
    const filter: any = { categoryId: { $nin: listingCategoryIds }, ...(query.status && { status: query.status }) };
    const [items, total] = await Promise.all([
      this.slots.find(filter).populate('categoryId', 'name').populate('creatorId', 'fullName email').sort({ createdAt: -1 }).skip(page.skip).limit(page.size).lean(),
      this.slots.countDocuments(filter),
    ]);
    return this.pageResult(items.map(presentSlot), total, page);
  }

  async getSlot(id: string) {
    const slotId = objectId(id, 'Slot not found');
    const slot: any = await this.slots.findById(slotId)
      .populate('categoryId', 'name slug kind')
      .populate('creatorId', 'fullName email')
      .populate('productId', 'name regularPrice')
      .lean();
    if (!slot) throw new NotFoundException('Slot not found');
    const [members, bookings] = await Promise.all([
      this.members.find({ slotId }).populate('userId', 'fullName email phone').sort({ joinedAt: 1 }).lean(),
      this.bookings.find({ slotId }).populate('userId', 'fullName email').sort({ createdAt: 1 }).lean(),
    ]);
    const bookingsByUser = new Map(bookings.map((booking: any) => [String(booking.userId?._id ?? booking.userId), booking]));
    const participants = members.map((member: any) => {
      const booking: any = bookingsByUser.get(String(member.userId?._id ?? member.userId));
      return {
        name: member.userId?.fullName ?? 'Unknown user',
        email: member.userId?.email ?? '',
        ...(member.userId?.phone && { phone: member.userId.phone }),
        joinedAt: member.joinedAt,
        status: booking?.fulfillmentStatus ?? (slot.status === 'CANCELLED' ? 'CANCELLED' : 'JOINED'),
        bookingId: booking ? String(booking._id) : null,
      };
    });
    const bookingSummaries = slot.status === 'CLOSED' ? bookings.map((booking: any) => ({
      bookingId: String(booking._id),
      name: booking.userId?.fullName ?? 'Unknown user',
      email: booking.userId?.email ?? '',
      fulfillmentStatus: booking.fulfillmentStatus ?? 'PENDING',
      discountStatus: booking.discountVisible ? 'READY' : 'BEING_FINALISED',
      lockedDiscountPercent: booking.lockedDiscountPercent,
      finalPrice: booking.finalPrice,
      quantityPerUser: booking.quantityPerUser,
    })) : [];
    return { slot, participants, bookings: bookingSummaries };
  }

  async cancelSlot(id: string, reason: string, adminId: string) {
    const slotId = objectId(id, 'Slot not found');
    const now = new Date();
    const slot = await this.slots.findOneAndUpdate(
      { _id: slotId, status: 'OPEN' },
      { $set: { status: 'CANCELLED', cancelReason: reason.trim(), cancelledAt: now } },
      { new: true },
    ).lean();
    if (!slot) {
      const existing = await this.slots.findById(slotId).lean();
      if (!existing) throw new NotFoundException('Slot not found');
      if (existing.status === 'CANCELLED') return { slot: existing, alreadyCancelled: true };
      throw new ConflictException('Only open slots can be cancelled');
    }
    const members = await this.members.find({ slotId }).select('userId').lean();
    if (members.length) {
      await this.notifications.bulkWrite(members.map((member: any) => {
        const dedupeKey = `slot-cancelled:${slotId}:${member.userId}`;
        return { updateOne: {
          filter: { dedupeKey },
          update: { $setOnInsert: {
            userId: member.userId,
            title: 'Slot cancelled',
            message: reason.trim(),
            type: 'SLOT_CANCELLED',
            data: { slotId: String(slotId) },
            dedupeKey,
          } },
          upsert: true,
        } };
      }), { ordered: false });
    }
    await this.slots.updateOne({ _id: slotId, status: 'CANCELLED', cancellationNotifiedAt: { $exists: false } }, { $set: { cancellationNotifiedAt: now } });
    await this.audit.write(adminId, 'SLOT_CANCELLED', 'SLOT', String(slotId), reason.trim());
    return { slot, alreadyCancelled: false };
  }

  async setFinalDiscount(id: string, percent: number, adminId: string) {
    const slotId = objectId(id, 'Slot not found');
    const slot: any = await this.slots.findById(slotId).lean();
    if (!slot) throw new NotFoundException('Slot not found');
    if (slot.status !== 'CLOSED') throw new ConflictException('Final discount can only be set for closed slots');
    const bookings = await this.bookings.find({ slotId }).lean();
    if (bookings.some((booking: any) => booking.discountVisible === true)) {
      throw new ConflictException('The final discount has already been revealed');
    }
    const changed = slot.lockedDiscountPercent !== percent || bookings.some((booking: any) => booking.lockedDiscountPercent !== percent);
    if (!changed) return { updated: bookings.length, percent, unchanged: true };
    await this.slots.updateOne({ _id: slotId, status: 'CLOSED' }, { $set: { lockedDiscountPercent: percent } });
    if (bookings.length) {
      await this.bookings.bulkWrite(bookings.map((booking: any) => {
        const update: any = { lockedDiscountPercent: percent };
        if (booking.productUnitPrice != null) update.finalPrice = Number(booking.productUnitPrice) * Number(booking.quantityPerUser) * (1 - percent / 100);
        return { updateOne: { filter: { _id: booking._id, discountVisible: { $ne: true } }, update: { $set: update } } };
      }), { ordered: false });
    }
    await this.audit.write(adminId, 'SLOT_FINAL_DISCOUNT_SET', 'SLOT', String(slotId), `Final discount set to ${percent}%`);
    return { updated: bookings.length, percent, unchanged: false };
  }

  async revealSlotDiscount(id: string, adminId: string) {
    const slotId = objectId(id, 'Slot not found');
    const now = new Date();
    const slot: any = await this.slots.findById(slotId).lean();
    if (!slot) throw new NotFoundException('Slot not found');
    if (slot.status !== 'CLOSED') throw new ConflictException('Discounts can only be revealed for closed slots');
    const bookings = await this.bookings.find({ slotId }).lean();
    if (!bookings.length) throw new ConflictException('This slot has no bookings to reveal');
    const pending = bookings.filter((booking: any) => booking.discountVisible !== true);
    if (!pending.length) return { revealed: 0, alreadyRevealed: true };
    await this.slots.updateOne({ _id: slotId, status: 'CLOSED' }, { $set: { discountRevealAt: now } });
    await this.bookings.updateMany(
      { slotId, discountVisible: { $ne: true } },
      { $set: { discountRevealAt: now } },
    );
    await this.audit.write(adminId, 'SLOT_DISCOUNT_REVEALED_EARLY', 'SLOT', String(slotId), 'Admin requested early discount reveal');
    return { revealed: pending.length, alreadyRevealed: false };
  }

  async listBookings(query: AdminBookingListDto = new AdminBookingListDto()) {
    const page = this.page(query);
    const filter: FilterQuery<Booking> = {};
    if (query.slotId) filter.slotId = objectId(query.slotId, 'Slot not found');
    const conditions: any[] = [];
    if (query.status === 'PENDING') {
      conditions.push({ $or: [{ fulfillmentStatus: 'PENDING' }, { fulfillmentStatus: { $exists: false } }] });
    } else if (query.status) {
      filter.fulfillmentStatus = query.status;
    }
    if (query.discountStatus === 'READY') filter.discountVisible = true;
    if (query.discountStatus === 'BEING_FINALISED') filter.discountVisible = { $ne: true };
    if (query.q?.trim()) {
      const search = new RegExp(escapeRegex(query.q.trim()), 'i');
      const users = await this.users.find({ $or: [{ fullName: search }, { email: search }] }).select('_id').lean();
      conditions.push({ $or: [{ productName: search }, { userId: { $in: users.map((user: any) => user._id) } }] });
    }
    if (conditions.length) filter.$and = conditions;
    const [items, total] = await Promise.all([
      this.bookings.find(filter).populate('userId', 'fullName email phone').populate('slotId', 'productName city status deadline').populate('categoryId', 'name').sort({ createdAt: -1 }).skip(page.skip).limit(page.size).lean(),
      this.bookings.countDocuments(filter),
    ]);
    return this.pageResult(items.map((booking: any) => this.adminBooking(booking)), total, page);
  }

  async getBooking(id: string) {
    const bookingId = objectId(id, 'Booking not found');
    const booking = await this.bookings.findById(bookingId).populate('userId', 'fullName email phone').populate('slotId', 'productName city status deadline lockedDiscountPercent').populate('categoryId', 'name').lean();
    if (!booking) throw new NotFoundException('Booking not found');
    return this.adminBooking(booking);
  }

  async updateBooking(id: string, patch: { fulfillmentStatus?: string; adminNote?: string }, adminId: string) {
    const bookingId = objectId(id, 'Booking not found');
    if (patch.fulfillmentStatus === undefined && patch.adminNote === undefined) throw new BadRequestException('Provide a fulfillment status or admin note');
    const booking: any = await this.bookings.findById(bookingId).lean();
    if (!booking) throw new NotFoundException('Booking not found');
    if (patch.fulfillmentStatus === 'CANCELLED' && !patch.adminNote?.trim()) {
      throw new BadRequestException('A note is required when cancelling a booking');
    }
    const statusChanged = patch.fulfillmentStatus !== undefined && patch.fulfillmentStatus !== (booking.fulfillmentStatus ?? 'PENDING');
    const update: any = {};
    if (patch.fulfillmentStatus !== undefined) update.fulfillmentStatus = patch.fulfillmentStatus;
    if (patch.adminNote !== undefined) update.adminNote = patch.adminNote.trim();
    const updated = await this.bookings.findByIdAndUpdate(bookingId, { $set: update }, { new: true, runValidators: true }).lean();
    if (!updated) throw new NotFoundException('Booking not found');
    if (statusChanged) {
      const status = patch.fulfillmentStatus!;
      const transitionId = new Date((updated as any).updatedAt ?? Date.now()).getTime();
      const dedupeKey = `admin-booking-status:${bookingId}:${status}:${transitionId}`;
      await this.notifications.updateOne({ dedupeKey }, { $setOnInsert: {
        userId: booking.userId,
        title: 'Booking status updated',
        message: `Your booking for ${booking.productName} is now ${status.toLowerCase()}.`,
        type: 'BOOKING_STATUS_UPDATED',
        data: { bookingId: String(bookingId), status },
        dedupeKey,
      } }, { upsert: true });
      await this.audit.write(adminId, 'BOOKING_STATUS_CHANGED', 'BOOKING', String(bookingId), patch.adminNote?.trim() || booking.adminNote || status);
    } else if (patch.adminNote !== undefined) {
      await this.audit.write(adminId, 'BOOKING_NOTE_UPDATED', 'BOOKING', String(bookingId), patch.adminNote.trim());
    }
    return this.getBooking(String(bookingId));
  }

  async listAuditLogs(query: AdminPaginationDto = new AdminPaginationDto()) {
    const page = this.page(query);
    const [items, total] = await Promise.all([
      this.audit.findNewest(page.skip, page.size),
      this.audit.count(),
    ]);
    return this.pageResult(items, total, page);
  }

  async listSellersLegacy(page = 1, limit = 20, verificationStatus?: string) {
    return this.listSellers(page, limit, verificationStatus);
  }

  async listProducts(page = 1, limit = 20, status = 'PENDING_APPROVAL') {
    const pagination = this.pagination(page, limit);
    const filter = { status };
    const [items, total] = await Promise.all([
      this.products.find(filter).populate('categoryId', 'name').populate('sellerId', 'businessName').sort({ createdAt: 1 }).skip(pagination.skip).limit(pagination.size).lean(),
      this.products.countDocuments(filter),
    ]);
    return this.pageResult(items, total, pagination);
  }

  private adminBooking(booking: any) {
    return {
      ...booking,
      fulfillmentStatus: booking.fulfillmentStatus ?? 'PENDING',
      discountStatus: booking.discountVisible ? 'READY' : 'BEING_FINALISED',
      discountVisible: booking.discountVisible === true,
    };
  }

  private page(query: AdminPaginationDto) {
    return this.pagination(query.page, query.limit);
  }

  private pagination(page = 1, limit = 20) {
    const size = Math.min(50, Math.max(1, Number(limit) || 20));
    const currentPage = Math.max(1, Number(page) || 1);
    return { size, page: currentPage, skip: (currentPage - 1) * size };
  }

  private pageResult<T>(items: T[], total: number, page: { size: number; page: number }) {
    return { items, pagination: { page: page.page, limit: page.size, total, pages: Math.ceil(total / page.size) } };
  }
}

function objectId(id: string, message: string) {
  if (!Types.ObjectId.isValid(id)) throw new NotFoundException(message);
  return new Types.ObjectId(id);
}

function escapeRegex(value: string) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}
