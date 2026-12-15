import { BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException, Optional, ServiceUnavailableException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectModel } from '@nestjs/mongoose';
import { createHmac, timingSafeEqual } from 'crypto';
import { Model } from 'mongoose';
import { Booking, Category, Notification, Slot, User } from '../database/schemas/marketplace.schemas';
import { WorkflowRealtimeService } from '../realtime/workflow-realtime.service';
import { presentBooking } from './booking-public.util';
import { CloudinaryService } from '../cloudinary/cloudinary.service';

@Injectable()
export class BookingsService {
  constructor(
    @InjectModel(Booking.name) private readonly bookings: Model<Booking>,
    @InjectModel(Slot.name) private readonly slots: Model<Slot>,
    @InjectModel(Category.name) private readonly categories: Model<Category>,
    @InjectModel(User.name) private readonly users: Model<User>,
    @InjectModel(Notification.name) private readonly notifications: Model<Notification>,
    private readonly config: ConfigService,
    private readonly realtime: WorkflowRealtimeService,
    @Optional() private readonly cloudinary?: CloudinaryService,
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

  async submitDocuments(
    id: string,
    userId: string,
    incomeType: 'BUSINESS' | 'JOB',
    files: Record<string, Express.Multer.File[]>,
  ) {
    const booking: any = await this.bookings.findById(id).populate('categoryId', 'slug').lean();
    if (!booking) throw new NotFoundException('Booking not found');
    if (String(booking.userId) !== userId) throw new ForbiddenException();
    if (booking.categoryId?.slug !== 'automobile') {
      throw new ConflictException('Documents can only be submitted for automobile bookings');
    }
    if (booking.vehicleBookingStep !== 1) {
      throw new ConflictException('Documents can only be submitted during the Documents Submission step');
    }
    const cloudinary = this.cloudinary;
    if (!cloudinary) {
      throw new ServiceUnavailableException('Document uploads are not configured');
    }

    const documentFields = [
      ['aadhar', 'AADHAAR'],
      ['pan', 'PAN'],
      ['income', 'INCOME'],
      ['bankPrep', 'BANK_PREP'],
    ] as const;
    for (const [field] of documentFields) {
      const file = files?.[field]?.[0];
      if (!file?.buffer?.length) throw new BadRequestException(`Upload the ${field} document`);
    }

    const uploads = await Promise.allSettled(
      documentFields.map(async ([field, type]) => {
        const file = files[field][0];
        const stored = await cloudinary.uploadDocument(
          file,
          `automobile-bookings/${booking._id}/documents`,
        );
        return {
          type,
          fileName: file.originalname.slice(0, 150),
          publicId: stored.public_id,
          format: stored.format,
          uploadedAt: new Date(),
          status: 'PENDING',
        };
      }),
    );
    const rejected = uploads.find((result) => result.status === 'rejected');
    if (rejected?.status === 'rejected') {
      await Promise.allSettled(
        uploads
          .filter((result): result is PromiseFulfilledResult<any> => result.status === 'fulfilled')
          .map((result) => cloudinary.deleteDocument(result.value.publicId)),
      );
      throw rejected.reason;
    }
    const documents = uploads.map((result) =>
      (result as PromiseFulfilledResult<any>).value,
    );

    try {
      const saved = await this.bookings.updateOne(
        { _id: booking._id, userId, vehicleBookingStep: 1 },
        {
          $set: {
            vehicleBookingDocuments: documents,
            vehicleBookingIncomeType: incomeType,
            vehicleBookingDocumentsSubmittedAt: new Date(),
          },
        },
      );
      if (!saved.matchedCount) {
        throw new ConflictException('The booking step changed. Refresh and try again.');
      }
    } catch (error) {
      await Promise.allSettled(
        documents.map((document) => cloudinary.deleteDocument(document.publicId)),
      );
      throw error;
    }
    await Promise.allSettled(
      (booking.vehicleBookingDocuments ?? [])
        .filter((document: any) => document.publicId)
        .map((document: any) => cloudinary.deleteDocument(document.publicId)),
    );

    return {
      submitted: true,
      documents: documents.map(({ type, fileName, uploadedAt }) => ({ type, fileName, uploadedAt })),
    };
  }

  async respondToFinalOffer(id: string, userId: string, response: 'ACCEPTED' | 'REJECTED') {
    const booking: any = await this.ownedBooking(id, userId);
    if (!(await this.isPropertySlot(booking.categoryId))) {
      throw new ConflictException('Offer responses are only available for Properties bookings');
    }
    if (!booking.discountVisible) {
      throw new ConflictException('The final offer is not available yet');
    }
    if (booking.offerResponse === response) return this.get(id, userId);
    if (booking.offerResponse && booking.offerResponse !== 'PENDING') {
      throw new ConflictException('Your offer response has already been recorded');
    }

    const respondedAt = new Date();
    const result = await this.bookings.updateOne(
      { _id: booking._id, userId, discountVisible: true, offerResponse: { $in: [null, 'PENDING'] } },
      { $set: { offerResponse: response, offerRespondedAt: respondedAt } },
    );
    if (!result.modifiedCount) {
      const current: any = await this.ownedBooking(id, userId);
      if (current.offerResponse === response) return this.get(id, userId);
      throw new ConflictException('Your offer response has already been recorded');
    }

    const slot: any = await this.slots.findById(booking.slotId).select('productName city').lean();
    const title = response === 'ACCEPTED' ? 'Final offer accepted' : 'Final offer declined';
    const message = `${booking.productName}: customer ${response.toLowerCase()} the final Properties offer.`;
    await this.notifyAdminsForBooking(booking, title, message, 'PROPERTY_OFFER_RESPONSE', {
      response, respondedAt, slotName: slot?.productName ?? booking.productName,
      city: slot?.city ?? null,
    });
    const userNotification = await this.persistNotification({
      userId,
      title: response === 'ACCEPTED' ? 'Token payment is ready' : 'Offer response saved',
      message: response === 'ACCEPTED'
        ? 'Your final offer is accepted. You can continue to the token payment.'
        : 'Your decision has been saved. You can contact our team if you change your mind.',
      type: 'PROPERTY_OFFER_RESPONSE',
      data: { bookingId: String(booking._id), slotId: String(booking.slotId), response },
      dedupeKey: `property-offer-response-user:${booking._id}`,
    });
    if (userNotification) this.realtime.notification(userId, userNotification);
    this.realtime.toAdmins('property:offer-response', {
      bookingId: String(booking._id), slotId: String(booking.slotId), userId,
      productName: booking.productName, response, respondedAt,
    });
    this.realtime.toUser(userId, 'property:offer-response', {
      bookingId: String(booking._id), response, respondedAt,
    });
    return this.get(id, userId);
  }

  async createTokenPaymentLink(id: string, userId: string) {
    const booking: any = await this.ownedBooking(id, userId);
    const isProperty = await this.isPropertySlot(booking.categoryId);
    if (!booking.discountVisible) throw new ConflictException('The final offer is not available yet');
    if (isProperty && booking.offerResponse !== 'ACCEPTED') {
      throw new ConflictException('Accept the final offer before paying the token');
    }
    if (booking.tokenPaidAt) return { alreadyPaid: true, booking: await this.get(id, userId) };
    const keyId = this.config.get<string>('RAZORPAY_KEY_ID');
    const keySecret = this.config.get<string>('RAZORPAY_KEY_SECRET');
    const webhookSecret = this.config.get<string>('RAZORPAY_WEBHOOK_SECRET');
    if (!keyId || !keySecret || !webhookSecret) {
      throw new ServiceUnavailableException('Online token payments are not configured');
    }
    const slot: any = await this.slots.findById(booking.slotId).select('productName tokenAmount').lean();
    const amount = Number(slot?.tokenAmount);
    if (!Number.isFinite(amount) || amount <= 0) {
      throw new ConflictException('The team has not set the token amount yet');
    }

    const existingReference = booking.tokenPaymentReference?.toString();
    if (existingReference?.startsWith('plink_')) {
      const prior = await this.razorpayRequest(`/payment_links/${encodeURIComponent(existingReference)}`, 'GET');
      if (prior.status === 'created' && prior.short_url) {
        return { url: prior.short_url, amount, currency: 'INR', paymentMode: 'RAZORPAY' };
      }
      if (prior.status === 'paid') return { processing: true, booking: await this.get(id, userId) };
      if (prior.status !== 'expired' && prior.status !== 'cancelled') {
        throw new ConflictException('A token payment is already being processed');
      }
    } else if (existingReference) {
      throw new ConflictException('A token payment is already being processed');
    }

    const lockFilter: any = {
      _id: booking._id,
      userId,
      discountVisible: true,
      ...(isProperty && { offerResponse: 'ACCEPTED' }),
      tokenPaidAt: { $exists: false },
      tokenPaymentReference: existingReference
        ? existingReference
        : { $in: [null, undefined] },
    };
    const lock = await this.bookings.updateOne(lockFilter, {
      $set: { tokenPaymentReference: 'PAYMENT_LINK_CREATING' },
    });
    if (!lock.modifiedCount) throw new ConflictException('A token payment is already being prepared');

    try {
      const referenceId = `${booking._id}-${Date.now().toString(36)}`;
      const link = await this.razorpayRequest('/payment_links', 'POST', {
        amount: Math.round(amount * 100),
        currency: 'INR',
        accept_partial: false,
        reference_id: referenceId,
        description: `Order token: ${slot?.productName ?? booking.productName}`,
        expire_by: Math.floor(Date.now() / 1000) + 24 * 60 * 60,
        notify: { sms: false, email: false },
        reminder_enable: false,
        notes: { booking_id: String(booking._id), user_id: userId },
      });
      if (!link.id || !link.short_url || link.amount !== Math.round(amount * 100)) {
        throw new ServiceUnavailableException('The payment provider returned an invalid payment link');
      }
      await this.bookings.updateOne(
        { _id: booking._id, tokenPaymentReference: 'PAYMENT_LINK_CREATING', tokenPaidAt: { $exists: false } },
        { $set: { tokenPaymentReference: link.id } },
      );
      return { url: link.short_url, amount, currency: 'INR', paymentMode: 'RAZORPAY' };
    } catch (error) {
      await this.bookings.updateOne(
        { _id: booking._id, tokenPaymentReference: 'PAYMENT_LINK_CREATING' },
        { $unset: { tokenPaymentReference: 1 } },
      );
      if (error instanceof ConflictException || error instanceof ServiceUnavailableException) throw error;
      throw new ServiceUnavailableException('Could not create a token payment link');
    }
  }

  async receiveRazorpayWebhook(rawBody: Buffer | undefined, signature: string | undefined) {
    const webhookSecret = this.config.get<string>('RAZORPAY_WEBHOOK_SECRET');
    if (!rawBody || !webhookSecret || !signature || !this.validWebhookSignature(rawBody, signature, webhookSecret)) {
      throw new BadRequestException('Invalid payment webhook signature');
    }
    const event = JSON.parse(rawBody.toString('utf8'));
    if (event.event !== 'payment_link.paid') return { received: true, ignored: true };
    const link = event.payload?.payment_link?.entity;
    const payment = event.payload?.payment?.entity;
    if (!link?.id || link.status !== 'paid' || !payment?.id || payment.status !== 'captured') {
      throw new BadRequestException('Payment is not captured');
    }
    const booking: any = await this.bookings.findOne({ tokenPaymentReference: link.id }).lean();
    if (!booking) throw new NotFoundException('Payment link does not match a booking');
    if (booking.tokenPaidAt) return { received: true, duplicate: true };
    const slot: any = await this.slots.findById(booking.slotId).lean();
    const expectedAmount = Math.round(Number(slot?.tokenAmount) * 100);
    if (
      !Number.isSafeInteger(expectedAmount) || expectedAmount <= 0 ||
      payment.amount !== expectedAmount || link.amount !== expectedAmount ||
      link.amount_paid !== expectedAmount || payment.currency !== 'INR' || link.currency !== 'INR'
    ) {
      throw new BadRequestException('Captured payment amount does not match the token amount');
    }
    const paidAt = new Date((payment.created_at ?? event.created_at ?? Math.floor(Date.now() / 1000)) * 1000);
    const update = await this.bookings.updateOne(
      { _id: booking._id, tokenPaymentReference: link.id, tokenPaidAt: { $exists: false } },
      { $set: {
        tokenPaidAt: paidAt,
        tokenReceiptNumber: payment.id,
        tokenPaymentMode: 'RAZORPAY',
        tokenPaymentMethod: this.paymentMethod(payment.method), fulfillmentStatus: 'CONFIRMED',
      } },
    );
    if (!update.modifiedCount) return { received: true, duplicate: true };
    await this.notifyAdminsTokenReceived(
      booking, slot, this.paymentMethod(payment.method), payment.id, paidAt, 'RAZORPAY',
    );
    return { received: true, bookingId: String(booking._id) };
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
    if (!slot) throw new ConflictException('The booking group is unavailable');
    const isProperty = await this.isPropertySlot(slot.categoryId);
    if (!booking.discountVisible) throw new ConflictException('The final discount must be revealed before paying the token');
    if (isProperty && booking.offerResponse !== 'ACCEPTED') throw new ConflictException('Accept the final offer before paying the token');
    if (!slot.tokenAmount || slot.tokenAmount <= 0) throw new ConflictException('The team has not set the token amount yet');
    if (booking.tokenPaidAt) return this.get(id, userId);
    const paidAt = new Date();
    const receipt = `DEMO-${String(booking._id).slice(-6).toUpperCase()}-${paidAt.getTime().toString().slice(-6)}`;
    const result = await this.bookings.updateOne({ _id: booking._id, ...(isProperty && { offerResponse: 'ACCEPTED' }), tokenPaidAt: { $exists: false }, tokenPaymentReference: { $in: [null, undefined] } }, { $set: { tokenPaidAt: paidAt, tokenPaymentReference: receipt, tokenReceiptNumber: receipt, tokenPaymentMode: 'SIMULATED', tokenPaymentMethod: paymentMethod, fulfillmentStatus: 'CONFIRMED' } });
    if (result.modifiedCount) await this.notifyAdminsTokenReceived(booking, slot, paymentMethod, receipt, paidAt, 'SIMULATED');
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
    const amount = Number(slot.tokenAmount ?? 0);
    const customerName = customer?.fullName ?? 'Customer';
    const slotName = slot.productName ?? booking.productName;
    const receivedAt = new Intl.DateTimeFormat('en-IN', { dateStyle: 'medium', timeStyle: 'short', timeZone: 'Asia/Kolkata' }).format(paidAt);
    const contact = [customer?.email, customer?.phone].filter(Boolean).join(' · ');
    const categoryName = category?.slug === 'property-buying' ? 'Properties' : category?.name ?? 'Category';
    const message = `${mode === 'SIMULATED' ? 'Demo token payment recorded' : 'Token payment received'}: ₹${amount} from ${customerName}${contact ? ` (${contact})` : ''} for ${slotName} · ${categoryName}, ${slot.city ?? 'location not set'}. Method: ${paymentMethod}. Receipt: ${receipt}. Received: ${receivedAt}.`;
    const dedupeKey = `token-payment-received:${booking._id}`;
    if (admins.length) await this.notifications.bulkWrite(admins.map((admin: any) => ({ updateOne: {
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
    const userNotification = await this.persistNotification({
      userId: booking.userId,
      title: mode === 'SIMULATED' ? 'Demo token payment recorded' : 'Token payment received',
      message: `Your token payment of ₹${amount} for ${slotName} was verified. Receipt: ${receipt}.`,
      type: 'TOKEN_PAYMENT_RECEIVED',
      data: { bookingId: String(booking._id), slotId: String(slot._id), amount, paymentMethod, paymentMode: mode, receiptNumber: receipt, paymentAt: paidAt },
      dedupeKey: `token-payment-received-user:${booking._id}`,
    });
    if (userNotification) this.realtime.notification(String(booking.userId), userNotification);
    const update = {
      kind: 'TOKEN_PAYMENT_RECEIVED', bookingId: String(booking._id), slotId: String(slot._id),
      userId: String(booking.userId), amount, paymentMethod, paymentMode: mode,
      receiptNumber: receipt, paidAt,
    };
    this.realtime.toUser(String(booking.userId), 'token-payment:updated', update);
    this.realtime.toAdmins('token-payment:updated', update);
  }

  private async notifyAdminsForBooking(booking: any, title: string, message: string, type: string, extra: Record<string, unknown>) {
    const admins = await this.users.find({ roles: { $in: ['ADMIN', 'SUPER_ADMIN'] }, status: 'ACTIVE' }).select('_id').lean();
    if (!admins.length) return;
    const dedupeKey = `property-offer-response:${booking._id}`;
    await this.notifications.bulkWrite(admins.map((admin: any) => ({ updateOne: {
      filter: { dedupeKey: `${dedupeKey}:${admin._id}` },
      update: { $setOnInsert: {
        userId: admin._id, title, message, type,
        data: { bookingId: String(booking._id), slotId: String(booking.slotId), userId: String(booking.userId), ...extra },
        dedupeKey: `${dedupeKey}:${admin._id}`,
      } }, upsert: true,
    } })), { ordered: false });
  }

  private async persistNotification(notification: Record<string, any>) {
    const result = await this.notifications.updateOne(
      { dedupeKey: notification.dedupeKey },
      { $setOnInsert: notification },
      { upsert: true },
    );
    if (!result.upsertedCount) return null;
    return this.notifications.findOne({ dedupeKey: notification.dedupeKey }).lean();
  }

  private async razorpayRequest(path: string, method: 'GET' | 'POST', body?: Record<string, unknown>) {
    const keyId = this.config.get<string>('RAZORPAY_KEY_ID');
    const keySecret = this.config.get<string>('RAZORPAY_KEY_SECRET');
    if (!keyId || !keySecret) throw new ServiceUnavailableException('Online token payments are not configured');
    const response = await fetch(`https://api.razorpay.com/v1${path}`, {
      method,
      headers: {
        Authorization: `Basic ${Buffer.from(`${keyId}:${keySecret}`).toString('base64')}`,
        ...(body && { 'Content-Type': 'application/json' }),
      },
      ...(body && { body: JSON.stringify(body) }),
      signal: AbortSignal.timeout(15_000),
    });
    const result: any = await response.json().catch(() => ({}));
    if (!response.ok) throw new ServiceUnavailableException('The payment provider could not process this request');
    return result;
  }

  private validWebhookSignature(rawBody: Buffer, signature: string, secret: string) {
    if (!/^[a-f0-9]{64}$/i.test(signature)) return false;
    const expected = createHmac('sha256', secret).update(rawBody).digest();
    const supplied = Buffer.from(signature, 'hex');
    return supplied.length === expected.length && timingSafeEqual(supplied, expected);
  }

  private paymentMethod(value: unknown): 'UPI' | 'CARD' | 'BANK_TRANSFER' {
    switch (String(value ?? '').toLowerCase()) {
      case 'upi': return 'UPI';
      case 'card': return 'CARD';
      default: return 'BANK_TRANSFER';
    }
  }
}

function demoTokenPaymentsEnabled() {
  // Token collection is intentionally simulated until a real payment rollout.
  return true;
}
