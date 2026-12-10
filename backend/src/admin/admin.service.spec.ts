import { BadRequestException, ConflictException, NotFoundException } from '@nestjs/common';
import { plainToInstance } from 'class-transformer';
import { validate } from 'class-validator';
import { Types } from 'mongoose';
import { AdminService } from './admin.service';
import { CancelSlotDto, CloseSlotDto, FinalDiscountDto, UpdateAdminBookingDto } from './admin.dto';
import { RolesGuard } from '../common/roles.guard';

const lean = (value: any) => ({ lean: jest.fn().mockResolvedValue(value) });

function setup(overrides: Record<string, any> = {}) {
  const models: any = {
    users: {}, slots: {}, bookings: {}, properties: {},
    categories: {
      findById: jest.fn().mockReturnValue({
        select: jest.fn().mockReturnValue(lean({ slug: 'test-category' })),
      }),
    },
    members: {}, notifications: {}, audit: { write: jest.fn().mockResolvedValue({}) },
    realtime: { toUser: jest.fn(), toAdmins: jest.fn(), notification: jest.fn() },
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
    models.slotLifecycle ?? { closeAndFinalize: jest.fn().mockResolvedValue({ closed: true }), get: jest.fn() },
  );
  return { models, service };
}

describe('AdminService sensitive actions', () => {
  const id = new Types.ObjectId().toString();
  const adminId = new Types.ObjectId().toString();

  it('delegates slot close to the shared slot lifecycle and audits it', async () => {
    const slotLifecycle = { closeAndFinalize: jest.fn().mockResolvedValue({ closed: true }), get: jest.fn() };
    const audit = { write: jest.fn().mockResolvedValue({}) };
    const { service } = setup({ slotLifecycle, audit });
    await expect(service.closeSlot(id, 4, adminId)).resolves.toEqual({ closed: true });
    expect(slotLifecycle.closeAndFinalize).toHaveBeenCalledWith(id, 4);
    expect(audit.write).toHaveBeenCalledWith(adminId, 'SLOT_CLOSED_AND_FINALIZED', 'SLOT', id, 'Final discount: 4%');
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
});

describe('Admin route authorization', () => {
  it('denies non-admin access to admin routes', () => {
    const reflector = { getAllAndOverride: jest.fn().mockReturnValue(['ADMIN', 'SUPER_ADMIN']) };
    const guard = new RolesGuard(reflector as any);
    const context: any = {
      getHandler: () => ({}), getClass: () => ({}),
      switchToHttp: () => ({ getRequest: () => ({ user: { roles: ['CUSTOMER'] } }) }),
    };
    expect(guard.canActivate(context)).toBe(false);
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

  it('accepts an omitted final discount and rejects invalid close discounts', async () => {
    const omitted = plainToInstance(CloseSlotDto, {});
    const invalid = plainToInstance(CloseSlotDto, { finalDiscount: 101 });
    await expect(validate(omitted)).resolves.toHaveLength(0);
    await expect(validate(invalid)).resolves.not.toHaveLength(0);
  });

  it('rejects unsupported booking status values', async () => {
    const dto = plainToInstance(UpdateAdminBookingDto, { fulfillmentStatus: 'SHIPPED' });
    await expect(validate(dto)).resolves.not.toHaveLength(0);
  });
});
