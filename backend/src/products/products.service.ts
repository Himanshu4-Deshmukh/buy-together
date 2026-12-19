import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Category, Product, SellerProfile } from '../database/schemas/marketplace.schemas';
import { CreateProductDto, UpdateProductDto } from './dto/product.dto';

@Injectable()
export class ProductsService {
  constructor(@InjectModel(Product.name) private products: Model<Product>, @InjectModel(Category.name) private categories: Model<Category>, @InjectModel(SellerProfile.name) private sellers: Model<SellerProfile>) {}
  async list(query: { categoryId?: string; search?: string; city?: string; minPrice?: number; maxPrice?: number; page?: number; limit?: number }) {
    const page = Math.max(1, Number(query.page) || 1); const limit = Math.min(50, Math.max(1, Number(query.limit) || 20));
    const filter: any = { status: 'ACTIVE' };
    if (query.categoryId) filter.categoryId = query.categoryId;
    if (query.city) filter.city = new RegExp(`^${this.escape(query.city)}$`, 'i');
    if (query.search) filter.$text = { $search: query.search };
    if (query.minPrice != null || query.maxPrice != null) filter.regularPrice = { ...(query.minPrice != null && { $gte: Number(query.minPrice) }), ...(query.maxPrice != null && { $lte: Number(query.maxPrice) }) };
    const [items, total] = await Promise.all([this.products.find(filter).select('-__v').sort({ createdAt: -1 }).skip((page - 1) * limit).limit(limit).populate('categoryId', 'name slug').populate('sellerId', 'businessName city').lean(), this.products.countDocuments(filter)]);
    return { items, pagination: { page, limit, total, pages: Math.ceil(total / limit) } };
  }
  async listPendingAdmin(query: { categoryId?: string; search?: string; city?: string; page?: number; limit?: number } = {}) {
    const page = Math.max(1, Number(query.page) || 1);
    const limit = Math.min(50, Math.max(1, Number(query.limit) || 20));
    const filter: any = { status: 'PENDING_APPROVAL' };
    if (query.categoryId) filter.categoryId = query.categoryId;
    if (query.city?.trim()) filter.city = new RegExp(`^${this.escape(query.city.trim())}$`, 'i');
    if (query.search?.trim()) {
      const pattern = new RegExp(this.escape(query.search.trim()), 'i');
      filter.$or = [{ name: pattern }, { brand: pattern }, { city: pattern }];
    }
    const [items, total] = await Promise.all([
      this.products
        .find(filter)
        .select('-__v')
        .sort({ createdAt: -1, _id: -1 })
        .skip((page - 1) * limit)
        .limit(limit)
        .populate('categoryId', 'name slug')
        .populate('sellerId', 'businessName city verificationStatus')
        .lean(),
      this.products.countDocuments(filter),
    ]);
    return { items, pagination: { page, limit, total, pages: Math.ceil(total / limit) } };
  }
  async showrooms(query: { city?: string; page?: number; limit?: number }) {
    const page = Math.max(1, Number(query.page) || 1);
    const limit = Math.min(50, Math.max(1, Number(query.limit) || 20));
    const filter: any = { verificationStatus: 'APPROVED' };
    if (query.city) filter.city = new RegExp(`^${this.escape(query.city)}$`, 'i');
    const [sellers, total] = await Promise.all([
      this.sellers.find(filter).select('businessName businessType businessAddress city state pincode').sort({ businessName: 1 }).skip((page - 1) * limit).limit(limit).lean(),
      this.sellers.countDocuments(filter),
    ]);
    const items = await Promise.all(sellers.map(async (seller: any) => ({
      ...seller,
      activeProductCount: await this.products.countDocuments({ sellerId: seller._id, status: 'ACTIVE' }),
    })));
    return { items, pagination: { page, limit, total, pages: Math.ceil(total / limit) } };
  }
  async get(id: string) { const product = await this.products.findOne({ _id: id, status: 'ACTIVE' }).populate('categoryId', 'name slug').populate('sellerId', 'businessName city verificationStatus').lean(); if (!product) throw new NotFoundException('Product not found'); return product; }
  async create(userId: string, dto: CreateProductDto) {
    const seller = await this.sellers.findOne({ userId, verificationStatus: 'APPROVED' });
    if (!seller) throw new ForbiddenException('An approved seller profile is required to create products');
    if (!(await this.categories.exists({ _id: dto.categoryId, isActive: true }))) throw new NotFoundException('Active category not found');
    const slug = `${dto.name.toLowerCase().trim().replace(/[^a-z0-9]+/g, '-')}-${Date.now().toString(36)}`;
    return this.products.create({ ...dto, sellerId: seller._id, slug, status: 'PENDING_APPROVAL' });
  }
  async assertSellerCanUpload(userId: string) {
    if (!(await this.sellers.exists({ userId, verificationStatus: 'APPROVED' }))) throw new ForbiddenException('An approved seller profile is required');
  }
  async review(id: string, approved: boolean) {
    const product = await this.products.findOneAndUpdate({ _id: id, status: 'PENDING_APPROVAL' }, { $set: { status: approved ? 'ACTIVE' : 'REJECTED' } }, { new: true });
    if (!product) throw new NotFoundException('Pending product not found');
    return product;
  }
  async updateOwn(userId: string, id: string, update: UpdateProductDto) {
    const seller = await this.sellers.findOne({ userId, verificationStatus: 'APPROVED' });
    if (!seller) throw new ForbiddenException('An approved seller profile is required');
    if (update.categoryId && !(await this.categories.exists({ _id: update.categoryId, isActive: true }))) throw new NotFoundException('Active category not found');
    const product = await this.products.findOneAndUpdate({ _id: id, sellerId: seller._id }, { $set: update }, { new: true, runValidators: true });
    if (!product) throw new NotFoundException('Seller product not found');
    return product;
  }
  async setAvailability(userId: string, id: string, active: boolean) {
    const seller = await this.sellers.findOne({ userId, verificationStatus: 'APPROVED' });
    if (!seller) throw new ForbiddenException('An approved seller profile is required');
    const product = await this.products.findOneAndUpdate({ _id: id, sellerId: seller._id, status: { $in: ['ACTIVE', 'INACTIVE'] } }, { $set: { status: active ? 'ACTIVE' : 'INACTIVE' } }, { new: true });
    if (!product) throw new NotFoundException('Active seller product not found');
    return product;
  }
  private escape(value: string) { return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'); }
}