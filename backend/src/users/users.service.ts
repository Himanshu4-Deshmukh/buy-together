import { Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Booking, Product, User, UserDocument } from '../database/schemas/marketplace.schemas';
import { presentBooking } from '../bookings/booking-public.util';
import { SlotsService } from '../slots/slots.service';
import { CloudinaryService } from '../cloudinary/cloudinary.service';

@Injectable()
export class UsersService {
  constructor(
    @InjectModel(User.name) private users: Model<UserDocument>,
    @InjectModel(Booking.name) private bookings: Model<Booking>,
    @InjectModel(Product.name) private products: Model<Product>,
    private readonly slotsService: SlotsService,
    private readonly cloudinary: CloudinaryService,
  ) {}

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

  async updateProfileImage(userId: string, file: Express.Multer.File): Promise<{ profileImage: string; public_id: string }> {
    try {
      const result = await this.cloudinary.uploadImage(file, 'buy-together/profiles');
      await this.users.findByIdAndUpdate(userId, { $set: { profileImage: result.secure_url, profileImagePublicId: result.public_id } }, { new: true });
      return { profileImage: result.secure_url, public_id: result.public_id };
    } catch (error) {
      throw new Error('Failed to upload profile image to Cloudinary');
    }
  }

  async getSlots(userId: string, limit?: string, cursor?: string) {
    const slotPage = await this.slotsService.mine(userId, limit ?? 50, cursor);
    const bookingRows = await this.bookings.find({ userId }).sort({ createdAt: -1 }).populate('categoryId', 'name slug').populate('slotId', 'city deadline status productName brandModel').lean();
    return { ...slotPage, slots: slotPage.items, bookings: bookingRows.map(presentBooking) };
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