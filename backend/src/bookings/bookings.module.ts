import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { AutomobileBooking, AutomobileBookingSchema, Booking, BookingSchema, Category, CategorySchema, Notification, NotificationSchema, Slot, SlotSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { BookingsController, RazorpayWebhookController } from './bookings.controller';
import { BookingsService } from './bookings.service';
import { RealtimeModule } from '../realtime/realtime.module';

@Module({ imports: [RealtimeModule, MongooseModule.forFeature([{ name: Booking.name, schema: BookingSchema }, { name: AutomobileBooking.name, schema: AutomobileBookingSchema }, { name: Slot.name, schema: SlotSchema }, { name: Category.name, schema: CategorySchema }, { name: User.name, schema: UserSchema }, { name: Notification.name, schema: NotificationSchema }])], controllers: [BookingsController, RazorpayWebhookController], providers: [BookingsService] })
export class BookingsModule {}
