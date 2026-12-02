import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Booking, BookingSchema, Category, CategorySchema, Notification, NotificationSchema, Slot, SlotSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { BookingsController } from './bookings.controller';
import { BookingsService } from './bookings.service';

@Module({ imports: [MongooseModule.forFeature([{ name: Booking.name, schema: BookingSchema }, { name: Slot.name, schema: SlotSchema }, { name: Category.name, schema: CategorySchema }, { name: User.name, schema: UserSchema }, { name: Notification.name, schema: NotificationSchema }])], controllers: [BookingsController], providers: [BookingsService] })
export class BookingsModule {}
