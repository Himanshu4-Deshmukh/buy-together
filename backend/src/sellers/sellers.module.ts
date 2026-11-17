import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Product, ProductSchema, SellerProfile, SellerProfileSchema, Slot, SlotSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { SellersController } from './sellers.controller';
import { SellersService } from './sellers.service';
import { RolesGuard } from '../common/roles.guard';
@Module({ imports: [MongooseModule.forFeature([{ name: SellerProfile.name, schema: SellerProfileSchema }, { name: User.name, schema: UserSchema }, { name: Product.name, schema: ProductSchema }, { name: Slot.name, schema: SlotSchema }])], controllers: [SellersController], providers: [SellersService, RolesGuard] })
export class SellersModule {}
