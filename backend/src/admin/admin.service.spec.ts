import { BadRequestException, ConflictException, NotFoundException } from '@nestjs/common';
import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { Types } from 'mongoose';
import { AdminService } from './admin.service';
import { CancelSlotDto, FinalDiscountDto, UpdateAdminBookingDto } from './admin.dto';

const lean = (value: any) => ({ lean: jest.fn().mockResolvedValue(value) });

function setup(overrides: Record<string, any> = {}) {
  const models = {
    users: {}, slots: {}, bookings: {}, properties: {},
    categories: {
      findById: jest.fn().mockReturnValue({
        select: jest.fn().mockReturnValue(lean({ slug: 'test-category' })),
      }),
    },
    members: {}, notifications: {}, audit: { write: jest.fn().mockResolvedValue({}) },
    realtime: { toUser: jest.fn(), toAdmins: jest.fn(), notification: jest.fn() },
    bookingsService: { recoverTokenAmountFromOrder: jest.fn() },
    ...overrides,
  };
  const service = new AdminService(
    models.users as any,
    models.slots as any,
    models.bookings as any,
    models.properties as any,
    models.categories as any,
    models.members as any,
    models.notifications as any,
    models.audit as any,
    models.realtime as any,
    models.bookingsService as any,
  );
  return { models, service };
}

describe('AdminService sensitive actions', () => {
  const id = new Types.ObjectId().toString();
  const adminId = new Types.ObjectId().toString();

  it('returns a recorded payment amount when the booking amount is missing', async () => {
    const query = {
      populate: jest.fn().mockReturnThis(),
      lean: jest.fn().mockResolvedValue({
        _id: new Types.ObjectId(id),
        tokenAmount: null,
        tokenPaymentAmount: 5000,
      }),
    };
    const { service } = setup({
      bookings: { findById: jest.fn().mockReturnValue(query) },
    });

    await expect(service.getBooking(id)).resolves.toMatchObject({
      tokenAmount: 5000,
    });
  });

  it('confirms the saved payment amount when a booking already has an order', async () => {
    const booking = {
      _id: new Types.ObjectId(id),
      categoryId: new Types.ObjectId(),
      tokenAmount: null,
      tokenPaymentOrderId: 'order_existing',
    };
    const detailQuery = {
      populate: jest.fn().mockReturnThis(),
      lean: jest.fn().mockResolvedValue({
        ...booking,
        tokenAmount: 500,
      }),
    };
    const bookings = {
      findById: jest.fn()
        .mockReturnValueOnce(lean(booking))
        .mockReturnValueOnce(detailQuery),
    };
    const categories = {
      findById: jest.fn().mockReturnValue({
        select: jest.fn().mockReturnValue(lean({ slug: 'automobile' })),
      }),
    };
    const bookingsService = {
      recoverTokenAmountFromOrder: jest.fn().mockResolvedValue({ tokenAmount: 500 }),
    };
    const { service, models } = setup({ bookings, categories, bookingsService });

    await expect(service.setBookingTokenAmount(id, 500, adminId))
      .resolves.toMatchObject({ tokenAmount: 500 });
    expect(bookingsService.recoverTokenAmountFromOrder).toHaveBeenCalledWith(id, 500);
    expect(models.audit.write).toHaveBeenCalledWith(
      adminId,
      'BOOKING_TOKEN_AMOUNT_CONFIRMED',
      'BOOKING',
      id,
      'Existing token amount confirmed as 500',
    );
  });

  it('cancels an open slot, notifies members once, creates no bookings, and audits', async () => {
    const slot = { _id: new Types.ObjectId(id), status: 'CANCELLED', cancelReason: 'Admin cancellation' };
    const findOneAndUpdate = jest.fn()
      .mockReturnValueOnce(lean(slot))
      .mockReturnValueOnce(lean(null));
    const findById = jest.fn().mockReturnValue(lean(slot));
    const slots = { findOneAndUpdate, findById, updateOne: jest.fn() };
    const members = { find: jest.fn().mockReturnValue({ select: jest.fn().mockReturnValue(lean([{ userId: 'member-1' }])) }) };
    const notifications = { bulkWrite: jest.fn().mockResolvedValue({}) };
    const bookings = { create: jest.fn(), bulkWrite: jest.fn() };
    const audit = { write: jest.fn().mockResolvedValue({}) };
    const { service } = setup({ slots, members, notifications, bookings, audit });

    await service.cancelSlot(id, 'Admin cancellation', adminId);
    const repeat = await service.cancelSlot(id, 'Admin cancellation', adminId);

    expect(findOneAndUpdate).toHaveBeenCalledTimes(2);
    expect(findOneAndUpdate.mock.calls[0][0]).toMatchObject({ status: 'OPEN' });
    expect(notifications.bulkWrite).toHaveBeenCalledTimes(1);
    expect(bookings.create).not.toHaveBeenCalled();
    expect(audit.write).toHaveBeenCalledWith(adminId, 'SLOT_CANCELLED', 'SLOT', id, 'Admin cancellation');
    expect(repeat.alreadyCancelled).toBe(true);
  });

  it('returns 404 for an unknown slot and 409 when cancelling a closed slot', async () => {
    const slots = {
      findOneAndUpdate: jest.fn().mockReturnValue(lean(null)),
      findById: jest.fn()
        .mockReturnValueOnce(lean(null))
        .mockReturnValueOnce(lean({ status: 'CLOSED' })),
    };
    const { service } = setup({ slots });
    await expect(service.cancelSlot(id, 'A valid reason', adminId)).rejects.toBeInstanceOf(NotFoundException);
    await expect(service.cancelSlot(id, 'A valid reason', adminId)).rejects.toBeInstanceOf(ConflictException);
  });

  it('sets final discount and recalculates booking prices before reveal', async () => {
    const slot = { _id: new Types.ObjectId(id), status: 'CLOSED', lockedDiscountPercent: 1.5 };
    const booking = { _id: new Types.ObjectId(), discountVisible: false, lockedDiscountPercent: 1.5, productUnitPrice: 100, quantityPerUser: 2 };
    const slots = { findById: jest.fn().mockReturnValue(lean(slot)), updateOne: jest.fn() };
    const bookings = { find: jest.fn().mockReturnValue(lean([booking])), bulkWrite: jest.fn().mockResolvedValue({}) };
    const audit = { write: jest.fn().mockResolvedValue({}) };
    const { service } = setup({ slots, bookings, audit });

    const result = await service.setFinalDiscount(id, 5, adminId);
    const writes = bookings.bulkWrite.mock.calls[0][0];

    expect(result).toMatchObject({ updated: 1, percent: 5 });
    expect(writes[0].updateOne.update.$set).toMatchObject({ lockedDiscountPercent: 5, finalPrice: 190 });
    expect(audit.write).toHaveBeenCalledWith(adminId, 'SLOT_FINAL_DISCOUNT_SET', 'SLOT', id, 'Final discount set to 5%');
  });

  it('rejects final discount changes after any booking is revealed', async () => {
    const slots = { findById: jest.fn().mockReturnValue(lean({ status: 'CLOSED' })) };
    const bookings = { find: jest.fn().mockReturnValue(lean([{ discountVisible: true }])) };
    const { service } = setup({ slots, bookings });
    await expect(service.setFinalDiscount(id, 4, adminId)).rejects.toBeInstanceOf(ConflictException);
  });

  it('reveals closed slot bookings and makes repeat requests idempotent', async () => {
    const slots = { findById: jest.fn().mockReturnValue(lean({ status: 'CLOSED' })), updateOne: jest.fn() };
    const bookings = {
      find: jest.fn()
        .mockReturnValueOnce(lean([{ discountVisible: false }, { discountVisible: false }]))
        .mockReturnValueOnce(lean([{ discountVisible: true }, { discountVisible: true }])),
      updateMany: jest.fn().mockResolvedValue({ modifiedCount: 2 }),
    };
    const notifications = { updateOne: jest.fn().mockResolvedValue({ upsertedCount: 0 }) };
    const audit = { write: jest.fn().mockResolvedValue({}) };
    const { service } = setup({ slots, bookings, notifications, audit });

    const first = await service.revealSlotDiscount(id, adminId);
    const second = await service.revealSlotDiscount(id, adminId);

    expect(first.revealed).toBe(2);
    expect(second.alreadyRevealed).toBe(true);
    expect(bookings.updateMany).toHaveBeenCalledTimes(1);
    expect(audit.write).toHaveBeenCalledTimes(1);
  });

  it('reveals every eligible offer immediately and persists user notifications before emitting', async () => {
    const booking = {
      _id: new Types.ObjectId(), userId: new Types.ObjectId(), slotId: new Types.ObjectId(id),
      productName: 'Sample flat', lockedDiscountPercent: 4, finalPrice: 960, discountVisible: false,
    };
    const slots = {
      findById: jest.fn().mockReturnValue(lean({ status: 'CLOSED', categoryId: new Types.ObjectId() })),
      updateOne: jest.fn(),
    };
    const bookings = {
      find: jest.fn().mockReturnValue(lean([booking])),
      updateMany: jest.fn().mockResolvedValue({ modifiedCount: 1 }),
    };
    const savedNotice = { _id: new Types.ObjectId(), userId: booking.userId, type: 'DISCOUNT_REVEALED' };
    const notifications = {
      updateOne: jest.fn().mockResolvedValue({ upsertedCount: 1 }),
      findOne: jest.fn().mockReturnValue(lean(savedNotice)),
    };
    const audit = { write: jest.fn().mockResolvedValue({}) };
    const realtime = { notification: jest.fn(), toUser: jest.fn(), toAdmins: jest.fn() };
    const { service } = setup({ slots, bookings, notifications, audit, realtime });

    const result = await service.revealSlotDiscount(id, adminId);

    expect(result.revealed).toBe(1);
    expect(bookings.updateMany).toHaveBeenCalledWith(
      expect.objectContaining({ _id: { $in: [booking._id] } }),
      { $set: expect.objectContaining({ discountVisible: true, discountRevealNotified: true }) },
    );
    expect(notifications.updateOne).toHaveBeenCalledWith(
      { dedupeKey: `discount-revealed:${booking._id}` },
      { $setOnInsert: expect.objectContaining({ userId: booking.userId, type: 'DISCOUNT_REVEALED' }) },
      { upsert: true },
    );
    expect(realtime.notification).toHaveBeenCalledWith(String(booking.userId), savedNotice);
    expect(realtime.toUser).toHaveBeenCalledWith(String(booking.userId), 'property:offer-ready', expect.objectContaining({ discountPercent: 4 }));
  });

  it('backfills missing automobile milestone dates and emits the tracker update', async () => {
    const userId = new Types.ObjectId();
    const booking = {
      _id: new Types.ObjectId(id), userId, slotId: new Types.ObjectId(),
      vehicleBookingStep: 2, vehicleBookingCompletedAt: [],
    };
    const updated = { ...booking, vehicleBookingStep: 2, vehicleBookingCompletedAt: [new Date(), new Date()] };
    const slots = {
      findById: jest.fn().mockReturnValue({
        select: jest.fn().mockReturnValue(lean({ categoryId: new Types.ObjectId() })),
      }),
    };
    const categories = {
      findById: jest.fn().mockReturnValue({
        select: jest.fn().mockReturnValue(lean({ slug: 'automobile' })),
      }),
    };
    const bookings = {
      findById: jest.fn().mockReturnValue(lean(booking)),
      findByIdAndUpdate: jest.fn().mockReturnValue(lean(updated)),
    };
    const realtime = { toUser: jest.fn(), toAdmins: jest.fn() };
    const { service } = setup({ slots, categories, bookings, realtime });
    jest.spyOn(service, 'getBooking').mockResolvedValue(updated as any);

    await service.updateBooking(id, { vehicleBookingStep: 2 }, adminId);

    const savedProgress = bookings.findByIdAndUpdate.mock.calls[0][1].$set;
    expect(bookings.findByIdAndUpdate).toHaveBeenCalledWith(
      new Types.ObjectId(id),
      { $set: expect.objectContaining({ vehicleBookingStep: 2, vehicleBookingCompletedAt: expect.any(Array) }) },
      { new: true, runValidators: true },
    );
    expect(savedProgress.vehicleBookingCompletedAt).toHaveLength(2);
    expect(savedProgress.vehicleBookingCompletedAt.every((date: unknown) => date instanceof Date)).toBe(true);
    expect(realtime.toUser).toHaveBeenCalledWith(
      String(userId),
      'vehicle-booking:progress-updated',
      expect.objectContaining({ bookingId: id, vehicleBookingStep: 2 }),
    );
  });
});

describe('admin DTO validation', () => {
  it('rejects cancel reasons outside 5 to 200 characters', async () => {
    const dto = plainToInstance(CancelSlotDto, { reason: 'bad', ignored: true });
    const errors = await validate(dto, { whitelist: true, forbidNonWhitelisted: true });
    expect(errors.map((error) => error.property)).toEqual(expect.arrayContaining(['reason', 'ignored']));
  });

  it('rejects a final discount outside 0 to 100', async () => {
    const dto = plainToInstance(FinalDiscountDto, { percent: 101 });
    await expect(validate(dto)).resolves.not.toHaveLength(0);
  });

  it('rejects unsupported booking status values', async () => {
    const dto = plainToInstance(UpdateAdminBookingDto, { fulfillmentStatus: 'SHIPPED' });
    await expect(validate(dto)).resolves.not.toHaveLength(0);
  });

  it('accepts vehicle progress counts from zero through seven and rejects larger values', async () => {
    const valid = plainToInstance(UpdateAdminBookingDto, { vehicleBookingStep: 7 });
    const invalid = plainToInstance(UpdateAdminBookingDto, { vehicleBookingStep: 8 });
    await expect(validate(valid)).resolves.toHaveLength(0);
    await expect(validate(invalid)).resolves.not.toHaveLength(0);
  });
});
