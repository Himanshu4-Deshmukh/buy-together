import { ConflictException } from '@nestjs/common';
import { createHmac } from 'crypto';
import { Types } from 'mongoose';
import { BookingsService } from './bookings.service';

const query = (value: any) => ({
  lean: jest.fn().mockResolvedValue(value),
  select: jest.fn().mockReturnThis(),
  populate: jest.fn().mockReturnThis(),
});

function setup(booking: any, updates: any[] = []) {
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
    findById: jest.fn().mockReturnValue(query({ slug: 'property-buying', name: 'Properties' })),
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
  const automobileBookings = {
    bulkWrite: jest.fn().mockResolvedValue({}),
    find: jest.fn().mockReturnValue(query([])),
    findOne: jest.fn().mockReturnValue(query(null)),
  };
  const config = { get: jest.fn((key: string) => key === 'RAZORPAY_WEBHOOK_SECRET' ? 'webhook-secret' : undefined) };
  const service = new BookingsService(
    bookings as any, slots as any, categories as any, users as any,
    notifications as any, config as any, realtime as any, automobileBookings as any,
  );
  jest.spyOn(service, 'get').mockResolvedValue({ _id: booking._id } as any);
  return { service, bookings, slots, categories, users, notifications, realtime };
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
});
