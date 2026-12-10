import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import {
  AutomobileBooking,
  AutomobileBookingSchema,
  Booking,
  BookingSchema,
  Category,
  CategorySchema,
  Notification,
  NotificationSchema,
} from '../database/schemas/marketplace.schemas';
import { RealtimeModule } from '../realtime/realtime.module';
import { RolesGuard } from '../common/roles.guard';
import { AutomobileAdminController, AutomobileCustomerController } from './automobile.controller';
import { AutomobileService } from './automobile.service';

@Module({
  imports: [
    RealtimeModule,
    MongooseModule.forFeature([
      { name: Booking.name, schema: BookingSchema },
      { name: AutomobileBooking.name, schema: AutomobileBookingSchema },
      { name: Category.name, schema: CategorySchema },
      { name: Notification.name, schema: NotificationSchema },
    ]),
  ],
  controllers: [AutomobileCustomerController, AutomobileAdminController],
  providers: [AutomobileService, RolesGuard],
})
export class AutomobileModule {}
