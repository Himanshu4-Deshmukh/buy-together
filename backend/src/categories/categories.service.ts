import { BadRequestException, ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Category } from '../database/schemas/marketplace.schemas';
import { AdminAuditService } from '../admin/admin-audit.service';
@Injectable()
export class CategoriesService {
  constructor(
    @InjectModel(Category.name) private categories: Model<Category>,
    private readonly audit: AdminAuditService,
  ) {}
  async list() {
    const items = await this.categories.find({ isActive: true }).sort({ sortOrder: 1, name: 1 }).lean();
    return items.map(presentCategory);
  }
  async listAll(page = 1, limit = 20) {
    const size = Math.min(50, Math.max(1, Number(limit) || 20));
    const currentPage = Math.max(1, Number(page) || 1);
    const [items, total] = await Promise.all([
      this.categories.find().sort({ sortOrder: 1, name: 1 }).skip((currentPage - 1) * size).limit(size).lean(),
      this.categories.countDocuments(),
    ]);
    return { items: items.map(presentCategory), pagination: { page: currentPage, limit: size, total, pages: Math.ceil(total / size) } };
  }
  async get(id: string) { const category = await this.categories.findOne({ _id: id, isActive: true }).lean(); if (!category) throw new NotFoundException('Category not found'); return presentCategory(category); }
  async create(input: { name: string; description?: string; kind?: string; sortOrder?: number }, adminId: string) {
    const slug = input.name.toLowerCase().trim().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
    if (!slug) throw new BadRequestException('Category name must contain letters or numbers');
    try {
      const category = await this.categories.create({ ...input, slug, isActive: true });
      await this.audit.write(adminId, 'CATEGORY_CREATED', 'CATEGORY', String(category._id), category.name);
      return category;
    } catch (error: any) { if (error?.code === 11000) throw new ConflictException('Category already exists'); throw error; }
  }
  async setActive(id: string, isActive: boolean) {
    const category = await this.categories.findByIdAndUpdate(id, { $set: { isActive } }, { new: true });
    if (!category) throw new NotFoundException('Category not found');
    return category;
  }
}

function presentCategory(category: any) {
  return category?.slug === 'property-buying'
    ? { ...category, name: 'Properties' }
    : category;
}
