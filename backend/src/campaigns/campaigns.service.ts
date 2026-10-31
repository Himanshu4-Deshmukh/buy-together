import { ConflictException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { Campaign, CampaignMember, CampaignStatus, Notification, Order, Product, SellerProfile } from '../database/schemas/marketplace.schemas';
import { CreateCampaignDto } from './dto/campaign.dto';
import { selectPriceTier } from './price-tier.util';

@Injectable()
export class CampaignsService {
  constructor(
    @InjectModel(Campaign.name) private campaigns: Model<Campaign>,
    @InjectModel(CampaignMember.name) private members: Model<CampaignMember>,
    @InjectModel(Notification.name) private notifications: Model<Notification>,
    @InjectModel(Order.name) private orders: Model<Order>,
    @InjectModel(Product.name) private products: Model<Product>,
    @InjectModel(SellerProfile.name) private sellers: Model<SellerProfile>,
  ) {}

  async list(page = 1, limit = 20, productId?: string, location?: string) {
    page = Math.max(1, Number(page) || 1); limit = Math.min(50, Math.max(1, Number(limit) || 20));
    await this.campaigns.updateMany({ status: CampaignStatus.ACTIVE, deadline: { $lte: new Date() } }, { $set: { status: CampaignStatus.EXPIRED } });
    const filter: any = { status: { $in: [CampaignStatus.ACTIVE, CampaignStatus.QUALIFIED, CampaignStatus.CHECKOUT] } };
    if (productId) filter.productId = productId;
    if (location) filter.location = new RegExp(`^${this.escape(location)}$`, 'i');
    const [items, total] = await Promise.all([this.campaigns.find(filter).sort({ deadline: 1 }).skip((page - 1) * limit).limit(limit).populate('productId').populate('sellerId', 'businessName city').lean(), this.campaigns.countDocuments(filter)]);
    const enriched = items.map((campaign: any) => {
      const tiers = [...(campaign.priceTiers ?? [])].sort((a: any, b: any) => a.buyers - b.buyers);
      const tier = selectPriceTier(tiers, campaign.currentEligibleBuyers);
      return { ...campaign, currentUnitPrice: campaign.lockedUnitPrice ?? tier?.unitPrice ?? null, priceAppliesAt: campaign.lockedUnitPrice != null ? campaign.currentEligibleBuyers : tier?.buyers ?? null, remainingBuyers: Math.max(0, campaign.maximumBuyers - campaign.currentEligibleBuyers) };
    });
    return { items: enriched, pagination: { page, limit, total, pages: Math.ceil(total / limit) } };
  }
  async get(id: string) {
    const campaign: any = await this.campaigns.findById(id).populate('productId').populate('sellerId', 'businessName city verificationStatus').lean();
    if (!campaign) throw new NotFoundException('Campaign not found');
    if (campaign.status === CampaignStatus.ACTIVE && campaign.deadline <= new Date()) {
      await this.campaigns.updateOne({ _id: id, status: CampaignStatus.ACTIVE }, { $set: { status: CampaignStatus.EXPIRED } });
      campaign.status = CampaignStatus.EXPIRED;
    }
    if ([CampaignStatus.QUALIFIED, CampaignStatus.CHECKOUT].includes(campaign.status) && campaign.lockedUnitPrice != null) {
      await this.createIndividualOrders(campaign);
    }
    const tiers = [...(campaign.priceTiers as any[])].sort((a, b) => a.buyers - b.buyers);
    const applicableTier = campaign.lockedUnitPrice != null
      ? null
      : selectPriceTier(tiers, campaign.currentEligibleBuyers);
    return {
      ...campaign,
      currentUnitPrice: campaign.lockedUnitPrice ?? applicableTier?.unitPrice ?? null,
      priceAppliesAt: campaign.lockedUnitPrice != null ? campaign.currentEligibleBuyers : applicableTier?.buyers ?? null,
      remainingBuyers: Math.max(0, campaign.maximumBuyers - campaign.currentEligibleBuyers),
    };
  }
  async create(userId: string, dto: CreateCampaignDto) {
    const seller = await this.sellers.findOne({ userId, verificationStatus: 'APPROVED' });
    if (!seller) throw new ForbiddenException('An approved seller profile is required');
    const product = await this.products.findOne({ _id: dto.productId, sellerId: seller._id, status: 'ACTIVE' });
    if (!product) throw new NotFoundException('Active product not found for this seller');
    if (dto.maximumBuyers < dto.minimumBuyers) throw new ConflictException('Maximum buyers must be at least the minimum buyers');
    const tiers = [...dto.priceTiers].sort((a, b) => a.buyers - b.buyers);
    if (tiers.some((tier, i) => tier.buyers > dto.maximumBuyers || tier.unitPrice > product.regularPrice || (i > 0 && (tier.buyers <= tiers[i - 1].buyers || tier.unitPrice > tiers[i - 1].unitPrice)))) throw new ConflictException('Price tiers must be ordered by buyer count, within campaign capacity, and never exceed the prior tier price or regular price');
    if (tiers[0].buyers > dto.minimumBuyers) throw new ConflictException('A price tier must apply at the minimum buyer count');
    if (new Date(dto.deadline) <= new Date()) throw new ConflictException('Campaign deadline must be in the future');
    return this.campaigns.create({ ...dto, sellerId: seller._id, deadline: new Date(dto.deadline), priceTiers: tiers, status: CampaignStatus.PENDING_APPROVAL });
  }
  async approve(id: string, approved: boolean) {
    const status = approved ? CampaignStatus.ACTIVE : CampaignStatus.CANCELLED;
    const campaign = await this.campaigns.findOneAndUpdate({ _id: id, status: CampaignStatus.PENDING_APPROVAL }, { $set: { status } }, { new: true });
    if (!campaign) throw new NotFoundException('Pending campaign not found');
    if (approved && campaign.deadline <= new Date()) { campaign.status = CampaignStatus.EXPIRED; await campaign.save(); }
    return campaign;
  }
  async suspend(id: string) {
    const campaign = await this.campaigns.findOneAndUpdate({ _id: id, status: { $in: [CampaignStatus.ACTIVE, CampaignStatus.PENDING_APPROVAL] } }, { $set: { status: CampaignStatus.CANCELLED } }, { new: true });
    if (!campaign) throw new NotFoundException('Campaign cannot be suspended in its current state');
    return campaign;
  }
  async join(campaignId: string, userId: string, quantity: number) {
    if (quantity !== 1) throw new ConflictException('The MVP allows one unit per customer per campaign');
    const session = await this.campaigns.db.startSession();
    try {
      let membership: any;
      try {
        await session.withTransaction(async () => { membership = await this.performJoin(campaignId, userId, session); });
      } catch (error: any) {
        // Mongo standalone deployments do not support transactions. The fallback
        // still uses unique membership indexes and conditional atomic counters.
        if (error?.code === 20 || /replica set|transactions are not supported/i.test(error?.message ?? '')) {
          membership = await this.performJoin(campaignId, userId);
        } else if (error?.code === 11000) {
          throw new ConflictException('You have already joined this campaign');
        } else throw error;
      }
      return { membership, campaign: await this.get(campaignId) };
    } finally { await session.endSession(); }
  }

  private async performJoin(campaignId: string, userId: string, session?: any) {
    const now = new Date();
    const campaign = await this.campaigns.findById(campaignId).session(session ?? null);
    if (!campaign) throw new NotFoundException('Campaign not found');
    if (campaign.status === CampaignStatus.ACTIVE && campaign.deadline <= now) {
      await this.campaigns.updateOne({ _id: campaignId, status: CampaignStatus.ACTIVE }, { $set: { status: CampaignStatus.EXPIRED } });
      throw new ConflictException('Campaign has expired');
    }
    if (campaign.status !== CampaignStatus.ACTIVE) throw new ConflictException('Campaign is not accepting participants');
    let member: any;
    try {
      const created = await this.members.create([{ campaignId, userId, quantity: 1, membershipStatus: 'ELIGIBLE', joinedAt: now }], session ? { session } : {});
      member = created[0];
    } catch (error: any) { if (error?.code === 11000) throw new ConflictException('You have already joined this campaign'); throw error; }
    const changed: any = await this.campaigns.findOneAndUpdate(
      { _id: campaignId, status: CampaignStatus.ACTIVE, deadline: { $gt: now }, currentEligibleBuyers: { $lt: campaign.maximumBuyers } },
      { $inc: { currentEligibleBuyers: 1 } }, { new: true, includeResultMetadata: false, ...(session && { session }) },
    );
    if (!changed) {
      await this.members.deleteOne({ _id: member._id }, session ? { session } : {});
      throw new ConflictException('Campaign is full or no longer accepting participants');
    }
    const seller = await this.sellers.findById(changed.sellerId).select('userId').session(session ?? null).lean();
    if (seller) await this.notifications.create([{ userId: seller.userId, title: 'A customer joined your campaign', message: `A customer joined “${changed.title}”.`, type: 'CAMPAIGN_MEMBER_JOINED', data: { campaignId: String(changed._id) } }], session ? { session } : {});
    if (changed.currentEligibleBuyers >= changed.minimumBuyers) {
      const qualified: any = await this.campaigns.findOneAndUpdate(
        { _id: campaignId, status: CampaignStatus.ACTIVE, currentEligibleBuyers: { $gte: changed.minimumBuyers } },
        { $set: { status: CampaignStatus.QUALIFIED, qualifiedAt: now } }, { new: true, includeResultMetadata: false, ...(session && { session }) },
      );
      if (qualified) {
        const unitPrice = selectPriceTier(qualified.priceTiers as any[], qualified.currentEligibleBuyers)?.unitPrice;
        if (unitPrice == null) throw new ConflictException('No valid price tier applies to the qualified group');
        qualified.lockedUnitPrice = unitPrice;
        await qualified.save(session ? { session } : undefined);
        await this.createIndividualOrders(qualified, session);
        const participants = await this.members.find({ campaignId: qualified._id }).select('userId').session(session ?? null).lean();
        if (participants.length) await this.notifications.create(participants.map((row: any) => ({ userId: row.userId, title: 'Your group deal is unlocked', message: `${qualified.title} qualified. Confirm your individual order to continue.`, type: 'CAMPAIGN_QUALIFIED', data: { campaignId: String(qualified._id) } })), session ? { session } : {});
      }
    }
    return member;
  }
  async participants(campaignId: string, userId: string, roles: string[]) {
    const campaign = await this.campaigns.findById(campaignId);
    if (!campaign) throw new NotFoundException('Campaign not found');
    const owner = await this.sellers.findOne({ _id: campaign.sellerId, userId });
    if (!owner && !roles.some((r) => ['ADMIN', 'SUPER_ADMIN'].includes(r))) throw new ForbiddenException();
    return this.members.find({ campaignId, membershipStatus: 'ELIGIBLE' }).select('userId quantity joinedAt').populate('userId', 'fullName').lean();
  }
  private async createIndividualOrders(campaign: any, session?: any) {
    const sellerId = campaign.sellerId?._id ?? campaign.sellerId;
    const members = await this.members.find({ campaignId: campaign._id, membershipStatus: 'ELIGIBLE' }).select('userId quantity').session(session ?? null).lean();
    if (!members.length) return;
    await this.orders.bulkWrite(members.map((member: any) => ({ updateOne: { filter: { campaignId: campaign._id, userId: member.userId }, update: { $setOnInsert: { campaignId: campaign._id, userId: member.userId, sellerId, quantity: member.quantity, unitPrice: campaign.lockedUnitPrice, totalAmount: campaign.lockedUnitPrice * member.quantity, orderStatus: 'PENDING_CONFIRMATION', paymentStatus: 'NOT_REQUIRED' } }, upsert: true } })), { ordered: false, ...(session && { session }) });
    await this.members.updateMany({ campaignId: campaign._id, membershipStatus: 'ELIGIBLE' }, { $set: { membershipStatus: 'ORDERED' } }, session ? { session } : {});
  }
  private escape(value: string) { return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&'); }
}
