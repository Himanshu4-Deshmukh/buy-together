import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Campaign, CampaignSchema, Notification, NotificationSchema, Order, OrderSchema, SellerProfile, SellerProfileSchema } from '../database/schemas/marketplace.schemas';
import { OrdersController } from './orders.controller';
import { OrdersService } from './orders.service';
@Module({ imports: [MongooseModule.forFeature([{ name: Order.name, schema: OrderSchema }, { name: SellerProfile.name, schema: SellerProfileSchema }, { name: Campaign.name, schema: CampaignSchema }, { name: Notification.name, schema: NotificationSchema }])], controllers: [OrdersController], providers: [OrdersService] })
export class OrdersModule {}
