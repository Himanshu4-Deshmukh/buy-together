import { ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Booking, Category, Notification, Slot, User } from '../database/schemas/marketplace.schemas';
import { presentBooking } from './booking-public.util';

@Injectable()
export class BookingsService {
  constructor(
    @InjectModel(Booking.name) private readonly bookings: Model<Booking>,
    @InjectModel(Slot.name) private readonly slots: Model<Slot>,
    @InjectModel(Category.name) private readonly categories: Model<Category>,
    @InjectModel(User.name) private readonly users: Model<User>,
    @InjectModel(Notification.name) private readonly notifications: Model<Notification>,
  ) {}
  async mine(userId: string) {
    const rows = await this.bookings.find({ userId }).sort({ createdAt: -1 }).populate('categoryId', 'name slug').populate('slotId', 'city deadline status productName brandModel materialKey unitPrice siteVisitStatus siteVisitAt tokenAmount sellerName sellerPhone sellerPaymentDetails').lean();
    return rows.map(presentBooking);
  }
  async get(id: string, userId: string) {
    const booking = await this.bookings.findById(id).populate('categoryId', 'name slug').populate('slotId', 'city deadline status productName brandModel siteVisitStatus siteVisitAt tokenAmount sellerName sellerPhone sellerPaymentDetails').lean();
    if (!booking) throw new NotFoundException('Booking not found');
    if (String(booking.userId) !== userId) throw new ForbiddenException();
    // Future payment endpoints must open only after discountVisible is true.
    return presentBooking(booking);
  }

  async requestSiteVisit(id: string, userId: string) {
    const booking: any = await this.ownedBooking(id, userId);
    const slot: any = await this.slots.findById(booking.slotId).lean();
    if (!slot || slot.status !== 'CLOSED') throw new ConflictException('Site visits can be requested after the buying period ends');
    if (!(await this.isPropertySlot(slot.categoryId))) throw new ConflictException('Site visits are only available for the Properties category');
    if (booking.siteVisitRequestedAt) return this.get(id, userId);
    const now = new Date();
    await this.bookings.updateOne({ _id: booking._id, userId }, { $set: { siteVisitRequestedAt: now } });
    await this.slots.updateOne({ _id: slot._id, siteVisitStatus: { $in: [null, 'NOT_REQUESTED'] } }, { $set: { siteVisitStatus: 'REQUESTED' } });
    return this.get(id, userId);
  }

  async simulateTokenPayment(id: string, userId: string, paymentMethod: 'UPI' | 'CARD' | 'BANK_TRANSFER') {
    if (!demoTokenPaymentsEnabled()) throw new ForbiddenException('Demo payments are disabled');
    const booking: any = await this.ownedBooking(id, userId);
    const slot: any = await this.slots.findById(booking.slotId).lean();
    if (!slot || !(await this.isPropertySlot(slot.categoryId))) throw new ConflictException('This booking is not in the Properties category');
    if (!booking.discountVisible) throw new ConflictException('The final discount must be revealed before paying the token');
    if (!slot.tokenAmount || slot.tokenAmount <= 0) throw new ConflictException('The team has not set the token amount yet');
    if (booking.tokenPaidAt) return this.get(id, userId);
    const paidAt = new Date();
    const receipt = `DEMO-${String(booking._id).slice(-6).toUpperCase()}-${paidAt.getTime().toString().slice(-6)}`;
    const result = await this.bookings.updateOne({ _id: booking._id, tokenPaidAt: { $exists: false } }, { $set: { tokenPaidAt: paidAt, tokenPaymentReference: receipt, tokenReceiptNumber: receipt, tokenPaymentMode: 'SIMULATED', tokenPaymentMethod: paymentMethod } });
    if (result.modifiedCount) await this.notifyAdminsTokenReceived(booking, slot, paymentMethod, receipt, paidAt, 'SIMULATED');
    return this.get(id, userId);
  }

  async reportSellerPayment(id: string, userId: string, reference: string, paymentType: 'BOOKING' | 'FINAL' = 'BOOKING') {
    const booking: any = await this.ownedBooking(id, userId);
    if (!booking.tokenPaidAt) throw new ConflictException('Seller details are available after the token is received');
    const slot: any = await this.slots.findById(booking.slotId).lean();
    if (!slot || !(await this.isPropertySlot(slot.categoryId))) throw new ConflictException('This booking is not in the Properties category');
    const update = paymentType === 'FINAL'
      ? { finalPaymentReference: reference.trim(), finalPaymentReportedAt: new Date() }
      : { bookingPaymentReference: reference.trim(), bookingPaymentReportedAt: new Date() };
    if (paymentType === 'FINAL' && !booking.agreementSigned) throw new ConflictException('Final payment can be reported after the agreement is signed');
    if (paymentType === 'FINAL' && booking.finalPaymentReference) throw new ConflictException('Final payment reference has already been submitted');
    if (paymentType !== 'FINAL' && booking.bookingPaymentReference) throw new ConflictException('Booking payment reference has already been submitted');
    await this.bookings.updateOne({ _id: booking._id }, { $set: update });
    return this.get(id, userId);
  }

  private async ownedBooking(id: string, userId: string) {
    const booking: any = await this.bookings.findById(id).lean();
    if (!booking) throw new NotFoundException('Booking not found');
    if (String(booking.userId) !== userId) throw new ForbiddenException();
    return booking;
  }

  private async isPropertySlot(categoryId: any) {
    const category = await this.categories.findById(categoryId).select('slug').lean();
    return category?.slug === 'property-buying';
  }

  private async notifyAdminsTokenReceived(booking: any, slot: any, paymentMethod: string, receipt: string, paidAt: Date, mode: string) {
    const [admins, customer, category] = await Promise.all([
      this.users.find({ roles: { $in: ['ADMIN', 'SUPER_ADMIN'] }, status: 'ACTIVE' }).select('_id').lean(),
      this.users.findById(booking.userId).select('fullName email phone').lean(),
      this.categories.findById(booking.categoryId).select('name').lean(),
    ]);
    if (!admins.length) return;
    const amount = Number(slot.tokenAmount ?? 0);
    const customerName = customer?.fullName ?? 'Customer';
    const slotName = slot.productName ?? booking.productName;
    const receivedAt = new Intl.DateTimeFormat('en-IN', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'Asia/Kolkata' }).format(paidAt);
    const contact = [customer?.email, customer?.phone].filter(Boolean).join(' · ');
    const categoryName = category?.slug === 'property-buying' ? 'Properties' : category?.name ?? 'Category';
    const message = `${mode === 'SIMULATED' ? 'Demo token payment recorded' : 'Token payment received'}: ₹${amount} from ${customerName}${contact ? ` (${contact})` : ''} for ${slotName} · ${categoryName}, ${slot.city ?? 'location not set'}. Method: ${paymentMethod}. Receipt: ${receipt}. Received: ${receivedAt}.`;
    const dedupeKey = `token-payment-received:${booking._id}`;
    await this.notifications.bulkWrite(admins.map((admin: any) => ({ updateOne: {
      filter: { dedupeKey: `${dedupeKey}:${admin._id}` },
      update: { $setOnInsert: {
        userId: admin._id,
        title: mode === 'SIMULATED' ? 'Demo token payment recorded' : 'Token payment received',
        message,
        type: 'TOKEN_PAYMENT_RECEIVED',
        data: {
          bookingId: String(booking._id), slotId: String(slot._id), customerId: String(booking.userId),
          customerName, customerEmail: customer?.email ?? null, customerPhone: customer?.phone ?? null,
          category: categoryName, slotName, city: slot.city ?? null,
          amount, paymentMethod, paymentMode: mode, receiptNumber: receipt, paymentAt: paidAt,
        },
        dedupeKey: `${dedupeKey}:${admin._id}`,
      } }, upsert: true,
    } })), { ordered: false });
  }
}

function demoTokenPaymentsEnabled() {
  return process.env.NODE_ENV !== 'production' || process.env.ENABLE_DEMO_TOKEN_PAYMENTS === 'true';
}
