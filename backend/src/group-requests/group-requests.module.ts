import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Category, CategorySchema, GroupRequest, GroupRequestSchema, Notification, NotificationSchema, SellerOffer, SellerOfferSchema, SellerProfile, SellerProfileSchema } from '../database/schemas/marketplace.schemas';
import { GroupRequestsController } from './group-requests.controller';
import { GroupRequestsService } from './group-requests.service';
@Module({ imports: [MongooseModule.forFeature([{ name: GroupRequest.name, schema: GroupRequestSchema }, { name: Category.name, schema: CategorySchema }, { name: Notification.name, schema: NotificationSchema }, { name: SellerOffer.name, schema: SellerOfferSchema }, { name: SellerProfile.name, schema: SellerProfileSchema }])], controllers: [GroupRequestsController], providers: [GroupRequestsService] })
export class GroupRequestsModule {}
