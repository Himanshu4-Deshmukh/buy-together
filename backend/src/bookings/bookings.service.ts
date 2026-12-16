import { BadRequestException, ConflictException, ForbiddenException, Injectable, NotFoundException, Optional, ServiceUnavailableException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectModel } from '@nestjs/mongoose';
import { createHmac, timingSafeEqual } from 'crypto';
import { Model } from 'mongoose';
import { Booking, Category, Notification, Slot, TokenReceiptCounter, User } from '../database/schemas/marketplace.schemas';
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
    @Optional() @InjectModel(TokenReceiptCounter.name) private readonly receiptCounters?: Model<TokenReceiptCounter>,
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

  async createTokenPaymentOrder(id: string, userId: string) {
    const booking: any = await this.ownedBooking(id, userId);
    await this.assertAutomobileTokenStep(booking);
    if (booking.tokenPaidAt) {
      return { alreadyPaid: true, booking: await this.get(id, userId) };
    }
    const amount = Number(booking.tokenAmount);
    const amountInPaise = Math.round(amount * 100);
    if (!Number.isFinite(amount) || !Number.isSafeInteger(amountInPaise) || amountInPaise <= 0) {
      throw new ConflictException('The team has not set the token amount yet');
    }
    const keyId = this.config.get<string>('RAZORPAY_KEY_ID');
    if (!keyId || !this.config.get<string>('RAZORPAY_KEY_SECRET')) {
      throw new ServiceUnavailableException('Online token payments are not configured');
    }
    if (booking.tokenPaymentOrderId && booking.tokenPaymentOrderId !== 'TOKEN_ORDER_CREATING') {
      const order = await this.razorpayRequest(`/orders/${encodeURIComponent(booking.tokenPaymentOrderId)}`, 'GET');
      if (order.amount !== amountInPaise || order.currency !== 'INR') {
        throw new ConflictException('The token amount changed. Contact the showroom team.');
      }
      if (order.status === 'paid') return { processing: true, orderId: order.id };
      return { keyId, orderId: order.id, amount, amountInPaise, currency: 'INR' };
    }
    if (booking.tokenPaymentOrderId === 'TOKEN_ORDER_CREATING') {
      throw new ConflictException('A token payment order is already being prepared');
    }

    const reservation = await this.bookings.updateOne(
      {
        _id: booking._id,
        userId,
        vehicleBookingStep: 2,
        tokenAmount: booking.tokenAmount ?? null,
        tokenPaidAt: { $in: [null, undefined] },
        tokenPaymentOrderId: { $in: [null, undefined] },
      },
      { $set: { tokenPaymentOrderId: 'TOKEN_ORDER_CREATING' } },
    );
    if (!reservation.modifiedCount) {
      throw new ConflictException('The token payment step changed. Refresh and try again.');
    }
    try {
      const order = await this.razorpayRequest('/orders', 'POST', {
        amount: amountInPaise,
        currency: 'INR',
        receipt: `token-${booking._id}-${Date.now().toString(36)}`,
        notes: { booking_id: String(booking._id), user_id: userId },
      });
      if (!order.id || order.amount !== amountInPaise || order.currency !== 'INR') {
        throw new ServiceUnavailableException('The payment provider returned an invalid order');
      }
      const saved = await this.bookings.updateOne(
        { _id: booking._id, tokenPaymentOrderId: 'TOKEN_ORDER_CREATING', vehicleBookingStep: 2 },
        { $set: { tokenPaymentOrderId: order.id } },
      );
      if (!saved.modifiedCount) throw new ConflictException('The token payment step changed. Refresh and try again.');
      return { keyId, orderId: order.id, amount, amountInPaise, currency: 'INR' };
    } catch (error) {
      await this.bookings.updateOne(
        { _id: booking._id, tokenPaymentOrderId: 'TOKEN_ORDER_CREATING' },
        { $unset: { tokenPaymentOrderId: 1 } },
      );
      if (error instanceof ConflictException || error instanceof ServiceUnavailableException) throw error;
      throw new ServiceUnavailableException('Could not create a token payment order');
    }
  }

  async recoverTokenAmountFromOrder(id: string, expectedAmount?: number) {
    const booking: any = await this.bookings.findById(id).lean();
    if (!booking) throw new NotFoundException('Booking not found');
    if (booking.tokenPaymentOrderId === 'TOKEN_ORDER_CREATING') {
      throw new ConflictException('The payment order is still being prepared');
    }
    const category: any = await this.categories.findById(booking.categoryId).select('slug').lean();
    if (category?.slug !== 'automobile') {
      throw new ConflictException('Token amount recovery is only available for Automobile bookings');
    }

    let amount = booking.tokenPaymentAmount == null
      ? null
      : Number(booking.tokenPaymentAmount);
    if (booking.tokenPaymentOrderId && booking.tokenPaymentOrderId !== 'TOKEN_ORDER_CREATING') {
      const order = await this.razorpayRequest(
        `/orders/${encodeURIComponent(booking.tokenPaymentOrderId)}`,
        'GET',
      );
      if (
        order.id !== booking.tokenPaymentOrderId ||
        order.currency !== 'INR' ||
        !Number.isSafeInteger(order.amount) ||
        order.amount <= 0
      ) {
        throw new ConflictException('The payment order does not contain a valid INR amount');
      }
      const orderAmount = order.amount / 100;
      if (amount != null && amount !== orderAmount) {
        throw new ConflictException('The recorded payment amount does not match the payment order');
      }
      amount = orderAmount;
    }
    if (amount == null && booking.tokenPaymentId) {
      const payment = await this.razorpayRequest(
        `/payments/${encodeURIComponent(booking.tokenPaymentId)}`,
        'GET',
      );
      if (
        payment.id !== booking.tokenPaymentId ||
        payment.status !== 'captured' ||
        payment.currency !== 'INR' ||
        !Number.isSafeInteger(payment.amount) ||
        payment.amount <= 0 ||
        (booking.tokenPaymentOrderId && payment.order_id !== booking.tokenPaymentOrderId) ||
        !['upi', 'card', 'netbanking'].includes(String(payment.method ?? '').toLowerCase())
      ) {
        throw new ConflictException('The recorded payment does not contain a valid token amount');
      }
      amount = payment.amount / 100;
    }
    if (amount == null || !Number.isFinite(amount) || amount <= 0) {
      throw new ConflictException('No payment order or recorded payment amount is available to recover');
    }
    if (expectedAmount !== undefined) {
      const expectedAmountInPaise = Math.round(expectedAmount * 100);
      if (
        !Number.isSafeInteger(expectedAmountInPaise) ||
        expectedAmountInPaise <= 0 ||
        expectedAmountInPaise !== Math.round(amount * 100)
      ) {
        throw new ConflictException(`The existing payment amount is ₹${amount.toFixed(2)} and cannot be changed`);
      }
    }
    if (booking.tokenAmount != null && Number(booking.tokenAmount) !== amount) {
      throw new ConflictException('The saved token amount does not match the payment amount');
    }

    const saved = await this.bookings.updateOne(
      {
        _id: booking._id,
        tokenAmount: { $in: [null, undefined] },
        tokenPaymentOrderId: booking.tokenPaymentOrderId ?? { $in: [null, undefined] },
      },
      { $set: { tokenAmount: amount } },
    );
    if (!saved.modifiedCount) {
      const current: any = await this.bookings.findById(booking._id).lean();
      if (Number(current?.tokenAmount) !== amount) {
        throw new ConflictException('The booking changed while recovering the token amount');
      }
    }
    return { tokenAmount: amount };
  }

  async verifyTokenPayment(id: string, userId: string, payload: {
    razorpay_order_id: string;
    razorpay_payment_id: string;
    razorpay_signature: string;
  }) {
    const booking: any = await this.ownedBooking(id, userId);
    await this.assertAutomobileTokenStep(booking, booking.tokenPaidAt != null);
    if (booking.tokenPaidAt) {
      if (booking.tokenPaymentId === payload.razorpay_payment_id) return this.getTokenReceipt(id, userId);
      throw new ConflictException('A different token payment has already been recorded');
    }
    const secret = this.config.get<string>('RAZORPAY_KEY_SECRET');
    if (!secret || !this.validTokenPaymentSignature(
      payload.razorpay_order_id,
      payload.razorpay_payment_id,
      payload.razorpay_signature,
      secret,
    )) {
      throw new BadRequestException('Invalid payment signature');
    }
    if (!booking.tokenPaymentOrderId || booking.tokenPaymentOrderId !== payload.razorpay_order_id) {
      throw new ConflictException('The payment order does not match this booking');
    }
    const payment = await this.razorpayRequest(
      `/payments/${encodeURIComponent(payload.razorpay_payment_id)}`,
      'GET',
    );
    this.assertCapturedTokenPayment(booking, payment, payload.razorpay_order_id);
    return this.recordCapturedTokenPayment(booking, payment);
  }

  async getTokenReceipt(id: string, userId: string) {
    const booking: any = await this.ownedBooking(id, userId);
    if (!booking.tokenPaidAt || !booking.tokenReceiptNumber) {
      throw new NotFoundException('Token receipt not found');
    }
    return {
      bookingId: String(booking._id),
      receiptNumber: booking.tokenReceiptNumber,
      amount: booking.tokenPaymentAmount ?? booking.tokenAmount,
      currency: 'INR',
      productName: booking.productName,
      paymentMethod: booking.tokenPaymentMethod,
      transactionId: booking.tokenPaymentId ?? booking.tokenPaymentReference,
      paidAt: booking.tokenPaidAt,
    };
  }

  async getTokenReceiptPdf(id: string, userId: string) {
    const receipt = await this.getTokenReceipt(id, userId);
    const lines = [
      'BUY TOGETHER - TOKEN PAYMENT RECEIPT',
      `Receipt: ${receipt.receiptNumber}`,
      `Vehicle: ${receipt.productName}`,
      `Amount: INR ${Number(receipt.amount).toFixed(2)}`,
      `Method: ${receipt.paymentMethod}`,
      `Transaction ID: ${receipt.transactionId}`,
      `Paid at: ${new Date(receipt.paidAt).toISOString()}`,
      'Status: PAID',
    ];
    return createReceiptPdf(lines);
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
    const currentStep = Number(booking.vehicleBookingStep ?? 0);
    if (currentStep !== 1) {
      throw new ConflictException(
        `Documents can only be submitted during the Documents Submission step (current step: ${currentStep})`,
      );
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
    const submittedAt = new Date();
    const nextStep = 2;
    const completedAt = [...(booking.vehicleBookingCompletedAt ?? [])];
    for (let index = 0; index < nextStep; index += 1) {
      if (!completedAt[index]) completedAt[index] = submittedAt;
    }

    try {
      const saved = await this.bookings.updateOne(
        {
          _id: booking._id,
          userId,
          vehicleBookingStep: 1,
        },
        {
          $set: {
            vehicleBookingDocuments: documents,
            vehicleBookingIncomeType: incomeType,
            vehicleBookingDocumentsSubmittedAt: submittedAt,
            vehicleBookingStep: nextStep,
            vehicleBookingCompletedAt: completedAt,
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
    const progressUpdate = {
      bookingId: String(booking._id),
      vehicleBookingStep: nextStep,
      vehicleBookingCompletedAt: completedAt,
    };
    this.realtime.toUser(userId, 'vehicle-booking:progress-updated', progressUpdate);
    this.realtime.toAdmins('vehicle-booking:progress-updated', progressUpdate);

    return {
      submitted: true,
      vehicleBookingStep: nextStep,
      documents: documents.map(({ type, fileName, uploadedAt }) => ({ type, fileName, uploadedAt })),
    };
  }

  async uploadVehicleAgreement(id: string, userId: string, file?: Express.Multer.File) {
    const booking: any = await this.bookings.findById(id).lean();
    if (!booking) throw new NotFoundException('Booking not found');
    if (String(booking.userId) !== userId) throw new ForbiddenException();
    const category: any = await this.categories.findById(booking.categoryId).select('slug').lean();
    if (category?.slug !== 'automobile') throw new ConflictException('Vehicle paperwork is only available for Automobile bookings');
    if (Number(booking.vehicleBookingStep ?? 0) !== 5) {
      if (booking.agreementSigned) return this.get(id, userId);
      throw new ConflictException('Paperwork upload is only available during the Paperwork & Documentation step');
    }
    if (!booking.tokenPaidAt || !booking.finalPaymentReceivedAt) {
      throw new ConflictException('The token and down payment must be complete before paperwork');
    }
    if (!file?.buffer?.length) throw new BadRequestException('Upload your signed purchase agreement');
    if (!this.cloudinary) throw new ServiceUnavailableException('Document uploads are not configured');
    const uploaded = await this.cloudinary.uploadDocument(file, `automobile-bookings/${booking._id}/agreement`);
    const completedAt = [...(booking.vehicleBookingCompletedAt ?? [])];
    completedAt[5] ??= new Date();
    const saved = await this.bookings.updateOne(
      { _id: booking._id, userId, vehicleBookingStep: 5 },
      { $set: {
        agreementDocumentPublicId: uploaded.public_id,
        agreementSigned: true,
        vehicleBookingStep: 6,
        vehicleBookingCompletedAt: completedAt,
      } },
    );
    if (!saved.modifiedCount) {
      await this.cloudinary.deleteDocument(uploaded.public_id).catch(() => undefined);
      throw new ConflictException('The paperwork step changed. Refresh and try again.');
    }
    const progress = { bookingId: String(booking._id), vehicleBookingStep: 6, vehicleBookingCompletedAt: completedAt };
    this.realtime.toUser(userId, 'vehicle-booking:progress-updated', progress);
    this.realtime.toAdmins('vehicle-booking:progress-updated', progress);
    return this.get(id, userId);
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

  async receiveTokenPaymentWebhook(rawBody: Buffer | undefined, signature: string | undefined) {
    const webhookSecret = this.config.get<string>('RAZORPAY_WEBHOOK_SECRET');
    if (!rawBody || !webhookSecret || !signature || !this.validWebhookSignature(rawBody, signature, webhookSecret)) {
      throw new BadRequestException('Invalid payment webhook signature');
    }
    let event: any;
    try {
      event = JSON.parse(rawBody.toString('utf8'));
    } catch {
      throw new BadRequestException('Invalid payment webhook payload');
    }
    if (event.event !== 'payment.captured') return { received: true, ignored: true };
    const payment = event.payload?.payment?.entity;
    if (!payment?.id || !payment.order_id || payment.status !== 'captured') {
      throw new BadRequestException('Payment is not captured');
    }
    const booking: any = await this.bookings.findOne({ tokenPaymentOrderId: payment.order_id }).lean();
    if (!booking) throw new NotFoundException('Payment order does not match a booking');
    if (booking.tokenPaidAt && booking.tokenPaymentId === payment.id) {
      return { received: true, duplicate: true };
    }
    await this.assertAutomobileTokenStep(booking);
    this.assertCapturedTokenPayment(booking, payment, payment.order_id);
    const receipt = await this.recordCapturedTokenPayment(booking, payment);
    return { received: true, bookingId: String(booking._id), receiptNumber: receipt.receiptNumber };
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

  async scheduleShowroomVisit(id: string, userId: string, visitAtValue: string) {
    const booking: any = await this.ownedBooking(id, userId);
    const category: any = await this.categories.findById(booking.categoryId).select('slug').lean();
    if (category?.slug !== 'automobile') {
      throw new ConflictException('Showroom visits are only available for Automobile bookings');
    }
    if (Number(booking.vehicleBookingStep ?? 0) !== 3) {
      throw new ConflictException('A showroom visit can only be scheduled during the Showroom Visit step');
    }
    const visitAt = new Date(visitAtValue);
    if (!Number.isFinite(visitAt.getTime()) || visitAt.getTime() <= Date.now()) {
      throw new BadRequestException('Choose a future date and time for your showroom visit');
    }
    await this.bookings.updateOne(
      { _id: booking._id, userId, vehicleBookingStep: 3 },
      { $set: { showroomVisitAt: visitAt } },
    );
    return this.get(id, userId);
  }

  async createDownPaymentOrder(id: string, userId: string, requestedAmount: number) {
    const booking: any = await this.ownedBooking(id, userId);
    if (booking.finalPaymentReceivedAt) {
      return { alreadyPaid: true, receipt: await this.getDownPaymentReceipt(id, userId) };
    }
    await this.assertDownPaymentStep(booking);
    const amount = Number(requestedAmount);
    if (!Number.isFinite(amount) || amount <= 0 || Math.round(amount * 100) !== amount * 100) {
      throw new BadRequestException('Enter a down payment amount greater than zero with up to two decimal places');
    }
    const balance = this.downPaymentBalance(booking);
    if (balance != null && amount - balance > 0.001) {
      throw new BadRequestException(`The amount cannot exceed the remaining balance of ₹${balance.toFixed(2)}`);
    }
    const amountInPaise = Math.round(amount * 100);
    if (!Number.isSafeInteger(amountInPaise) || amountInPaise <= 0) {
      throw new ConflictException('The showroom team has not set a valid down payment amount');
    }
    const keyId = this.config.get<string>('RAZORPAY_KEY_ID');
    if (!keyId || !this.config.get<string>('RAZORPAY_KEY_SECRET')) {
      throw new ServiceUnavailableException('Online down payments are not configured');
    }
    if (booking.finalPaymentOrderId && booking.finalPaymentOrderId !== 'DOWN_PAYMENT_ORDER_CREATING') {
      if (Math.round(amount * 100) !== Math.round(Number(booking.finalPaymentOrderAmount) * 100)) {
        throw new ConflictException(`A payment attempt for ₹${Number(booking.finalPaymentOrderAmount).toFixed(2)} is already open. Finish it or retry that amount.`);
      }
      const order = await this.razorpayRequest(`/orders/${encodeURIComponent(booking.finalPaymentOrderId)}`, 'GET');
      if (order.amount !== Math.round(Number(booking.finalPaymentOrderAmount) * 100) || order.currency !== 'INR') {
        throw new ConflictException('The down payment amount changed. Contact the showroom team.');
      }
      if (order.status === 'paid') {
        const recovered = await this.recoverDownPaymentFromOrder(booking, order.id);
        if (recovered) return { alreadyPaid: true, receipt: recovered };
        return { processing: true, orderId: order.id };
      }
      return { keyId, orderId: order.id, amount: booking.finalPaymentOrderAmount, amountInPaise: order.amount, currency: 'INR' };
    }
    if (booking.finalPaymentOrderId === 'DOWN_PAYMENT_ORDER_CREATING') {
      throw new ConflictException('A down payment order is already being prepared');
    }
    const reserved = await this.bookings.updateOne(
      { _id: booking._id, userId, vehicleBookingStep: 4, finalPaymentReceivedAt: { $in: [null, undefined] }, finalPaymentOrderId: { $in: [null, undefined] } },
      { $set: { finalPaymentOrderId: 'DOWN_PAYMENT_ORDER_CREATING', finalPaymentOrderAmount: amount } },
    );
    if (!reserved.modifiedCount) throw new ConflictException('The down payment step changed. Refresh and try again.');
    try {
      const order = await this.razorpayRequest('/orders', 'POST', {
        amount: amountInPaise,
        currency: 'INR',
        receipt: `down-${booking._id}-${Date.now().toString(36)}`,
        notes: { booking_id: String(booking._id), user_id: userId, payment_type: 'DOWN_PAYMENT' },
      });
      if (!order.id || order.amount !== amountInPaise || order.currency !== 'INR') {
        throw new ServiceUnavailableException('The payment provider returned an invalid order');
      }
      const saved = await this.bookings.updateOne(
        { _id: booking._id, finalPaymentOrderId: 'DOWN_PAYMENT_ORDER_CREATING', vehicleBookingStep: 4 },
        { $set: { finalPaymentOrderId: order.id, finalPaymentOrderAmount: amount } },
      );
      if (!saved.modifiedCount) throw new ConflictException('The down payment step changed. Refresh and try again.');
      return { keyId, orderId: order.id, amount, amountInPaise, currency: 'INR' };
    } catch (error) {
      await this.bookings.updateOne(
        { _id: booking._id, finalPaymentOrderId: 'DOWN_PAYMENT_ORDER_CREATING' },
        { $unset: { finalPaymentOrderId: 1, finalPaymentOrderAmount: 1 } },
      );
      if (error instanceof ConflictException || error instanceof ServiceUnavailableException) throw error;
      throw new ServiceUnavailableException('Could not create a down payment order');
    }
  }

  async verifyDownPayment(id: string, userId: string, payload: {
    razorpay_order_id: string;
    razorpay_payment_id: string;
    razorpay_signature: string;
  }) {
    const booking: any = await this.ownedBooking(id, userId);
    const priorPayment = (booking.downPaymentTransactions ?? []).find((item: any) =>
      item.paymentId === payload.razorpay_payment_id && item.orderId === payload.razorpay_order_id,
    );
    if (priorPayment) return this.getDownPaymentReceipt(id, userId, payload.razorpay_payment_id);
    await this.assertDownPaymentStep(booking, booking.finalPaymentReceivedAt != null);
    if (booking.finalPaymentReceivedAt) {
      if (booking.finalPaymentId === payload.razorpay_payment_id) return this.getDownPaymentReceipt(id, userId);
      throw new ConflictException('A different down payment has already been recorded');
    }
    const secret = this.config.get<string>('RAZORPAY_KEY_SECRET');
    if (!secret || !this.validTokenPaymentSignature(payload.razorpay_order_id, payload.razorpay_payment_id, payload.razorpay_signature, secret)) {
      throw new BadRequestException('Invalid payment signature');
    }
    if (!booking.finalPaymentOrderId || booking.finalPaymentOrderId !== payload.razorpay_order_id) {
      throw new ConflictException('The payment order does not match this booking');
    }
    const payment = await this.razorpayRequest(`/payments/${encodeURIComponent(payload.razorpay_payment_id)}`, 'GET');
    const amountInPaise = Math.round(Number(booking.finalPaymentOrderAmount) * 100);
    if (payment.status !== 'captured' || payment.order_id !== payload.razorpay_order_id || payment.amount !== amountInPaise || payment.currency !== 'INR' || !['upi', 'card', 'netbanking'].includes(String(payment.method ?? '').toLowerCase())) {
      throw new BadRequestException('Captured payment does not match the down payment amount or allowed payment methods');
    }
    return this.recordCapturedDownPayment(booking, payment);
  }

  async recordCashDownPayment(id: string, userId: string, requestedAmount: number) {
    const booking: any = await this.ownedBooking(id, userId);
    if (booking.finalPaymentReceivedAt) {
      return this.getDownPaymentReceipt(id, userId);
    }
    await this.assertDownPaymentStep(booking);
    const amount = Number(requestedAmount);
    if (!Number.isFinite(amount) || amount <= 0 || Math.round(amount * 100) !== amount * 100) {
      throw new BadRequestException('Enter a down payment amount greater than zero with up to two decimal places');
    }
    const balance = this.downPaymentBalance(booking);
    if (balance != null && amount - balance > 0.001) {
      throw new BadRequestException(`The amount cannot exceed the remaining balance of ₹${balance.toFixed(2)}`);
    }
    const paymentId = `CASH-${String(booking._id).slice(-8).toUpperCase()}-${Date.now().toString(36).toUpperCase()}`;
    const reserved = await this.bookings.updateOne(
      { _id: booking._id, userId, vehicleBookingStep: 4, finalPaymentReceivedAt: { $in: [null, undefined] }, finalPaymentOrderId: { $in: [null, undefined] } },
      { $set: { finalPaymentOrderId: paymentId, finalPaymentOrderAmount: amount } },
    );
    if (!reserved.modifiedCount) throw new ConflictException('A payment attempt is already in progress. Refresh and try again.');
    try {
      return await this.recordCapturedDownPayment(
        { ...booking, finalPaymentOrderId: paymentId, finalPaymentOrderAmount: amount },
        { id: paymentId, order_id: paymentId, amount: Math.round(amount * 100), method: 'cash', created_at: Math.floor(Date.now() / 1000) },
      );
    } catch (error) {
      await this.bookings.updateOne(
        { _id: booking._id, finalPaymentOrderId: paymentId },
        { $unset: { finalPaymentOrderId: 1, finalPaymentOrderAmount: 1 } },
      );
      throw error;
    }
  }

  async getDownPaymentReceipt(id: string, userId: string, paymentId?: string) {
    const booking: any = await this.ownedBooking(id, userId);
    const transactions = booking.downPaymentTransactions ?? [];
    const transaction = paymentId
      ? transactions.find((item: any) => item.paymentId === paymentId)
      : transactions[transactions.length - 1];
    if ((paymentId && !transaction) || (!paymentId && !transaction && (!booking.finalPaymentReceivedAt || !booking.finalPaymentReceiptNumber))) {
      throw new NotFoundException('Down payment receipt not found');
    }
    const balanceRemaining = this.downPaymentBalance(booking);
    return {
      bookingId: String(booking._id),
      receiptNumber: transaction?.receiptNumber ?? booking.finalPaymentReceiptNumber,
      amount: transaction?.amount ?? booking.finalPaymentAmount,
      currency: 'INR',
      productName: booking.productName,
      paymentMethod: transaction?.paymentMethod ?? booking.finalPaymentMethod,
      transactionId: transaction?.paymentId ?? booking.finalPaymentId ?? booking.finalPaymentReference,
      paidAt: transaction?.paidAt ?? booking.finalPaymentReceivedAt,
      paidTotal: Number(booking.finalPaymentAmount ?? 0),
      balanceRemaining,
      stepComplete: Number(booking.vehicleBookingStep ?? 0) > 4,
    };
  }

  async getDownPaymentReceiptPdf(id: string, userId: string, paymentId?: string) {
    const receipt = await this.getDownPaymentReceipt(id, userId, paymentId);
    const lines = [
      'BUY TOGETHER - DOWN PAYMENT RECEIPT',
      `Receipt: ${receipt.receiptNumber}`,
      `Vehicle: ${receipt.productName}`,
      `Amount: INR ${Number(receipt.amount).toFixed(2)}`,
      `Method: ${receipt.paymentMethod}`,
      `Transaction ID: ${receipt.transactionId}`,
      `Paid at: ${new Date(receipt.paidAt).toISOString()}`,
      'Status: PAID',
    ];
    return createReceiptPdf(lines);
  }

  private async assertDownPaymentStep(booking: any, allowPaid = false) {
    const category: any = await this.categories.findById(booking.categoryId).select('slug').lean();
    if (category?.slug !== 'automobile') throw new ConflictException('Down payments are only available for Automobile bookings');
    if (allowPaid && booking.finalPaymentReceivedAt) return;
    if (Number(booking.vehicleBookingStep ?? 0) !== 4) {
      throw new ConflictException('Down payment checkout is only available during the Down Payment step');
    }
    if (!booking.tokenPaidAt) throw new ConflictException('The token payment must be received before the down payment');
  }

  private downPaymentBalance(booking: any): number | null {
    const total = Number(booking.finalPrice);
    const token = Number(booking.tokenPaymentAmount ?? booking.tokenAmount);
    if (!Number.isFinite(total) || total <= 0 || !Number.isFinite(token) || token < 0) return null;
    const alreadyPaid = Number(booking.finalPaymentAmount ?? 0);
    return Math.max(0, Math.round((total - token - alreadyPaid) * 100) / 100);
  }

  private async recordCapturedDownPayment(booking: any, payment: any) {
    if (Number(booking.vehicleBookingStep ?? 0) !== 4) {
      throw new ConflictException('Down payment checkout is only available during the Down Payment step');
    }
    const paidAt = new Date(Number(payment.created_at ?? Math.floor(Date.now() / 1000)) * 1000);
    const receiptNumber = await this.nextReceiptNumber('DPN', paidAt.getFullYear());
    const completedAt = [...(booking.vehicleBookingCompletedAt ?? [])];
    const amount = Number(payment.amount) / 100;
    const alreadyPaid = Number(booking.finalPaymentAmount ?? 0);
    const balanceBefore = this.downPaymentBalance(booking);
    const balanceAfter = balanceBefore == null ? null : Math.max(0, Math.round((balanceBefore - amount) * 100) / 100);
    const completesStep = true;
    completedAt[4] ??= paidAt;
    const paymentMethod = String(payment.method).toLowerCase() === 'cash'
      ? 'CASH'
      : this.allowedTokenPaymentMethod(payment.method);
    const saved = await this.bookings.updateOne(
      { _id: booking._id, finalPaymentOrderId: payment.order_id, vehicleBookingStep: 4, finalPaymentReceivedAt: { $in: [null, undefined] } },
      { $set: {
        finalPaymentReportedAt: paidAt,
        finalPaymentReference: payment.id,
        finalPaymentId: payment.id,
        finalPaymentAmount: Math.round((alreadyPaid + amount) * 100) / 100,
        finalPaymentReceiptNumber: receiptNumber,
        finalPaymentMethod: paymentMethod,
        finalPaymentReceivedAt: paidAt,
        vehicleBookingStep: 5,
        vehicleBookingCompletedAt: completedAt,
      },
      $push: { downPaymentTransactions: { amount, orderId: payment.order_id, paymentId: payment.id, receiptNumber, paymentMethod, paidAt } },
      $unset: { finalPaymentOrderId: 1, finalPaymentOrderAmount: 1 },
    },
    );
    if (!saved.modifiedCount) {
      throw new ConflictException('The down payment could not be applied to this booking');
    }
    const nextStep = completesStep ? 5 : 4;
    const progress = { bookingId: String(booking._id), vehicleBookingStep: nextStep, vehicleBookingCompletedAt: completedAt };
    this.realtime.toUser(String(booking.userId), 'vehicle-booking:progress-updated', progress);
    this.realtime.toAdmins('vehicle-booking:progress-updated', progress);
    return {
      bookingId: String(booking._id), receiptNumber, amount, currency: 'INR',
      productName: booking.productName, paymentMethod, transactionId: payment.id, paidAt,
      paidTotal: alreadyPaid + amount, balanceRemaining: balanceAfter, stepComplete: completesStep,
    };
  }

  private async recoverDownPaymentFromOrder(booking: any, orderId: string) {
    const response: any = await this.razorpayRequest(`/orders/${encodeURIComponent(orderId)}/payments`, 'GET');
    const payment = response.items?.find((item: any) => item.order_id === orderId && item.status === 'captured');
    if (!payment) return null;
    const expectedAmount = Math.round(Number(booking.finalPaymentOrderAmount) * 100);
    if (payment.currency !== 'INR' || payment.amount !== expectedAmount || !['upi', 'card', 'netbanking'].includes(String(payment.method ?? '').toLowerCase())) {
      throw new BadRequestException('Captured payment does not match the down payment amount or allowed payment methods');
    }
    return this.recordCapturedDownPayment(booking, payment);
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

  private async assertAutomobileTokenStep(booking: any, allowPaid = false) {
    const category: any = await this.categories.findById(booking.categoryId).select('slug').lean();
    if (category?.slug !== 'automobile') {
      throw new ConflictException('Token checkout is only available for Automobile bookings');
    }
    if (booking.tokenPaidAt && allowPaid) return;
    if (Number(booking.vehicleBookingStep ?? 0) !== 2) {
      throw new ConflictException('Token checkout is only available during the Token Payment step');
    }
  }

  private assertCapturedTokenPayment(booking: any, payment: any, orderId: string) {
    const amountInPaise = Math.round(Number(booking.tokenAmount) * 100);
    if (
      payment.status !== 'captured' ||
      payment.order_id !== orderId ||
      !Number.isSafeInteger(amountInPaise) ||
      amountInPaise <= 0 ||
      payment.amount !== amountInPaise ||
      payment.currency !== 'INR' ||
      !['upi', 'card', 'netbanking'].includes(String(payment.method ?? '').toLowerCase())
    ) {
      throw new BadRequestException('Captured payment does not match the token amount or allowed payment methods');
    }
  }

  private async recordCapturedTokenPayment(booking: any, payment: any) {
    if (booking.tokenPaidAt) {
      if (booking.tokenPaymentId === payment.id) {
        return {
          receiptNumber: booking.tokenReceiptNumber,
          amount: booking.tokenPaymentAmount ?? booking.tokenAmount,
        };
      }
      throw new ConflictException('A different token payment has already been recorded');
    }
    if (Number(booking.vehicleBookingStep ?? 0) !== 2) {
      throw new ConflictException('Token checkout is only available during the Token Payment step');
    }
    const paidAt = new Date(Number(payment.created_at ?? Math.floor(Date.now() / 1000)) * 1000);
    const receiptNumber = await this.nextReceiptNumber('TKN', paidAt.getFullYear());
    const completedAt = [...(booking.vehicleBookingCompletedAt ?? [])];
    completedAt[2] ??= paidAt;
    const paymentMethod = this.allowedTokenPaymentMethod(payment.method);
    const amount = Number(booking.tokenAmount);
    const saved = await this.bookings.updateOne(
      {
        _id: booking._id,
        tokenPaymentOrderId: payment.order_id,
        vehicleBookingStep: 2,
        tokenPaidAt: { $in: [null, undefined] },
      },
      {
        $set: {
          tokenPaidAt: paidAt,
          tokenPaymentId: payment.id,
          tokenPaymentAmount: amount,
          tokenPaymentReference: payment.id,
          tokenReceiptNumber: receiptNumber,
          tokenPaymentMode: 'RAZORPAY',
          tokenPaymentMethod: paymentMethod,
          vehicleBookingStep: 3,
          vehicleBookingCompletedAt: completedAt,
        },
      },
    );
    if (!saved.modifiedCount) {
      const current: any = await this.bookings.findById(booking._id).lean();
      if (current?.tokenPaidAt && current.tokenPaymentId === payment.id) {
        return {
          receiptNumber: current.tokenReceiptNumber,
          amount: current.tokenPaymentAmount ?? current.tokenAmount,
        };
      }
      throw new ConflictException('The token payment could not be applied to this booking');
    }

    const paidBooking = {
      ...booking,
      tokenPaidAt: paidAt,
      tokenPaymentId: payment.id,
      tokenPaymentAmount: amount,
      tokenReceiptNumber: receiptNumber,
      tokenPaymentMethod: paymentMethod,
      vehicleBookingStep: 3,
      vehicleBookingCompletedAt: completedAt,
    };
    const slot: any = await this.slots.findById(booking.slotId).lean();
    await this.notifyAdminsTokenReceived(
      paidBooking,
      slot ?? { _id: booking.slotId, productName: booking.productName },
      paymentMethod,
      receiptNumber,
      paidAt,
      'RAZORPAY',
    );
    const progress = {
      bookingId: String(booking._id),
      vehicleBookingStep: 3,
      vehicleBookingCompletedAt: completedAt,
    };
    this.realtime.toUser(String(booking.userId), 'vehicle-booking:progress-updated', progress);
    this.realtime.toAdmins('vehicle-booking:progress-updated', progress);
    return { receiptNumber, amount };
  }

  private async nextReceiptNumber(prefix: string, year: number) {
    if (!this.receiptCounters) {
      throw new ServiceUnavailableException('Token receipts are not configured');
    }
    let counter: any;
    try {
      counter = await this.receiptCounters.findOneAndUpdate(
        { year },
        { $inc: { sequence: 1 } },
        { new: true, upsert: true, setDefaultsOnInsert: true },
      ).lean();
    } catch (error) {
      if ((error as any)?.code !== 11000) throw error;
      counter = await this.receiptCounters.findOneAndUpdate(
        { year },
        { $inc: { sequence: 1 } },
        { new: true },
      ).lean();
    }
    if (!counter) throw new ServiceUnavailableException('Could not allocate a token receipt number');
    return `${prefix}-${year}-${String(counter.sequence).padStart(4, '0')}`;
  }

  private allowedTokenPaymentMethod(value: unknown): 'UPI' | 'CARD' | 'NETBANKING' {
    switch (String(value ?? '').toLowerCase()) {
      case 'upi': return 'UPI';
      case 'card': return 'CARD';
      case 'netbanking': return 'NETBANKING';
      default: throw new BadRequestException('Only UPI, card, and net banking payments are accepted');
    }
  }

  private validTokenPaymentSignature(orderId: string, paymentId: string, signature: string, secret: string) {
    if (!/^[a-f0-9]{64}$/i.test(signature)) return false;
    const expected = createHmac('sha256', secret).update(`${orderId}|${paymentId}`).digest();
    const supplied = Buffer.from(signature, 'hex');
    return supplied.length === expected.length && timingSafeEqual(supplied, expected);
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
    const amount = Number(booking.tokenPaymentAmount ?? booking.tokenAmount ?? slot.tokenAmount ?? 0);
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

function createReceiptPdf(lines: string[]) {
  const escape = (value: string) => value
    .replace(/[^\x20-\x7e]/g, '?')
    .replace(/\\/g, '\\\\')
    .replace(/\(/g, '\\(')
    .replace(/\)/g, '\\)');
  const commands = lines.map((line, index) =>
    `${index === 0 ? '' : '0 -24 Td\n'}(${escape(line)}) Tj`,
  ).join('\n');
  const stream = `BT\n/F1 14 Tf\n50 780 Td\n${commands}\nET`;
  const objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
    `<< /Length ${Buffer.byteLength(stream, 'ascii')} >>\nstream\n${stream}\nendstream`,
  ];
  let document = '%PDF-1.4\n';
  const offsets = [0];
  for (let index = 0; index < objects.length; index += 1) {
    offsets.push(Buffer.byteLength(document, 'ascii'));
    document += `${index + 1} 0 obj\n${objects[index]}\nendobj\n`;
  }
  const xrefOffset = Buffer.byteLength(document, 'ascii');
  document += `xref\n0 ${objects.length + 1}\n0000000000 65535 f \n`;
  for (const offset of offsets.slice(1)) {
    document += `${String(offset).padStart(10, '0')} 00000 n \n`;
  }
  document += `trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\nstartxref\n${xrefOffset}\n%%EOF`;
  return Buffer.from(document, 'ascii');
}
