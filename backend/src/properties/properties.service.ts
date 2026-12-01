import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { FilterQuery, Model, Types } from 'mongoose';
import { Property, PropertyStatus, PropertyType } from '../database/schemas/marketplace.schemas';
import { AdminPropertyListQueryDto, CreatePropertyDto, PropertyListQueryDto, UpdatePropertyDto } from './dto/property.dto';
import { AdminAuditService } from '../admin/admin-audit.service';

@Injectable()
export class PropertiesService {
  constructor(
    @InjectModel(Property.name) private readonly properties: Model<Property>,
    private readonly audit: AdminAuditService,
  ) {}

  async listPublic(query: PropertyListQueryDto) {
    const page = Math.max(1, Number(query.page) || 1);
    const limit = Math.min(50, Math.max(1, Number(query.limit) || 20));
    const filter: FilterQuery<Property> = { status: PropertyStatus.PUBLISHED };
    if (query.type) filter.type = query.type;
    if (query.city?.trim()) filter.city = new RegExp(`^${escapeRegex(query.city.trim())}$`, 'i');
    if (query.q?.trim()) {
      const search = new RegExp(escapeRegex(query.q.trim()), 'i');
      filter.$or = [{ title: search }, { locality: search }];
    }
    if (query.minPrice != null || query.maxPrice != null) {
      filter.priceInr = {
        ...(query.minPrice != null && { $gte: query.minPrice }),
        ...(query.maxPrice != null && { $lte: query.maxPrice }),
      };
    }
    if (query.featured === true) filter.isFeatured = true;
    const sort = query.sort === 'priceAsc'
      ? { priceInr: 1, _id: 1 }
      : query.sort === 'priceDesc'
        ? { priceInr: -1, _id: -1 }
        : { createdAt: -1, _id: -1 };
    return this.paginate(filter, page, limit, sort);
  }

  async getPublic(id: string) {
    const property = await this.properties.findOne({ _id: validId(id), status: PropertyStatus.PUBLISHED }).lean();
    if (!property) throw new NotFoundException('Property not found');
    return property;
  }

  async listAdmin(query: AdminPropertyListQueryDto) {
    const page = Math.max(1, Number(query.page) || 1);
    const limit = Math.min(50, Math.max(1, Number(query.limit) || 20));
    const filter: FilterQuery<Property> = {};
    if (query.status) filter.status = query.status;
    if (query.type) filter.type = query.type;
    if (query.city?.trim()) filter.city = new RegExp(`^${escapeRegex(query.city.trim())}$`, 'i');
    if (query.q?.trim()) {
      const search = new RegExp(escapeRegex(query.q.trim()), 'i');
      filter.$or = [{ title: search }, { locality: search }];
    }
    return this.paginate(filter, page, limit, { createdAt: -1, _id: -1 });
  }

  async create(dto: CreatePropertyDto, userId: string) {
    this.validateBedrooms(dto.type, dto.bedrooms);
    return this.properties.create({ ...dto, createdBy: new Types.ObjectId(userId) });
  }

  async update(id: string, dto: UpdatePropertyDto) {
    const property = await this.properties.findById(validId(id));
    if (!property) throw new NotFoundException('Property not found');
    const type = dto.type ?? property.type;
    this.validateBedrooms(type, dto.bedrooms);
    const update: any = { $set: { ...dto } };
    if (type === PropertyType.PLOT) update.$unset = { bedrooms: 1 };
    const updated = await this.properties.findByIdAndUpdate(
      property._id,
      update,
      { new: true, runValidators: true },
    ).lean();
    return updated;
  }

  async delete(id: string, adminId: string) {
    const property = await this.properties.findByIdAndDelete(validId(id)).lean();
    if (!property) throw new NotFoundException('Property not found');
    await this.audit.write(adminId, 'PROPERTY_DELETED', 'PROPERTY', String(property._id), property.title);
    return property;
  }

  async addImage(id: string, imageUrl: string) {
    const propertyId = validId(id);
    const updated = await this.properties.findOneAndUpdate(
      {
        _id: propertyId,
        $expr: { $lt: [{ $size: { $ifNull: ['$images', []] } }, 5] },
      },
      { $push: { images: imageUrl } },
      { new: true, runValidators: true },
    ).lean();
    if (updated) return updated;
    if (!(await this.properties.exists({ _id: propertyId }))) throw new NotFoundException('Property not found');
    throw new BadRequestException('A property can have at most 5 images');
  }

  async removeImage(id: string, imageUrl: string) {
    const updated = await this.properties.findOneAndUpdate(
      { _id: validId(id), images: imageUrl },
      { $pull: { images: imageUrl } },
      { new: true },
    ).lean();
    if (updated) return updated;
    if (!(await this.properties.exists({ _id: validId(id) }))) throw new NotFoundException('Property not found');
    throw new NotFoundException('Property image not found');
  }

  private async paginate(filter: FilterQuery<Property>, page: number, limit: number, sort: any) {
    const skip = (page - 1) * limit;
    const [items, total] = await Promise.all([
      this.properties.find(filter).sort(sort).skip(skip).limit(limit).lean(),
      this.properties.countDocuments(filter),
    ]);
    return { items, pagination: { page, limit, total, pages: Math.ceil(total / limit) } };
  }

  private validateBedrooms(type: PropertyType, bedrooms?: number) {
    if (type === PropertyType.PLOT && bedrooms != null) {
      throw new BadRequestException('Bedrooms can only be set for flat listings');
    }
  }
}

function validId(id: string) {
  if (!Types.ObjectId.isValid(id)) throw new NotFoundException('Property not found');
  return new Types.ObjectId(id);
}

function escapeRegex(value: string) {
  return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}
