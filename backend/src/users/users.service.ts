import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { CampaignMember, GroupRequest, Product, User, UserDocument } from '../database/schemas/marketplace.schemas';

@Injectable()
export class UsersService {
  constructor(@InjectModel(User.name) private users: Model<UserDocument>, @InjectModel(CampaignMember.name) private members: Model<CampaignMember>, @InjectModel(GroupRequest.name) private requests: Model<GroupRequest>, @InjectModel(Product.name) private products: Model<Product>) {}
  async getProfile(userId: string) {
    const user = await this.users.findById(userId).select('fullName email phone profileImage roles status createdAt updatedAt').lean();
    if (!user) throw new NotFoundException('User not found');
    return user;
  }
  async updateProfile(userId: string, update: { fullName?: string; phone?: string; profileImage?: string }) {
    const user = await this.users.findByIdAndUpdate(userId, { $set: update }, { new: true, runValidators: true }).select('fullName email phone profileImage roles status createdAt updatedAt').lean();
    if (!user) throw new NotFoundException('User not found');
    return user;
  }
  async getGroups(userId: string) {
    const memberships = await this.members.find({ userId }).sort({ joinedAt: -1 }).populate({ path: 'campaignId', populate: [{ path: 'productId', select: 'name images regularPrice' }, { path: 'sellerId', select: 'businessName city' }] }).lean();
    const requests = await this.requests.find({ participants: userId }).sort({ createdAt: -1 }).populate('categoryId', 'name slug').lean();
    return { campaigns: memberships, requests };
  }
  async getWishlist(userId: string) {
    const user = await this.users.findById(userId).select('wishlist').populate({ path: 'wishlist', match: { status: 'ACTIVE' }, select: 'name brand images regularPrice city sellerId', populate: { path: 'sellerId', select: 'businessName city' } }).lean();
    if (!user) throw new NotFoundException('User not found');
    return user.wishlist ?? [];
  }
  async addWishlistItem(userId: string, productId: string) {
    if (!(await this.products.exists({ _id: productId, status: 'ACTIVE' }))) throw new NotFoundException('Product not found');
    const user = await this.users.findByIdAndUpdate(userId, { $addToSet: { wishlist: productId } }, { new: true }).select('_id').lean();
    if (!user) throw new NotFoundException('User not found');
    return { saved: true, productId };
  }
  async removeWishlistItem(userId: string, productId: string) {
    await this.users.updateOne({ _id: userId }, { $pull: { wishlist: productId } });
    return { saved: false, productId };
  }
}
