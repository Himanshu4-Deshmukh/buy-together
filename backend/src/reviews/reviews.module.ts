import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Campaign, CampaignSchema, Order, OrderSchema, Product, ProductSchema, Review, ReviewSchema } from '../database/schemas/marketplace.schemas';
import { ReviewsController } from './reviews.controller';
import { ReviewsService } from './reviews.service';

@Module({
  imports: [MongooseModule.forFeature([
    { name: Review.name, schema: ReviewSchema },
    { name: Order.name, schema: OrderSchema },
    { name: Campaign.name, schema: CampaignSchema },
    { name: Product.name, schema: ProductSchema },
  ])],
  controllers: [ReviewsController],
  providers: [ReviewsService],
})
export class ReviewsModule {}
