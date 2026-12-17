import { ConflictException } from '@nestjs/common';
import { createHmac } from 'crypto';
import { Types } from 'mongoose';
import { BookingsService } from './bookings.service';

const query = (value: any) => ({
  lean: jest.fn().mockResolvedValue(value),
  select: jest.fn().mockReturnThis(),
  populate: jest.fn().mockReturnThis(),
});

function setup(booking: any, updates: any[] = [], categorySlug = 'property-buying', receiptCounter?: any) {
  const savedNotice = { _id: new Types.ObjectId(), type: 'PROPERTY_OFFER_RESPONSE' };
  const bookings = {
    findById: jest.fn().mockReturnValue(query(booking)),
    findOne: jest.fn().mockReturnValue(query(booking)),
    updateOne: jest.fn().mockImplementation(() => Promise.resolve(updates.shift() ?? { modifiedCount: 1, upsertedCount: 1 })),
  };
  const slots = {
    findById: jest.fn().mockReturnValue(query({
      productName: 'Want flat', city: 'Nagpur', tokenAmount: 150,
    })),
  };
  const categories = {
    findById: jest.fn().mockReturnValue(query({ slug: categorySlug, name: 'Properties' })),
  };
  const users = {
    find: jest.fn().mockReturnValue(query([{ _id: new Types.ObjectId() }])),
    findById: jest.fn().mockReturnValue(query({ fullName: 'Customer', email: 'user@example.com', phone: '8000000000' })),
  };
  const notifications = {
    bulkWrite: jest.fn().mockResolvedValue({}),
    updateOne: jest.fn().mockResolvedValue({ upsertedCount: 1 }),
    findOne: jest.fn().mockReturnValue(query(savedNotice)),
  };
  const realtime = {
    notification: jest.fn(), toUser: jest.fn(), toAdmins: jest.fn(),
  };
  const config = {
    get: jest.fn((key: string) => ({
      RAZORPAY_WEBHOOK_SECRET: 'webhook-secret',
      RAZORPAY_KEY_ID: 'rzp_test_key',
      RAZORPAY_KEY_SECRET: 'key-secret',
    } as Record<string, string>)[key]),
  };
  const receiptCounters = receiptCounter ?? {
    findOneAndUpdate: jest.fn().mockReturnValue(query({ year: 2026, sequence: 1 })),
  };
  const service = new BookingsService(
    bookings as any, slots as any, categories as any, users as any,
    notifications as any, config as any, realtime as any, receiptCounters as any,
  );
  jest.spyOn(service, 'get').mockResolvedValue({ _id: booking._id } as any);
  return { service, bookings, slots, categories, users, notifications, realtime, receiptCounters };
}

describe('BookingsService property offer and token workflow', () => {
  const userId = new Types.ObjectId().toString();
  const bookingId = new Types.ObjectId().toString();
  const slotId = new Types.ObjectId();

  it('records a single offer decision and notifies both the user and admin sessions', async () => {
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      categoryId: new Types.ObjectId(), productName: 'Want flat',
      discountVisible: true, offerResponse: 'PENDING',
    };
    const { service, bookings, notifications, realtime } = setup(booking);

    await service.respondToFinalOffer(bookingId, userId, 'ACCEPTED');

    expect(bookings.updateOne).toHaveBeenCalledWith(
      expect.objectContaining({ _id: booking._id, userId, discountVisible: true }),
      { $set: expect.objectContaining({ offerResponse: 'ACCEPTED', offerRespondedAt: expect.any(Date) }) },
    );
    expect(notifications.bulkWrite).toHaveBeenCalledTimes(1);
    expect(realtime.toAdmins).toHaveBeenCalledWith('property:offer-response', expect.objectContaining({ response: 'ACCEPTED' }));
    expect(realtime.toUser).toHaveBeenCalledWith(userId, 'property:offer-response', expect.objectContaining({ response: 'ACCEPTED' }));
  });

  it('does not allow a user to replace an accepted offer response', async () => {
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      categoryId: new Types.ObjectId(), productName: 'Want flat',
      discountVisible: true, offerResponse: 'ACCEPTED',
    };
    const { service, bookings } = setup(booking);

    await expect(service.respondToFinalOffer(bookingId, userId, 'REJECTED'))
      .rejects.toBeInstanceOf(ConflictException);
    expect(bookings.updateOne).not.toHaveBeenCalled();
  });

  it('records a demo token receipt and immediately updates admin sessions', async () => {
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      categoryId: new Types.ObjectId(), productName: 'Want flat',
      discountVisible: true, offerResponse: 'ACCEPTED',
    };
    const { service, bookings, notifications, realtime } = setup(booking);
    const priorMode = process.env.NODE_ENV;
    process.env.NODE_ENV = 'test';

    try {
      await service.simulateTokenPayment(bookingId, userId, 'UPI');
    } finally {
      if (priorMode === undefined) delete process.env.NODE_ENV;
      else process.env.NODE_ENV = priorMode;
    }

    expect(bookings.updateOne).toHaveBeenCalledWith(
      expect.objectContaining({ _id: booking._id, offerResponse: 'ACCEPTED' }),
      { $set: expect.objectContaining({
        tokenPaymentMode: 'SIMULATED', tokenPaymentMethod: 'UPI',
        tokenPaidAt: expect.any(Date),
        tokenPaymentReference: expect.stringMatching(/^DEMO-/),
        tokenReceiptNumber: expect.stringMatching(/^DEMO-/),
      }) },
    );
    expect(notifications.bulkWrite).toHaveBeenCalledTimes(1);
    expect(realtime.toAdmins).toHaveBeenCalledWith(
      'token-payment:updated', expect.objectContaining({
        paymentMode: 'SIMULATED', receiptNumber: expect.stringMatching(/^DEMO-/),
      }),
    );
  });

  it('verifies captured amount and signed webhook before recording one receipt', async () => {
    const linkId = 'plink_test_123';
    const paymentId = 'pay_test_123';
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      categoryId: new Types.ObjectId(), productName: 'Want flat',
      tokenPaymentReference: linkId, offerResponse: 'ACCEPTED',
    };
    const { service, bookings, realtime } = setup(booking, [{ modifiedCount: 1 }, { modifiedCount: 0 }]);
    const event = {
      event: 'payment_link.paid', created_at: 1_700_000_000,
      payload: {
        payment_link: { entity: { id: linkId, status: 'paid', amount: 15000, amount_paid: 15000, currency: 'INR' } },
        payment: { entity: { id: paymentId, status: 'captured', amount: 15000, currency: 'INR', method: 'upi', created_at: 1_700_000_000 } },
      },
    };
    const rawBody = Buffer.from(JSON.stringify(event));
    const signature = createHmac('sha256', 'webhook-secret').update(rawBody).digest('hex');

    await expect(service.receiveRazorpayWebhook(rawBody, signature))
      .resolves.toMatchObject({ received: true, bookingId });
    await expect(service.receiveRazorpayWebhook(rawBody, signature))
      .resolves.toMatchObject({ received: true, duplicate: true });
    expect(bookings.updateOne).toHaveBeenCalledTimes(2);
    expect(realtime.toAdmins).toHaveBeenCalledTimes(1);
    expect(realtime.toUser).toHaveBeenCalledWith(userId, 'token-payment:updated', expect.objectContaining({ receiptNumber: paymentId }));
  });

  it('rejects forged payment webhook signatures', async () => {
    const booking = { _id: new Types.ObjectId(bookingId), userId, slotId };
    const { service, bookings } = setup(booking);
    await expect(service.receiveRazorpayWebhook(Buffer.from('{}'), '0'.repeat(64)))
      .rejects.toThrow('Invalid payment webhook signature');
    expect(bookings.updateOne).not.toHaveBeenCalled();
  });

  it('creates a Razorpay order using the booking token amount only at step two', async () => {
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      categoryId: new Types.ObjectId(), productName: 'Vehicle',
      vehicleBookingStep: 2, tokenAmount: 5000,
    };
    const { service, bookings } = setup(booking, [], 'automobile');
    const providerFetch = jest.spyOn(globalThis, 'fetch').mockResolvedValue({
      ok: true,
      json: async () => ({ id: 'order_1', amount: 500000, currency: 'INR' }),
    } as Response);

    try {
      await expect(service.createTokenPaymentOrder(bookingId, userId))
        .resolves.toMatchObject({ orderId: 'order_1', amount: 5000, amountInPaise: 500000 });
      expect(JSON.parse(String(providerFetch.mock.calls[0][1]?.body))).toMatchObject({
        amount: 500000,
        currency: 'INR',
      });
      expect(bookings.updateOne).toHaveBeenCalledTimes(2);
    } finally {
      providerFetch.mockRestore();
    }
  });

  it('recovers a missing booking token amount from its existing Razorpay order', async () => {
    const orderId = 'order_recover';
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      categoryId: new Types.ObjectId(), tokenPaymentOrderId: orderId,
    };
    const { service, bookings } = setup(booking, [{ modifiedCount: 1 }], 'automobile');
    const providerFetch = jest.spyOn(globalThis, 'fetch').mockResolvedValue({
      ok: true,
      json: async () => ({ id: orderId, amount: 500000, currency: 'INR' }),
    } as Response);

    try {
      await expect(service.recoverTokenAmountFromOrder(bookingId))
        .resolves.toEqual({ tokenAmount: 5000 });
      expect(bookings.updateOne).toHaveBeenCalledWith(
        expect.objectContaining({
          _id: booking._id,
          tokenAmount: { $in: [null, undefined] },
          tokenPaymentOrderId: orderId,
        }),
        { $set: { tokenAmount: 5000 } },
      );
    } finally {
      providerFetch.mockRestore();
    }
  });

  it('does not recover a token amount that differs from the existing order', async () => {
    const orderId = 'order_recover_mismatch';
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      categoryId: new Types.ObjectId(), tokenPaymentOrderId: orderId,
    };
    const { service, bookings } = setup(booking, [], 'automobile');
    const providerFetch = jest.spyOn(globalThis, 'fetch').mockResolvedValue({
      ok: true,
      json: async () => ({ id: orderId, amount: 500000, currency: 'INR' }),
    } as Response);

    try {
      await expect(service.recoverTokenAmountFromOrder(bookingId, 6000))
        .rejects.toThrow('The existing payment amount is ₹5000.00 and cannot be changed');
      expect(bookings.updateOne).not.toHaveBeenCalled();
    } finally {
      providerFetch.mockRestore();
    }
  });

  it('persists a verified payment, receipt and next booking step atomically', async () => {
    const orderId = 'order_1';
    const paymentId = 'pay_1';
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      categoryId: new Types.ObjectId(), productName: 'Vehicle',
      vehicleBookingStep: 2, tokenAmount: 5000,
      tokenPaymentOrderId: orderId,
    };
    const { service, bookings, realtime, receiptCounters } = setup(
      booking,
      [{ modifiedCount: 1 }],
      'automobile',
    );
    const providerFetch = jest.spyOn(globalThis, 'fetch').mockResolvedValue({
      ok: true,
      json: async () => ({
        id: paymentId,
        order_id: orderId,
        amount: 500000,
        currency: 'INR',
        status: 'captured',
        method: 'upi',
        created_at: 1_767_000_000,
      }),
    } as Response);
    const signature = createHmac('sha256', 'key-secret')
      .update(`${orderId}|${paymentId}`)
      .digest('hex');

    try {
      await expect(service.verifyTokenPayment(bookingId, userId, {
        razorpay_order_id: orderId,
        razorpay_payment_id: paymentId,
        razorpay_signature: signature,
      })).resolves.toMatchObject({
        receiptNumber: expect.stringMatching(/^TKN-\d{4}-0001$/),
        amount: 5000,
      });
      expect(receiptCounters.findOneAndUpdate).toHaveBeenCalled();
      expect(bookings.updateOne).toHaveBeenCalledWith(
        expect.objectContaining({ vehicleBookingStep: 2 }),
        { $set: expect.objectContaining({
          tokenPaymentId: paymentId,
          tokenPaymentAmount: 5000,
          tokenReceiptNumber: expect.stringMatching(/^TKN-\d{4}-0001$/),
          vehicleBookingStep: 3,
          vehicleBookingCompletedAt: expect.arrayContaining([expect.anything()]),
        }) },
      );
      expect(realtime.toUser).toHaveBeenCalledWith(
        userId,
        'vehicle-booking:progress-updated',
        expect.objectContaining({ vehicleBookingStep: 3 }),
      );
    } finally {
      providerFetch.mockRestore();
    }
  });

  it('records a captured payment from a signed Razorpay webhook', async () => {
    const orderId = 'order_webhook';
    const paymentId = 'pay_webhook';
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      categoryId: new Types.ObjectId(), productName: 'Vehicle',
      vehicleBookingStep: 2, tokenAmount: 5000,
      tokenPaymentOrderId: orderId,
    };
    const { service, bookings, receiptCounters } = setup(
      booking,
      [{ modifiedCount: 1 }],
      'automobile',
    );
    const event = {
      event: 'payment.captured',
      payload: {
        payment: {
          entity: {
            id: paymentId,
            order_id: orderId,
            amount: 500000,
            currency: 'INR',
            status: 'captured',
            method: 'netbanking',
            created_at: 1_767_000_000,
          },
        },
      },
    };
    const rawBody = Buffer.from(JSON.stringify(event));
    const signature = createHmac('sha256', 'webhook-secret')
      .update(rawBody)
      .digest('hex');

    await expect(service.receiveTokenPaymentWebhook(rawBody, signature))
      .resolves.toMatchObject({
        received: true,
        bookingId,
        receiptNumber: expect.stringMatching(/^TKN-\d{4}-0001$/),
      });
    expect(receiptCounters.findOneAndUpdate).toHaveBeenCalled();
    expect(bookings.updateOne).toHaveBeenCalledWith(
      expect.objectContaining({ tokenPaymentOrderId: orderId, vehicleBookingStep: 2 }),
      { $set: expect.objectContaining({
        tokenPaymentMethod: 'NETBANKING',
        tokenPaymentId: paymentId,
        vehicleBookingStep: 3,
      }) },
    );
  });

  it('rejects payment methods outside UPI, card and net banking', async () => {
    const orderId = 'order_wallet';
    const paymentId = 'pay_wallet';
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      categoryId: new Types.ObjectId(), productName: 'Vehicle',
      vehicleBookingStep: 2, tokenAmount: 5000,
      tokenPaymentOrderId: orderId,
    };
    const { service, bookings } = setup(booking, [], 'automobile');
    const providerFetch = jest.spyOn(globalThis, 'fetch').mockResolvedValue({
      ok: true,
      json: async () => ({
        id: paymentId,
        order_id: orderId,
        amount: 500000,
        currency: 'INR',
        status: 'captured',
        method: 'wallet',
      }),
    } as Response);
    const signature = createHmac('sha256', 'key-secret')
      .update(`${orderId}|${paymentId}`)
      .digest('hex');

    try {
      await expect(service.verifyTokenPayment(bookingId, userId, {
        razorpay_order_id: orderId,
        razorpay_payment_id: paymentId,
        razorpay_signature: signature,
      })).rejects.toThrow('Captured payment does not match the token amount or allowed payment methods');
      expect(bookings.updateOne).not.toHaveBeenCalled();
    } finally {
      providerFetch.mockRestore();
    }
  });

  it('returns a downloadable token receipt PDF for the booking owner', async () => {
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      productName: 'Vehicle',
      tokenPaidAt: new Date('2026-12-01T10:00:00.000Z'),
      tokenReceiptNumber: 'TKN-2026-0001',
      tokenPaymentAmount: 5000,
      tokenPaymentMethod: 'UPI',
      tokenPaymentId: 'pay_1',
    };
    const { service } = setup(booking);

    const pdf = await service.getTokenReceiptPdf(bookingId, userId);

    expect(pdf.subarray(0, 8).toString('ascii')).toBe('%PDF-1.4');
    expect(pdf.toString('ascii')).toContain('TKN-2026-0001');
    expect(pdf.toString('ascii')).toContain('Vehicle');
  });

  it('rejects a token order outside the current payment step', async () => {
    const booking = {
      _id: new Types.ObjectId(bookingId), userId, slotId,
      categoryId: new Types.ObjectId(), vehicleBookingStep: 1, tokenAmount: 5000,
    };
    const { service, bookings } = setup(booking, [], 'automobile');

    await expect(service.createTokenPaymentOrder(bookingId, userId))
      .rejects.toThrow('Token checkout is only available during the Token Payment step');
    expect(bookings.updateOne).not.toHaveBeenCalled();
  });
});
