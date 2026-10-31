import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Campaign, CampaignSchema, Order, OrderSchema, Product, ProductSchema, SellerProfile, SellerProfileSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { AdminController } from './admin.controller';
import { AdminService } from './admin.service';
import { RolesGuard } from '../common/roles.guard';
@Module({ imports: [MongooseModule.forFeature([{ name: User.name, schema: UserSchema }, { name: SellerProfile.name, schema: SellerProfileSchema }, { name: Campaign.name, schema: CampaignSchema }, { name: Product.name, schema: ProductSchema }, { name: Order.name, schema: OrderSchema }])], controllers: [AdminController], providers: [AdminService, RolesGuard] })
export class AdminModule {}
