import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Booking, BookingSchema, Product, ProductSchema, SellerProfile, SellerProfileSchema, Slot, SlotSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { AdminController } from './admin.controller';
import { AdminService } from './admin.service';
import { RolesGuard } from '../common/roles.guard';
@Module({ imports: [MongooseModule.forFeature([{ name: User.name, schema: UserSchema }, { name: SellerProfile.name, schema: SellerProfileSchema }, { name: Slot.name, schema: SlotSchema }, { name: Product.name, schema: ProductSchema }, { name: Booking.name, schema: BookingSchema }])], controllers: [AdminController], providers: [AdminService, RolesGuard] })
export class AdminModule {}
