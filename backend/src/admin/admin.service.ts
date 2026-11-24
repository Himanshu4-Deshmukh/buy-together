import { ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Booking, Product, SellerProfile, Slot, User } from '../database/schemas/marketplace.schemas';
import { presentBooking } from '../bookings/booking-public.util';
import { presentSlot } from '../slots/slot-public.util';
@Injectable()
export class AdminService {
  constructor(@InjectModel(User.name) private users: Model<User>, @InjectModel(SellerProfile.name) private sellers: Model<SellerProfile>, @InjectModel(Slot.name) private slots: Model<Slot>, @InjectModel(Product.name) private products: Model<Product>, @InjectModel(Booking.name) private bookings: Model<Booking>) {}
  async dashboard() {
    const [users, sellers, pendingSellers, products, pendingProducts, slots, openSlots, bookings] = await Promise.all([
      this.users.countDocuments(), this.sellers.countDocuments(), this.sellers.countDocuments({ verificationStatus: 'PENDING' }),
      this.products.countDocuments(), this.products.countDocuments({ status: 'PENDING_APPROVAL' }), this.slots.countDocuments(),
      this.slots.countDocuments({ status: 'OPEN' }), this.bookings.countDocuments(),
    ]);
    return { users, sellers, pendingSellers, products, pendingProducts, slots, openSlots, bookings };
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
  async listSlots(page = 1, limit = 20, status?: string) {
    const { skip, size } = this.pagination(page, limit); const filter = status ? { status } : {};
    const [items, total] = await Promise.all([this.slots.find(filter).populate('categoryId', 'name').populate('creatorId', 'fullName email').sort({ createdAt: -1 }).skip(skip).limit(size).lean(), this.slots.countDocuments(filter)]);
    return { items: items.map(presentSlot), pagination: { page: Math.floor(skip / size) + 1, limit: size, total, pages: Math.ceil(total / size) } };
  }
  async listBookings(page = 1, limit = 20) {
    const { skip, size } = this.pagination(page, limit); const filter = {};
    const [items, total] = await Promise.all([this.bookings.find(filter).populate('userId', 'fullName email').populate('categoryId', 'name').sort({ createdAt: -1 }).skip(skip).limit(size).lean(), this.bookings.countDocuments(filter)]);
    return { items: items.map(presentBooking), pagination: { page: Math.floor(skip / size) + 1, limit: size, total, pages: Math.ceil(total / size) } };
  }
  async listProducts(page = 1, limit = 20, status = 'PENDING_APPROVAL') {
    const { skip, size } = this.pagination(page, limit); const filter = { status };
    const [items, total] = await Promise.all([this.products.find(filter).populate('categoryId', 'name').populate('sellerId', 'businessName').sort({ createdAt: 1 }).skip(skip).limit(size).lean(), this.products.countDocuments(filter)]);
    return { items, pagination: { page: Math.floor(skip / size) + 1, limit: size, total, pages: Math.ceil(total / size) } };
  }
  private pagination(page: number, limit: number) { const size = Math.min(100, Math.max(1, Number(limit) || 20)); return { size, skip: (Math.max(1, Number(page) || 1) - 1) * size }; }
}
