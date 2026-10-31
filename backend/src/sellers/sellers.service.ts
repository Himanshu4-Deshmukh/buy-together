import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Campaign, Role, SellerProfile, User, Product } from '../database/schemas/marketplace.schemas';
import { SellerApplicationDto, UpdateSellerProfileDto } from './dto/seller.dto';
@Injectable()
export class SellersService {
  constructor(@InjectModel(SellerProfile.name) private sellers: Model<SellerProfile>, @InjectModel(User.name) private users: Model<User>, @InjectModel(Product.name) private products: Model<Product>, @InjectModel(Campaign.name) private campaigns: Model<Campaign>) {}
  async apply(userId: string, dto: SellerApplicationDto) {
    const existing = await this.sellers.findOne({ userId });
    if (existing?.verificationStatus === 'REJECTED') {
      return this.sellers.findByIdAndUpdate(existing._id, { $set: { ...dto, verificationStatus: 'PENDING' } }, { new: true, runValidators: true });
    }
    if (existing) throw new ConflictException('A seller application already exists for this account');
    return this.sellers.create({ ...dto, userId, verificationStatus: 'PENDING' });
  }
  async profile(userId: string) {
    const profile = await this.sellers.findOne({ userId }).populate('userId', 'fullName email').lean();
    if (!profile) throw new NotFoundException('Seller application not found');
    return profile;
  }
  async updateProfile(userId: string, dto: UpdateSellerProfileDto) {
    const profile = await this.sellers.findOneAndUpdate({ userId }, { $set: dto }, { new: true, runValidators: true });
    if (!profile) throw new NotFoundException('Seller application not found');
    return profile;
  }
  listApplications(status?: string) { return this.sellers.find(status ? { verificationStatus: status } : {}).sort({ createdAt: -1 }).populate('userId', 'fullName email').lean(); }
  async productsFor(userId: string) { const seller = await this.sellers.findOne({ userId }); if (!seller) throw new NotFoundException('Seller application not found'); return this.products.find({ sellerId: seller._id }).sort({ createdAt: -1 }).populate('categoryId', 'name').lean(); }
  async campaignsFor(userId: string) { const seller = await this.sellers.findOne({ userId }); if (!seller) throw new NotFoundException('Seller application not found'); return this.campaigns.find({ sellerId: seller._id }).sort({ createdAt: -1 }).populate('productId', 'name').lean(); }
  async decide(id: string, approved: boolean) {
    const profile = await this.sellers.findByIdAndUpdate(id, { $set: { verificationStatus: approved ? 'APPROVED' : 'REJECTED' } }, { new: true });
    if (!profile) throw new NotFoundException('Seller application not found');
    if (approved) await this.users.updateOne({ _id: profile.userId }, { $addToSet: { roles: Role.SELLER } });
    else await this.users.updateOne({ _id: profile.userId }, { $pull: { roles: Role.SELLER } });
    return profile;
  }
}
