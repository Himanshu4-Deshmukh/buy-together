import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Booking } from '../database/schemas/marketplace.schemas';

@Injectable()
export class BookingsService {
  constructor(@InjectModel(Booking.name) private readonly bookings: Model<Booking>) {}
  mine(userId: string) { return this.bookings.find({ userId }).sort({ createdAt: -1 }).populate('categoryId', 'name slug').populate('slotId', 'city deadline status').lean(); }
  async get(id: string, userId: string) {
    const booking = await this.bookings.findById(id).populate('categoryId', 'name slug').populate('slotId', 'city deadline status').lean();
    if (!booking) throw new NotFoundException('Booking not found');
    if (String(booking.userId) !== userId) throw new ForbiddenException();
    return booking;
  }
}
