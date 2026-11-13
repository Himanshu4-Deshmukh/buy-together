import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Category } from '../database/schemas/marketplace.schemas';
@Injectable()
export class CategoriesService {
  constructor(@InjectModel(Category.name) private categories: Model<Category>) {}
  list() { return this.categories.find({ isActive: true }).sort({ sortOrder: 1, name: 1 }).lean(); }
  listAll() { return this.categories.find().sort({ sortOrder: 1, name: 1 }).lean(); }
  async get(id: string) { const category = await this.categories.findOne({ _id: id, isActive: true }).lean(); if (!category) throw new NotFoundException('Category not found'); return category; }
  async create(input: { name: string; description?: string; image?: string }) {
    const slug = input.name.toLowerCase().trim().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
    try { return await this.categories.create({ ...input, slug, isActive: true }); }
    catch (error: any) { if (error?.code === 11000) throw new ConflictException('Category already exists'); throw error; }
  }
  async setActive(id: string, isActive: boolean) {
    const category = await this.categories.findByIdAndUpdate(id, { $set: { isActive } }, { new: true });
    if (!category) throw new NotFoundException('Category not found');
    return category;
  }
}
