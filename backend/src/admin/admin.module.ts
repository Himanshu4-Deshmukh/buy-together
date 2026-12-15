import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Booking, BookingSchema, Category, CategorySchema, Notification, NotificationSchema, Product, ProductSchema, Property, PropertySchema, Slot, SlotMember, SlotMemberSchema, SlotSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { AdminController } from './admin.controller';
import { AdminService } from './admin.service';
import { RolesGuard } from '../common/roles.guard';
import { AdminAuditModule } from './admin-audit.module';
import { RealtimeModule } from '../realtime/realtime.module';
import { BookingsModule } from '../bookings/bookings.module';
@Module({ imports: [MongooseModule.forFeature([{ name: User.name, schema: UserSchema }, { name: Slot.name, schema: SlotSchema }, { name: SlotMember.name, schema: SlotMemberSchema }, { name: Product.name, schema: ProductSchema }, { name: Booking.name, schema: BookingSchema }, { name: Property.name, schema: PropertySchema }, { name: Category.name, schema: CategorySchema }, { name: Notification.name, schema: NotificationSchema }]), AdminAuditModule, RealtimeModule, BookingsModule], controllers: [AdminController], providers: [AdminService, RolesGuard] })
export class AdminModule {}
