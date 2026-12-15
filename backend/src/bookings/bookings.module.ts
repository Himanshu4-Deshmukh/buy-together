import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Booking, BookingSchema, Category, CategorySchema, Notification, NotificationSchema, Slot, SlotSchema, TokenReceiptCounter, TokenReceiptCounterSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { BookingsController, RazorpayWebhookController } from './bookings.controller';
import { BookingsService } from './bookings.service';
import { RealtimeModule } from '../realtime/realtime.module';
import { CloudinaryModule } from '../cloudinary/cloudinary.module';

@Module({ imports: [RealtimeModule, CloudinaryModule, MongooseModule.forFeature([{ name: Booking.name, schema: BookingSchema }, { name: Slot.name, schema: SlotSchema }, { name: Category.name, schema: CategorySchema }, { name: User.name, schema: UserSchema }, { name: Notification.name, schema: NotificationSchema }, { name: TokenReceiptCounter.name, schema: TokenReceiptCounterSchema }])], controllers: [BookingsController, RazorpayWebhookController], providers: [BookingsService], exports: [BookingsService] })
export class BookingsModule {}
