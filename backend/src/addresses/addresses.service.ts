import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Address } from '../database/schemas/marketplace.schemas';
import { AddressDto } from './dto/address.dto';
@Injectable()
export class AddressesService {
  constructor(@InjectModel(Address.name) private addresses: Model<Address>) {}
  list(userId: string) { return this.addresses.find({ userId }).sort({ isDefault: -1, createdAt: -1 }).lean(); }
  async create(userId: string, dto: AddressDto) { const isDefault = !(await this.addresses.exists({ userId })); return this.addresses.create({ ...dto, userId, isDefault }); }
  async update(userId: string, id: string, dto: Partial<AddressDto>) { const address = await this.addresses.findOneAndUpdate({ _id: id, userId }, { $set: dto }, { new: true, runValidators: true }); if (!address) throw new NotFoundException('Address not found'); return address; }
  async setDefault(userId: string, id: string) {
    const address = await this.addresses.findOne({ _id: id, userId }); if (!address) throw new NotFoundException('Address not found');
    await this.addresses.updateMany({ userId }, { $set: { isDefault: false } }); address.isDefault = true; await address.save(); return address;
  }
  async remove(userId: string, id: string) { const address = await this.addresses.findOneAndDelete({ _id: id, userId }); if (!address) throw new NotFoundException('Address not found'); if (address.isDefault) { const next = await this.addresses.findOne({ userId }).sort({ createdAt: -1 }); if (next) { next.isDefault = true; await next.save(); } } return { message: 'Address removed' }; }
}
