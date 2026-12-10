import { ConflictException, NotFoundException } from '@nestjs/common';
import { Types } from 'mongoose';
import {
  AutomobileBookingStatus,
  AutomobileBookingSchema,
  BookingSchema,
} from '../database/schemas/marketplace.schemas';
import { AutomobileService } from './automobile.service';
import { automobileReceiptPdf } from './automobile-receipt.util';

const query = (value: any) => ({
  populate: jest.fn().mockReturnThis(),
  lean: jest.fn().mockResolvedValue(value),
});

function setup(categorySlug = 'automobile', enabled = true) {
  const booking = {
    _id: new Types.ObjectId(),
    userId: new Types.ObjectId(),
    productName: 'Sample model',
    categoryId: { slug: categorySlug },
  };
  const initialFlow = {
    bookingId: booking._id,
    userId: booking.userId,
    status: AutomobileBookingStatus.BOOKING_RECEIVED,
  };
  const bookings = {
    findById: jest.fn().mockReturnValue(query(booking)),
  };
  const automobileBookings = {
    findOneAndUpdate: jest.fn().mockImplementation((_filter, update) =>
      query(update.$setOnInsert
        ? initialFlow
        : { ...initialFlow, ...update.$set })),
  };
  const notifications = {
    findOneAndUpdate: jest.fn().mockReturnValue(query({ _id: 'notification' })),
  };
  const realtime = { notification: jest.fn(), toUser: jest.fn() };
  const service = new AutomobileService(
    bookings as any,
    automobileBookings as any,
    { find: jest.fn() } as any,
    notifications as any,
    { get: jest.fn(() => enabled ? 'true' : 'false') } as any,
    realtime as any,
  );
  return { service, booking, bookings, automobileBookings, notifications, realtime };
}

describe('automobile buying flow isolation', () => {
  it('stores automobile-only fields outside the shared Booking schema', () => {
    expect(BookingSchema.path('plan')).toBeUndefined();
    expect(BookingSchema.path('tokenUtr')).toBeUndefined();
    expect(AutomobileBookingSchema.path('plan')).toBeDefined();
    expect(AutomobileBookingSchema.path('deliveryChecklist')).toBeDefined();
  });

  it('creates a PDF receipt payload for the automobile flow', () => {
    const pdf = automobileReceiptPdf(['Automobile token confirmation receipt']);

    expect(pdf.subarray(0, 8).toString()).toBe('%PDF-1.4');
    expect(pdf.toString('ascii')).toContain('%%EOF');
  });

  it('does not expose the flow for another category', async () => {
    const { service, automobileBookings } = setup('electronics');

    await expect(
      service.getForCustomer(new Types.ObjectId().toString(), new Types.ObjectId().toString()),
    ).rejects.toBeInstanceOf(NotFoundException);
    expect(automobileBookings.findOneAndUpdate).not.toHaveBeenCalled();
  });

  it('honors the feature flag before querying bookings', async () => {
    const { service, bookings } = setup('automobile', false);

    await expect(
      service.getForCustomer(new Types.ObjectId().toString(), new Types.ObjectId().toString()),
    ).rejects.toBeInstanceOf(NotFoundException);
    expect(bookings.findById).not.toHaveBeenCalled();
  });

  it('requires sequential stages and notifies the customer on a transition', async () => {
    const { service, booking, automobileBookings, notifications, realtime } = setup();
    const id = String(booking._id);

    await expect(service.updateForStaff(id, {
      status: AutomobileBookingStatus.TOKEN_CONFIRMED,
      tokenUtr: 'UTR-123',
    }, 'staff-id')).rejects.toBeInstanceOf(ConflictException);
    expect(automobileBookings.findOneAndUpdate).toHaveBeenCalledTimes(1);

    const updated = await service.updateForStaff(id, {
      status: AutomobileBookingStatus.PLAN_SELECTED,
      plan: 'Cash',
    }, 'staff-id');

    expect(updated.status).toBe(AutomobileBookingStatus.PLAN_SELECTED);
    expect(notifications.findOneAndUpdate).toHaveBeenCalledTimes(1);
    expect(realtime.toUser).toHaveBeenCalledWith(
      String(booking.userId),
      'automobile:stage-updated',
      expect.objectContaining({ bookingId: id }),
    );
  });
});
