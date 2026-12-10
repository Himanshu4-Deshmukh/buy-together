import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import {
  AutomobileBooking,
  AutomobileBookingStatus,
  Booking,
  Category,
  Notification,
} from '../database/schemas/marketplace.schemas';
import { WorkflowRealtimeService } from '../realtime/workflow-realtime.service';
import { automobileBuyingFlowEnabled, CATEGORY_FLOWS } from './automobile.config';
import { automobileReceiptPdf } from './automobile-receipt.util';
import { UpdateAutomobileBookingDto } from './automobile.dto';

const STATUSES = Object.values(AutomobileBookingStatus);
const AUTO_CATEGORY = CATEGORY_FLOWS.automobile;

@Injectable()
export class AutomobileService {
  constructor(
    @InjectModel(Booking.name) private readonly bookings: Model<Booking>,
    @InjectModel(AutomobileBooking.name) private readonly automobileBookings: Model<AutomobileBooking>,
    @InjectModel(Category.name) private readonly categories: Model<Category>,
    @InjectModel(Notification.name) private readonly notifications: Model<Notification>,
    private readonly config: ConfigService,
    private readonly realtime: WorkflowRealtimeService,
  ) {}

  get enabled() {
    return automobileBuyingFlowEnabled(this.config.get<string>('AUTOMOBILE_BUYING_FLOW'));
  }

  private requireEnabled() {
    if (!this.enabled) throw new NotFoundException('Automobile buying flow is disabled');
  }

  private async automobileBooking(bookingId: string, userId?: string) {
    this.requireEnabled();
    const booking: any = await this.bookings.findById(bookingId)
      .populate('categoryId', 'slug')
      .populate('userId', 'fullName')
      .lean();
    if (!booking || booking.categoryId?.slug !== 'automobile') {
      throw new NotFoundException('Automobile booking not found');
    }
    if (userId && String(booking.userId?._id ?? booking.userId) !== userId) {
      throw new ForbiddenException();
    }
    const flow = await this.automobileBookings.findOneAndUpdate(
      { bookingId: booking._id },
      { $setOnInsert: {
        bookingId: booking._id,
        userId: booking.userId?._id ?? booking.userId,
        status: AutomobileBookingStatus.BOOKING_RECEIVED,
      } },
      { upsert: true, new: true, setDefaultsOnInsert: true },
    ).lean();
    return { booking, flow };
  }

  async getForCustomer(bookingId: string, userId: string) {
    const { booking, flow } = await this.automobileBooking(bookingId, userId);
    return {
      ...flow,
      flowKey: AUTO_CATEGORY,
      booking: {
        id: String(booking._id),
        productName: booking.productName,
        userName: booking.userId?.fullName ?? null,
      },
    };
  }

  async receiptForCustomer(bookingId: string, userId: string) {
    const { booking, flow } = await this.automobileBooking(bookingId, userId);
    if (STATUSES.indexOf(flow.status) < STATUSES.indexOf(AutomobileBookingStatus.TOKEN_CONFIRMED)) {
      throw new ConflictException('Token confirmation is required before a receipt is available');
    }
    return automobileReceiptPdf([
      'Automobile token confirmation receipt',
      `Booking: ${String(booking._id)}`,
      `Vehicle: ${booking.productName}`,
      `Plan: ${flow.plan ?? '—'}`,
      `Bank: ${flow.bank ?? '—'}`,
      `On-road price: ${flow.onRoadPrice ?? '—'}`,
      `Token UTR: ${flow.tokenUtr ?? '—'}`,
      `Issued: ${new Date().toISOString()}`,
    ]);
  }

  async listForStaff() {
    this.requireEnabled();
    const categoryIds = await this.categories.find({ slug: 'automobile' }).distinct('_id');
    const bookings = await this.bookings.find({ categoryId: { $in: categoryIds } }).select('_id userId').lean();
    if (bookings.length) {
      await this.automobileBookings.bulkWrite(bookings.map((booking: any) => ({
        updateOne: {
          filter: { bookingId: booking._id },
          update: { $setOnInsert: {
            bookingId: booking._id,
            userId: booking.userId,
            status: AutomobileBookingStatus.BOOKING_RECEIVED,
          } },
          upsert: true,
        },
      })), { ordered: false });
    }
    return this.automobileBookings.find({ bookingId: { $in: bookings.map((booking: any) => booking._id) } })
      .sort({ createdAt: -1 })
      .populate({
        path: 'bookingId',
        select: 'productName userId slotId createdAt',
        populate: [{ path: 'userId', select: 'fullName email' }, { path: 'slotId', select: 'city productName' }],
      })
      .lean();
  }

  async getForStaff(bookingId: string) {
    const { flow } = await this.automobileBooking(bookingId);
    return flow;
  }

  async updateForStaff(bookingId: string, patch: UpdateAutomobileBookingDto, actorId: string) {
    const { booking, flow } = await this.automobileBooking(bookingId);
    const nextStatus = patch.status ?? flow.status;
    const currentIndex = STATUSES.indexOf(flow.status);
    const nextIndex = STATUSES.indexOf(nextStatus);
    if (nextIndex < currentIndex || nextIndex > currentIndex + 1) {
      throw new ConflictException('Automobile stages must advance one step at a time');
    }
    const merged = { ...flow, ...patch };
    const requiredByStatus: Partial<Record<AutomobileBookingStatus, string>> = {
      [AutomobileBookingStatus.PLAN_SELECTED]: 'plan',
      [AutomobileBookingStatus.CAR_CONFIGURED]: 'car',
      [AutomobileBookingStatus.ON_ROAD_PRICE_SET]: 'onRoadPrice',
      [AutomobileBookingStatus.LOAN_APPLIED]: 'loan',
      [AutomobileBookingStatus.BANK_APPROVED]: 'bank',
      [AutomobileBookingStatus.PAPERWORK_VERIFIED]: 'paperwork',
      [AutomobileBookingStatus.TOKEN_CONFIRMED]: 'tokenUtr',
      [AutomobileBookingStatus.PDI_COMPLETED]: 'deliveryChecklist',
    };
    const requiredField = requiredByStatus[nextStatus];
    if (requiredField) {
      const value = merged[requiredField];
      const emptyObject = value && typeof value === 'object' &&
        !Array.isArray(value) && Object.keys(value).length === 0;
      const missing = value == null || value === '' || emptyObject ||
        (requiredField === 'onRoadPrice' && Number(value) <= 0);
      if (missing) {
        throw new ConflictException(`${requiredField} must be provided before advancing this stage`);
      }
    }
    const { status: _status, ...fields } = patch;
    const updated = await this.automobileBookings.findOneAndUpdate(
      { bookingId: booking._id, status: flow.status },
      { $set: { ...fields, status: nextStatus } },
      { new: true, runValidators: true },
    ).lean();
    if (!updated) throw new ConflictException('Automobile booking was updated by another user');
    if (nextStatus !== flow.status) {
      const dedupeKey = `automobile-stage:${booking._id}:${nextStatus}`;
      const notification: any = await this.notifications.findOneAndUpdate(
        { dedupeKey },
        { $setOnInsert: {
          userId: booking.userId?._id ?? booking.userId,
          title: 'Automobile booking update',
          message: `Your vehicle booking moved to ${nextStatus.replace(/_/g, ' ').toLowerCase()}.`,
          type: 'AUTOMOBILE_STAGE_UPDATED',
          data: { bookingId: String(booking._id), status: nextStatus },
          dedupeKey,
        } },
        { upsert: true, new: true },
      ).lean();
      this.realtime.notification(String(booking.userId?._id ?? booking.userId), notification);
      this.realtime.toUser(String(booking.userId?._id ?? booking.userId), 'automobile:stage-updated', {
        bookingId: String(booking._id),
        status: nextStatus,
        updatedBy: actorId,
      });
    }
    return updated;
  }
}
