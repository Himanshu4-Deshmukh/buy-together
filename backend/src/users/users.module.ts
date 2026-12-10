import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Booking, BookingSchema, Product, ProductSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { UsersController } from './users.controller';
import { UsersService } from './users.service';
import { SlotsModule } from '../slots/slots.module';
import { CloudinaryModule } from '../cloudinary/cloudinary.module';

@Module({ imports: [SlotsModule, CloudinaryModule, MongooseModule.forFeature([{ name: User.name, schema: UserSchema }, { name: Booking.name, schema: BookingSchema }, { name: Product.name, schema: ProductSchema }])], controllers: [UsersController], providers: [UsersService] })
export class UsersModule {}
