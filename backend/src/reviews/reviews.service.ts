import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Campaign, Order, Product, Review } from '../database/schemas/marketplace.schemas';
import { CreateReviewDto } from './dto/create-review.dto';

@Injectable()
export class ReviewsService {
  constructor(
    @InjectModel(Review.name) private reviews: Model<Review>,
    @InjectModel(Order.name) private orders: Model<Order>,
    @InjectModel(Campaign.name) private campaigns: Model<Campaign>,
    @InjectModel(Product.name) private products: Model<Product>,
  ) {}

  async list(productId: string, page = 1, limit = 20) {
    if (!(await this.products.exists({ _id: productId, status: 'ACTIVE' }))) throw new NotFoundException('Product not found');
    const p = Math.max(1, Number(page) || 1);
    const l = Math.min(50, Math.max(1, Number(limit) || 20));
    const filter = { productId };
    const [items, total, summary] = await Promise.all([
      this.reviews.find(filter).sort({ createdAt: -1 }).skip((p - 1) * l).limit(l).populate('userId', 'fullName').lean(),
      this.reviews.countDocuments(filter),
      this.reviews.aggregate([{ $match: { productId: (await this.products.findById(productId).select('_id').lean())?._id } }, { $group: { _id: null, average: { $avg: '$rating' } } }]),
    ]);
    return { items, pagination: { page: p, limit: l, total, pages: Math.ceil(total / l) }, averageRating: summary[0]?.average ?? null };
  }

  async create(userId: string, productId: string, dto: CreateReviewDto) {
    const order = await this.orders.findOne({ _id: dto.orderId, userId, orderStatus: 'COMPLETED' }).lean();
    if (!order) throw new BadRequestException('A completed order is required to review this product');
    const campaign = await this.campaigns.findById(order.campaignId).select('productId').lean();
    if (!campaign || campaign.productId.toString() !== productId) throw new BadRequestException('The order does not include this product');
    return this.reviews.create({ productId, userId, orderId: order._id, rating: dto.rating, comment: dto.comment?.trim() });
  }
}
