import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Booking, BookingSchema, Category, CategorySchema, Notification, NotificationSchema, Product, ProductSchema, Slot, SlotMember, SlotMemberSchema, SlotSchema } from '../database/schemas/marketplace.schemas';
import { SlotsController } from './slots.controller';
import { SlotsScheduler } from './slots.scheduler';
import { SlotsService } from './slots.service';
import { OptionalJwtAuthGuard } from './optional-jwt.guard';
import { RealtimeModule } from '../realtime/realtime.module';

@Module({
  imports: [RealtimeModule, MongooseModule.forFeature([
    { name: Slot.name, schema: SlotSchema }, { name: SlotMember.name, schema: SlotMemberSchema },
    { name: Booking.name, schema: BookingSchema }, { name: Product.name, schema: ProductSchema },
    { name: Category.name, schema: CategorySchema }, { name: Notification.name, schema: NotificationSchema },
  ])],
  controllers: [SlotsController], providers: [SlotsService, SlotsScheduler, OptionalJwtAuthGuard], exports: [SlotsService],
})
export class SlotsModule {}
