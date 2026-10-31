import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Campaign, Order, Product, SellerProfile, User } from '../database/schemas/marketplace.schemas';
@Injectable()
export class AdminService {
  constructor(@InjectModel(User.name) private users: Model<User>, @InjectModel(SellerProfile.name) private sellers: Model<SellerProfile>, @InjectModel(Campaign.name) private campaigns: Model<Campaign>, @InjectModel(Product.name) private products: Model<Product>, @InjectModel(Order.name) private orders: Model<Order>) {}
  async dashboard() {
    const [users, sellers, pendingSellers, products, pendingProducts, campaigns, activeCampaigns, orders] = await Promise.all([
      this.users.countDocuments(), this.sellers.countDocuments(), this.sellers.countDocuments({ verificationStatus: 'PENDING' }),
      this.products.countDocuments(), this.products.countDocuments({ status: 'PENDING_APPROVAL' }), this.campaigns.countDocuments(),
      this.campaigns.countDocuments({ status: 'ACTIVE' }), this.orders.countDocuments(),
    ]);
    return { users, sellers, pendingSellers, products, pendingProducts, campaigns, activeCampaigns, orders };
  }
  async listUsers(page = 1, limit = 20) {
    const { skip, size } = this.pagination(page, limit); const filter = {};
    const [items, total] = await Promise.all([this.users.find(filter).select('fullName email phone roles status createdAt').sort({ createdAt: -1 }).skip(skip).limit(size).lean(), this.users.countDocuments(filter)]);
    return { items, pagination: { page: Math.floor(skip / size) + 1, limit: size, total, pages: Math.ceil(total / size) } };
  }
  async updateUserStatus(id: string, status: 'ACTIVE' | 'SUSPENDED', actorId: string) {
    if (id === actorId) throw new ForbiddenException('Administrators cannot change their own account status');
    const target = await this.users.findById(id).select('roles').lean();
    if (!target) throw new NotFoundException('User not found');
    if (target.roles.some((role) => ['ADMIN', 'SUPER_ADMIN'].includes(role))) throw new ForbiddenException('Use a separate super-admin process to manage administrator accounts');
    const updated = await this.users.findByIdAndUpdate(id, { $set: { status } }, { new: true, runValidators: true }).select('fullName email roles status').lean();
    if (!updated) throw new NotFoundException('User not found');
    return updated;
  }
  async listSellers(page = 1, limit = 20, verificationStatus?: string) {
    const { skip, size } = this.pagination(page, limit); const filter = verificationStatus ? { verificationStatus } : {};
    const [items, total] = await Promise.all([this.sellers.find(filter).populate('userId', 'fullName email').sort({ createdAt: -1 }).skip(skip).limit(size).lean(), this.sellers.countDocuments(filter)]);
    return { items, pagination: { page: Math.floor(skip / size) + 1, limit: size, total, pages: Math.ceil(total / size) } };
  }
  async listCampaigns(page = 1, limit = 20, status?: string) {
    const { skip, size } = this.pagination(page, limit); const filter = status ? { status } : {};
    const [items, total] = await Promise.all([this.campaigns.find(filter).populate('productId', 'name regularPrice').populate('sellerId', 'businessName city').sort({ createdAt: -1 }).skip(skip).limit(size).lean(), this.campaigns.countDocuments(filter)]);
    return { items, pagination: { page: Math.floor(skip / size) + 1, limit: size, total, pages: Math.ceil(total / size) } };
  }
  async listOrders(page = 1, limit = 20) {
    const { skip, size } = this.pagination(page, limit); const filter = {};
    const [items, total] = await Promise.all([this.orders.find(filter).populate('userId', 'fullName email').populate('sellerId', 'businessName').sort({ createdAt: -1 }).skip(skip).limit(size).lean(), this.orders.countDocuments(filter)]);
    return { items, pagination: { page: Math.floor(skip / size) + 1, limit: size, total, pages: Math.ceil(total / size) } };
  }
  async listProducts(page = 1, limit = 20, status = 'PENDING_APPROVAL') {
    const { skip, size } = this.pagination(page, limit); const filter = { status };
    const [items, total] = await Promise.all([this.products.find(filter).populate('categoryId', 'name').populate('sellerId', 'businessName').sort({ createdAt: 1 }).skip(skip).limit(size).lean(), this.products.countDocuments(filter)]);
    return { items, pagination: { page: Math.floor(skip / size) + 1, limit: size, total, pages: Math.ceil(total / size) } };
  }
  private pagination(page: number, limit: number) { const size = Math.min(100, Math.max(1, Number(limit) || 20)); return { size, skip: (Math.max(1, Number(page) || 1) - 1) * size }; }
}
