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
  Property,
  Slot,
  SlotMember,
  User,
} from '../database/schemas/marketplace.schemas';
import { AdminAuditService } from './admin-audit.service';
import {
  AdminBookingListDto,
  AdminTokenPaymentListDto,
  AdminPaginationDto,
  AdminSlotListDto,
  AdminUserListDto,
  UpdateAdminBookingDto,
  UpdateAdminPropertySlotDto,
} from './admin.dto';
import { presentSlot } from '../slots/slot-public.util';
import { WorkflowRealtimeService } from '../realtime/workflow-realtime.service';
import { BookingsService } from '../bookings/bookings.service';

@Injectable()
export class AdminService {
  constructor(
    @InjectModel(User.name) private readonly users: Model<User>,
    @InjectModel(Slot.name) private readonly slots: Model<Slot>,
    @InjectModel(Booking.name) private readonly bookings: Model<Booking>,
    @InjectModel(Property.name) private readonly properties: Model<Property>,
    @InjectModel(Category.name) private readonly categories: Model<Category>,
    @InjectModel(SlotMember.name) private readonly members: Model<SlotMember>,
    @InjectModel(Notification.name) private readonly notifications: Model<Notification>,
    private readonly audit: AdminAuditService,
    private readonly realtime: WorkflowRealtimeService,
    private readonly bookingsService: BookingsService,
  ) {}

  async dashboard() {
    const now = new Date();
    const [
      users,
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
      users, slots, openSlots,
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

  async listSlots(query: AdminSlotListDto = new AdminSlotListDto()) {
    const page = this.page(query);
    const listingCategoryIds = await this.categories.find({ kind: 'LISTING' }).distinct('_id');
    const categoryFilter = query.categoryId
      ? { $eq: new Types.ObjectId(query.categoryId), $nin: listingCategoryIds }
      : { $nin: listingCategoryIds };
    const filter: any = { categoryId: categoryFilter, ...(query.status && { status: query.status }) };
    const [items, total] = await Promise.all([
      this.slots.find(filter).populate('categoryId', 'name').populate('creatorId', 'fullName email').sort({ createdAt: -1 }).skip(page.skip).limit(page.size).lean(),
      this.slots.countDocuments(filter),
    ]);
    return this.pageResult(items.map((slot: any) => presentSlot(slot, true)), total, page);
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
    const categoryName = slot.categoryId?.slug === 'property-buying'
      ? 'Properties'
      : slot.categoryId?.name;
    return { slot: { ...slot, categoryName }, participants, bookings: bookingSummaries };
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
    const category = await this.categories.findById(slot.categoryId).select('slug').lean();
    if (category?.slug === 'property-buying' && slot.siteVisitStatus !== 'COMPLETED') {
      throw new ConflictException('Complete the site visit before setting the final discount');
    }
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
    const category = await this.categories.findById(slot.categoryId).select('slug').lean();
    if (category?.slug === 'property-buying' && slot.siteVisitStatus !== 'COMPLETED') {
      throw new ConflictException('Complete the site visit before revealing the final discount');
    }
    const bookings = await this.bookings.find({ slotId }).lean();
    if (!bookings.length) throw new ConflictException('This slot has no bookings to reveal');
    const pending = bookings.filter((booking: any) => booking.discountVisible !== true);
    if (!pending.length) return { revealed: 0, alreadyRevealed: true };
    const revealedAt = now;
    const revealed = await this.bookings.updateMany(
      { _id: { $in: pending.map((booking: any) => booking._id) }, discountVisible: { $ne: true } },
      { $set: { discountVisible: true, discountRevealAt: revealedAt, discountRevealNotified: true, offerResponse: 'PENDING' } },
    );
    if (!revealed.modifiedCount) return { revealed: 0, alreadyRevealed: true };
    await this.slots.updateOne({ _id: slotId, status: 'CLOSED' }, { $set: { discountRevealAt: revealedAt } });
    for (const booking of pending as any[]) {
      const dedupeKey = `discount-revealed:${booking._id}`;
      const message = `Your final discount for ${booking.productName} is ready: ${booking.lockedDiscountPercent}%. Review the offer in My Bookings.`;
      const notice = await this.notifications.updateOne({ dedupeKey }, { $setOnInsert: {
        userId: booking.userId,
        title: 'Your final offer is ready',
        message,
        type: 'DISCOUNT_REVEALED',
        data: { bookingId: String(booking._id), slotId: String(slotId), offerResponse: 'PENDING' },
        dedupeKey,
      } }, { upsert: true });
      if (notice.upsertedCount) {
        const saved = await this.notifications.findOne({ dedupeKey }).lean();
        this.realtime.notification(String(booking.userId), saved);
      }
      this.realtime.toUser(String(booking.userId), 'property:offer-ready', {
        bookingId: String(booking._id), slotId: String(slotId),
        discountPercent: booking.lockedDiscountPercent, finalPrice: booking.finalPrice,
        revealedAt, offerResponse: 'PENDING',
      });
    }
    await this.audit.write(adminId, 'SLOT_DISCOUNT_REVEALED_EARLY', 'SLOT', String(slotId), 'Admin requested early discount reveal');
    this.realtime.toAdmins('property:discount-revealed', { slotId: String(slotId), revealed: revealed.modifiedCount, revealedAt });
    return { revealed: revealed.modifiedCount, alreadyRevealed: false, revealedAt };
  }

  async updatePropertySlot(id: string, patch: UpdateAdminPropertySlotDto, adminId: string) {
    const slotId = objectId(id, 'Slot not found');
    const slot: any = await this.slots.findById(slotId).lean();
    if (!slot) throw new NotFoundException('Slot not found');
    const category = await this.categories.findById(slot.categoryId).select('slug').lean();
    const isProperty = category?.slug === 'property-buying';
    const hasPropertyFields = patch.siteVisitStatus !== undefined || patch.siteVisitAt !== undefined ||
      patch.sellerName !== undefined || patch.sellerPhone !== undefined || patch.sellerPaymentDetails !== undefined;
    if (!isProperty && hasPropertyFields) throw new BadRequestException('Site visits and seller details are only available for property slots');
    const update: any = {};
    if (patch.siteVisitStatus !== undefined) update.siteVisitStatus = patch.siteVisitStatus;
    if (patch.siteVisitAt !== undefined) {
      const date = new Date(patch.siteVisitAt);
      if (Number.isNaN(date.getTime())) throw new BadRequestException('Enter a valid site visit date');
      update.siteVisitAt = date;
      update.siteVisitStatus ??= 'SCHEDULED';
    }
    if (patch.tokenAmount !== undefined) update.tokenAmount = patch.tokenAmount;
    if (patch.sellerName !== undefined) update.sellerName = patch.sellerName.trim();
    if (patch.sellerPhone !== undefined) update.sellerPhone = patch.sellerPhone.trim();
    if (patch.sellerPaymentDetails !== undefined) update.sellerPaymentDetails = patch.sellerPaymentDetails.trim();
    if (!Object.keys(update).length) throw new BadRequestException('Provide property workflow details');
    const updated = await this.slots.findByIdAndUpdate(slotId, { $set: update }, { new: true, runValidators: true }).lean();
    await this.audit.write(adminId, 'SLOT_PAYMENT_DETAILS_UPDATED', 'SLOT', String(slotId), `Slot workflow updated: ${Object.keys(update).join(', ')}`);
    return updated;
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

  async listTokenPayments(query: AdminTokenPaymentListDto = new AdminTokenPaymentListDto()) {
    const page = this.page(query);
    const propertyCategory: any = await this.categories.findOne({ slug: 'property-buying' }).select('_id').lean();
    if (!propertyCategory) return this.pageResult([], 0, page);
    const filter: any = {
      categoryId: propertyCategory._id,
      tokenPaidAt: { $exists: true, $ne: null },
      ...(query.mode && { tokenPaymentMode: query.mode }),
    };
    const [items, total] = await Promise.all([
      this.bookings.find(filter)
        .populate('userId', 'fullName email phone')
        .populate('slotId', 'productName city status deadline tokenAmount')
        .populate('categoryId', 'name slug')
        .sort({ tokenPaidAt: -1 }).skip(page.skip).limit(page.size).lean(),
      this.bookings.countDocuments(filter),
    ]);
    return this.pageResult(items.map((booking: any) => ({
      ...booking,
      categoryId: booking.categoryId?.slug === 'property-buying'
        ? { ...booking.categoryId, name: 'Properties' }
        : booking.categoryId,
    })), total, page);
  }

  async getBooking(id: string) {
    const bookingId = objectId(id, 'Booking not found');
    const booking = await this.bookings.findById(bookingId).populate('userId', 'fullName email phone').populate('slotId', 'productName city status deadline lockedDiscountPercent tokenAmount sellerName sellerPhone sellerPaymentDetails siteVisitStatus siteVisitAt').populate('categoryId', 'name slug').lean();
    if (!booking) throw new NotFoundException('Booking not found');
    return this.adminBooking(booking);
  }

  async setBookingTokenAmount(id: string, tokenAmount: number, adminId: string) {
    const bookingId = objectId(id, 'Booking not found');
    const booking: any = await this.bookings.findById(bookingId).lean();
    if (!booking) throw new NotFoundException('Booking not found');
    const category: any = await this.categories.findById(booking.categoryId).select('slug').lean();
    if (category?.slug !== 'automobile') {
      throw new BadRequestException('Token amounts can only be set for Automobile bookings');
    }
    if (booking.tokenPaidAt || booking.tokenPaymentOrderId) {
      const recovered = await this.bookingsService.recoverTokenAmountFromOrder(
        String(bookingId),
        tokenAmount,
      );
      await this.audit.write(
        adminId,
        'BOOKING_TOKEN_AMOUNT_CONFIRMED',
        'BOOKING',
        String(bookingId),
        `Existing token amount confirmed as ${recovered.tokenAmount}`,
      );
      return this.getBooking(String(bookingId));
    }
    const updated = await this.bookings.findOneAndUpdate(
      {
        _id: bookingId,
        tokenPaidAt: { $in: [null, undefined] },
        tokenPaymentOrderId: { $in: [null, undefined] },
      },
      { $set: { tokenAmount } },
      { new: true, runValidators: true },
    ).lean();
    if (!updated) throw new ConflictException('The token amount cannot be changed after a payment order is created');
    await this.audit.write(
      adminId,
      'BOOKING_TOKEN_AMOUNT_UPDATED',
      'BOOKING',
      String(bookingId),
      `Token amount set to ${tokenAmount}`,
    );
    return this.getBooking(String(bookingId));
  }

  async recoverBookingTokenAmount(id: string, adminId: string) {
    const bookingId = objectId(id, 'Booking not found');
    const booking: any = await this.bookings.findById(bookingId).lean();
    if (!booking) throw new NotFoundException('Booking not found');
    const category: any = await this.categories.findById(booking.categoryId).select('slug').lean();
    if (category?.slug !== 'automobile') {
      throw new BadRequestException('Token amounts can only be recovered for Automobile bookings');
    }
    const { tokenAmount } = await this.bookingsService.recoverTokenAmountFromOrder(String(bookingId));
    await this.audit.write(
      adminId,
      'BOOKING_TOKEN_AMOUNT_RECOVERED',
      'BOOKING',
      String(bookingId),
      `Token amount recovered as ${tokenAmount}`,
    );
    return this.getBooking(String(bookingId));
  }

  async updateBooking(id: string, patch: UpdateAdminBookingDto, adminId: string) {
    const bookingId = objectId(id, 'Booking not found');
    const propertyPatch = ['propertyStatus', 'tokenPaymentReference'].some((key) => (patch as any)[key] !== undefined);
    if (patch.fulfillmentStatus === undefined && patch.adminNote === undefined && patch.vehicleBookingStep === undefined && !propertyPatch) throw new BadRequestException('Provide a booking update');
    const booking: any = await this.bookings.findById(bookingId).lean();
    if (!booking) throw new NotFoundException('Booking not found');
    if (patch.fulfillmentStatus === 'CANCELLED' && !patch.adminNote?.trim()) {
      throw new BadRequestException('A note is required when cancelling a booking');
    }
    const statusChanged = patch.fulfillmentStatus !== undefined && patch.fulfillmentStatus !== (booking.fulfillmentStatus ?? 'PENDING');
    let vehicleProgressChanged = patch.vehicleBookingStep !== undefined && patch.vehicleBookingStep !== (booking.vehicleBookingStep ?? 0);
    const update: any = {};
    if (patch.fulfillmentStatus !== undefined) update.fulfillmentStatus = patch.fulfillmentStatus;
    if (patch.adminNote !== undefined) update.adminNote = patch.adminNote.trim();
    const slot: any = await this.slots.findById(booking.slotId).select('categoryId productName city tokenAmount').lean();
    const category = slot ? await this.categories.findById(slot.categoryId).select('slug name').lean() : null;
    if (patch.vehicleBookingStep !== undefined) {
      if (category?.slug !== 'automobile') throw new BadRequestException('Vehicle progress is only available for Automobile bookings');
      const completedAt = [...(booking.vehicleBookingCompletedAt ?? [])];
      const now = new Date();
      for (let step = 0; step < patch.vehicleBookingStep; step += 1) {
        if (completedAt[step] == null) {
          completedAt[step] = now;
          vehicleProgressChanged = true;
        }
      }
      update.vehicleBookingStep = patch.vehicleBookingStep;
      update.vehicleBookingCompletedAt = completedAt;
    }
    const tokenNewlyReceived = category?.slug === 'property-buying' && !booking.tokenPaidAt && !!patch.tokenPaymentReference?.trim();
    if (category?.slug === 'property-buying') {
      if (patch.propertyStatus !== undefined) update.fulfillmentStatus = patch.propertyStatus;
      if (patch.tokenPaymentReference?.trim()) {
        if (!booking.tokenPaidAt && booking.offerResponse !== 'ACCEPTED') {
          throw new ConflictException('The customer must accept the final offer before token payment can be confirmed');
        }
        if (!slot?.tokenAmount || Number(slot.tokenAmount) <= 0) {
          throw new ConflictException('Set the token amount before confirming receipt');
        }
        update.tokenPaymentReference = patch.tokenPaymentReference.trim();
        update.tokenPaidAt = booking.tokenPaidAt ?? new Date();
        update.tokenPaymentMode = booking.tokenPaymentMode ?? 'MANUAL';
        update.tokenReceiptNumber = booking.tokenReceiptNumber ?? `TEAM-${String(bookingId).slice(-6).toUpperCase()}-${Date.now().toString().slice(-6)}`;
      }
    }
    const updated = await this.bookings.findByIdAndUpdate(bookingId, { $set: update }, { new: true, runValidators: true }).lean();
    if (!updated) throw new NotFoundException('Booking not found');
    if (tokenNewlyReceived) await this.notifyAdminsTokenReceived(booking, slot, category?.slug === 'property-buying' ? 'Properties' : category?.name ?? 'Category', update.tokenPaymentMode ?? 'MANUAL', update.tokenPaymentMethod, update.tokenReceiptNumber ?? update.tokenPaymentReference, update.tokenPaidAt ?? new Date());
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
    if (vehicleProgressChanged) {
      await this.audit.write(adminId, 'VEHICLE_BOOKING_PROGRESS_UPDATED', 'BOOKING', String(bookingId), `Completed ${patch.vehicleBookingStep} of 7 vehicle booking steps`);
      this.realtime.toUser(String(booking.userId), 'vehicle-booking:progress-updated', {
        bookingId: String(bookingId),
        vehicleBookingStep: updated.vehicleBookingStep ?? 0,
        vehicleBookingCompletedAt: updated.vehicleBookingCompletedAt ?? [],
      });
      this.realtime.toAdmins('vehicle-booking:progress-updated', {
        bookingId: String(bookingId),
        vehicleBookingStep: updated.vehicleBookingStep ?? 0,
      });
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

  private adminBooking(booking: any) {
    const categoryId = booking.categoryId && typeof booking.categoryId === 'object'
      ? { ...booking.categoryId }
      : booking.categoryId;
    if (categoryId?.slug === 'property-buying' || categoryId?.name?.toLowerCase() === 'property') {
      categoryId.name = 'Properties';
    }
    return {
      ...booking,
      ...(categoryId ? { categoryId } : {}),
      fulfillmentStatus: booking.fulfillmentStatus ?? 'PENDING',
      discountStatus: booking.discountVisible ? 'READY' : 'BEING_FINALISED',
      discountVisible: booking.discountVisible === true,
      offerResponse: booking.offerResponse ?? (booking.tokenPaidAt ? 'ACCEPTED' : 'PENDING'),
      tokenAmount: booking.tokenAmount ?? booking.tokenPaymentAmount ?? null,
    };
  }

  private async notifyAdminsTokenReceived(booking: any, slot: any, categoryName: string, mode: string, paymentMethod: string | undefined, receipt: string, paidAt: Date) {
    const [admins, customer] = await Promise.all([
      this.users.find({ roles: { $in: ['ADMIN', 'SUPER_ADMIN'] }, status: 'ACTIVE' }).select('_id').lean(),
      this.users.findById(booking.userId).select('fullName email phone').lean(),
    ]);
    const amount = Number(slot?.tokenAmount ?? 0);
    const customerName = customer?.fullName ?? 'Customer';
    const slotName = slot?.productName ?? booking.productName;
    const title = mode === 'SIMULATED' ? 'Demo token payment recorded' : 'Token payment received';
    const receivedAt = new Intl.DateTimeFormat('en-IN', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'Asia/Kolkata' }).format(paidAt);
    const contact = [customer?.email, customer?.phone].filter(Boolean).join(' · ');
    const message = `${title}: ₹${amount} from ${customerName}${contact ? ` (${contact})` : ''} for ${slotName} · ${categoryName}, ${slot?.city ?? 'location not set'}. Method: ${paymentMethod ?? 'Manual confirmation'}. Receipt: ${receipt}. Received: ${receivedAt}.`;
    if (admins.length) await this.notifications.bulkWrite(admins.map((admin: any) => ({ updateOne: {
      filter: { dedupeKey: `token-payment-received:${booking._id}:${admin._id}` },
      update: { $setOnInsert: {
        userId: admin._id, title, message, type: 'TOKEN_PAYMENT_RECEIVED',
        data: {
          bookingId: String(booking._id), slotId: String(booking.slotId), customerId: String(booking.userId),
          customerName, customerEmail: customer?.email ?? null, customerPhone: customer?.phone ?? null,
          category: categoryName, slotName, city: slot?.city ?? null, amount,
          paymentMethod: paymentMethod ?? 'MANUAL', paymentMode: mode,
          receiptNumber: receipt, paymentAt: paidAt,
        },
        dedupeKey: `token-payment-received:${booking._id}:${admin._id}`,
      } }, upsert: true,
    } })), { ordered: false });
    const userDedup = `token-payment-received-user:${booking._id}`;
    const userNotice = await this.notifications.updateOne({ dedupeKey: userDedup }, { $setOnInsert: {
      userId: booking.userId,
      title: 'Token payment received',
      message: `Your token payment of ₹${amount} for ${slotName} was confirmed. Receipt: ${receipt}.`,
      type: 'TOKEN_PAYMENT_RECEIVED',
      data: { bookingId: String(booking._id), slotId: String(booking.slotId), amount, receiptNumber: receipt, paymentAt: paidAt },
      dedupeKey: userDedup,
    } }, { upsert: true });
    if (userNotice.upsertedCount) {
      const saved = await this.notifications.findOne({ dedupeKey: userDedup }).lean();
      this.realtime.notification(String(booking.userId), saved);
    }
    const update = { bookingId: String(booking._id), slotId: String(booking.slotId), userId: String(booking.userId), amount, receiptNumber: receipt, paymentMode: mode, paidAt };
    this.realtime.toUser(String(booking.userId), 'token-payment:updated', update);
    this.realtime.toAdmins('token-payment:updated', update);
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
