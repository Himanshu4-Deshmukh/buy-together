import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Booking, BookingSchema, Product, ProductSchema, Slot, SlotMember, SlotMemberSchema, SlotSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { UsersController } from './users.controller';
import { UsersService } from './users.service';

@Module({ imports: [MongooseModule.forFeature([{ name: User.name, schema: UserSchema }, { name: SlotMember.name, schema: SlotMemberSchema }, { name: Slot.name, schema: SlotSchema }, { name: Booking.name, schema: BookingSchema }, { name: Product.name, schema: ProductSchema }])], controllers: [UsersController], providers: [UsersService] })
export class UsersModule {}
