import { ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Category, GroupRequest, Notification, SellerOffer, SellerProfile } from '../database/schemas/marketplace.schemas';
import { CreateGroupRequestDto } from './dto/group-request.dto';
@Injectable()
export class GroupRequestsService {
  constructor(@InjectModel(GroupRequest.name) private requests: Model<GroupRequest>, @InjectModel(Category.name) private categories: Model<Category>, @InjectModel(SellerOffer.name) private offers: Model<SellerOffer>, @InjectModel(SellerProfile.name) private sellers: Model<SellerProfile>, @InjectModel(Notification.name) private notifications: Model<Notification>) {}
  async list(page = 1, limit = 20, location?: string) {
    page = Math.max(1, Number(page) || 1); limit = Math.min(50, Math.max(1, Number(limit) || 20));
    await this.requests.updateMany({ status: 'OPEN', deadline: { $lte: new Date() } }, { $set: { status: 'EXPIRED' } });
    const filter: any = { status: 'OPEN' };
    if (location) filter.location = new RegExp(`^${this.escape(location)}$`, 'i');
    const [items, total] = await Promise.all([this.requests.find(filter).sort({ createdAt: -1 }).skip((page - 1) * limit).limit(limit).populate('categoryId', 'name slug').populate('createdBy', 'fullName').lean(), this.requests.countDocuments(filter)]);
    return { items, pagination: { page, limit, total, pages: Math.ceil(total / limit) } };
  }
  async create(userId: string, dto: CreateGroupRequestDto) {
    if (new Date(dto.deadline) <= new Date()) throw new ConflictException('Deadline must be in the future');
    if (!(await this.categories.exists({ _id: dto.categoryId, isActive: true }))) throw new NotFoundException('Active category not found');
    return this.requests.create({ ...dto, createdBy: userId, deadline: new Date(dto.deadline), participants: [userId], participantCount: 1 });
  }
  async join(id: string, userId: string) {
    const request = await this.requests.findOneAndUpdate({ _id: id, status: 'OPEN', deadline: { $gt: new Date() }, participants: { $ne: userId } }, { $addToSet: { participants: userId }, $inc: { participantCount: 1 } }, { new: true });
    if (request) return request;
    const exists = await this.requests.exists({ _id: id });
    if (!exists) throw new NotFoundException('Group request not found');
    if (await this.requests.exists({ _id: id, participants: userId })) throw new ConflictException('You have already joined this request');
    await this.requests.updateOne({ _id: id, status: 'OPEN', deadline: { $lte: new Date() } }, { $set: { status: 'EXPIRED' } });
    throw new ConflictException('This request is no longer open');
  }
  async submitOffer(requestId: string, userId: string, dto: { unitPrice: number; minimumQuantity: number; maximumQuantity: number; description: string; expiresAt: string }) {
    const seller = await this.sellers.findOne({ userId, verificationStatus: 'APPROVED' });
    if (!seller) throw new ForbiddenException('An approved seller profile is required');
    const request = await this.requests.findOne({ _id: requestId, status: 'OPEN', deadline: { $gt: new Date() } });
    if (!request) throw new NotFoundException('Open group request not found');
    if (dto.minimumQuantity > dto.maximumQuantity || request.quantity < dto.minimumQuantity || request.quantity > dto.maximumQuantity) throw new ConflictException('The offer quantity range must include the requested quantity');
    const expiresAt = new Date(dto.expiresAt);
    if (expiresAt <= new Date() || expiresAt > request.deadline) throw new ConflictException('Offer expiry must be in the future and within the request deadline');
    try {
      const offer = await this.offers.create({ groupRequestId: request._id, sellerId: seller._id, ...dto, expiresAt, status: 'PENDING' });
      await this.notifications.create({ userId: request.createdBy, title: 'A seller responded to your group request', message: `${seller.businessName} sent an offer for ${request.productName}.`, type: 'SELLER_OFFER', data: { groupRequestId: String(request._id), offerId: String(offer._id) } });
      return offer;
    }
    catch (error: any) { if (error?.code === 11000) throw new ConflictException('This seller has already responded to this request'); throw error; }
  }
  async listOffers(requestId: string, userId: string, roles: string[]) {
    const request = await this.requests.findById(requestId).select('createdBy').lean();
    if (!request) throw new NotFoundException('Group request not found');
    if (String(request.createdBy) !== userId && !roles.some((role) => ['ADMIN', 'SUPER_ADMIN'].includes(role))) throw new ForbiddenException();
    return this.offers.find({ groupRequestId: requestId, status: 'PENDING', expiresAt: { $gt: new Date() } }).populate('sellerId', 'businessName city').lean();
  }
  async acceptOffer(requestId: string, offerId: string, userId: string) {
    const request = await this.requests.findOne({ _id: requestId, createdBy: userId, status: 'OPEN', deadline: { $gt: new Date() } });
    if (!request) throw new NotFoundException('Open group request not found for this account');
    const offer = await this.offers.findOneAndUpdate({ _id: offerId, groupRequestId: requestId, status: 'PENDING', expiresAt: { $gt: new Date() } }, { $set: { status: 'ACCEPTED' } }, { new: true });
    if (!offer) throw new NotFoundException('Active seller offer not found');
    const fulfilled = await this.requests.findOneAndUpdate({ _id: requestId, createdBy: userId, status: 'OPEN', deadline: { $gt: new Date() } }, { $set: { status: 'FULFILLED', acceptedOfferId: offer._id } }, { new: true });
    if (!fulfilled) {
      const latest = await this.requests.findById(requestId).select('status deadline').lean();
      const nextStatus = latest?.status === 'OPEN' && latest.deadline > new Date() ? 'PENDING' : 'REJECTED';
      await this.offers.updateOne({ _id: offer._id, status: 'ACCEPTED' }, { $set: { status: nextStatus } });
      throw new ConflictException('Another offer has already been accepted or the request has expired');
    }
    await this.offers.updateMany({ groupRequestId: requestId, _id: { $ne: offer._id }, status: 'PENDING' }, { $set: { status: 'REJECTED' } });
    return { request: fulfilled, offer };
  }
  private escape(value: string) { return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'); }
}
