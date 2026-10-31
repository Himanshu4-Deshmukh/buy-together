import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Campaign, CampaignMember, CampaignMemberSchema, CampaignSchema, Notification, NotificationSchema, Order, OrderSchema, Product, ProductSchema, SellerProfile, SellerProfileSchema } from '../database/schemas/marketplace.schemas';
import { CampaignsController } from './campaigns.controller';
import { CampaignsService } from './campaigns.service';
import { RolesGuard } from '../common/roles.guard';
@Module({ imports: [MongooseModule.forFeature([{ name: Campaign.name, schema: CampaignSchema }, { name: CampaignMember.name, schema: CampaignMemberSchema }, { name: Notification.name, schema: NotificationSchema }, { name: Order.name, schema: OrderSchema }, { name: Product.name, schema: ProductSchema }, { name: SellerProfile.name, schema: SellerProfileSchema }])], controllers: [CampaignsController], providers: [CampaignsService, RolesGuard] })
export class CampaignsModule {}
