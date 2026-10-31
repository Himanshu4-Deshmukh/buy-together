import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Campaign, CampaignMember, CampaignMemberSchema, CampaignSchema, GroupRequest, GroupRequestSchema, Product, ProductSchema, User, UserSchema } from '../database/schemas/marketplace.schemas';
import { UsersController } from './users.controller';
import { UsersService } from './users.service';

@Module({ imports: [MongooseModule.forFeature([{ name: User.name, schema: UserSchema }, { name: CampaignMember.name, schema: CampaignMemberSchema }, { name: Campaign.name, schema: CampaignSchema }, { name: GroupRequest.name, schema: GroupRequestSchema }, { name: Product.name, schema: ProductSchema }])], controllers: [UsersController], providers: [UsersService] })
export class UsersModule {}
