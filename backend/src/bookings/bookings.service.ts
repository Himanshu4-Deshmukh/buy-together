import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Booking } from '../database/schemas/marketplace.schemas';
import { presentBooking } from './booking-public.util';

@Injectable()
export class BookingsService {
  constructor(@InjectModel(Booking.name) private readonly bookings: Model<Booking>) {}
  async mine(userId: string) {
    const rows = await this.bookings.find({ userId }).sort({ createdAt: -1 }).populate('categoryId', 'name slug').populate('slotId', 'city deadline status productName brandModel materialKey unitPrice').lean();
    return rows.map(presentBooking);
  }
  async get(id: string, userId: string) {
    const booking = await this.bookings.findById(id).populate('categoryId', 'name slug').populate('slotId', 'city deadline status productName brandModel').lean();
    if (!booking) throw new NotFoundException('Booking not found');
    if (String(booking.userId) !== userId) throw new ForbiddenException();
    // Future payment endpoints must open only after discountVisible is true.
    return presentBooking(booking);
  }
}
