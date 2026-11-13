import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument, Schema as MongooseSchema, Types } from 'mongoose';

export type UserDocument = HydratedDocument<User>;
export enum Role { CUSTOMER = 'CUSTOMER', SELLER = 'SELLER', ADMIN = 'ADMIN', SUPER_ADMIN = 'SUPER_ADMIN' }
export enum CampaignStatus { DRAFT = 'DRAFT', PENDING_APPROVAL = 'PENDING_APPROVAL', ACTIVE = 'ACTIVE', QUALIFIED = 'QUALIFIED', CHECKOUT = 'CHECKOUT', COMPLETED = 'COMPLETED', EXPIRED = 'EXPIRED', CANCELLED = 'CANCELLED' }

@Schema({ timestamps: true, collection: 'users' })
export class User {
  @Prop({ required: true, trim: true, maxlength: 100 }) fullName: string;
  @Prop({ required: true, lowercase: true, trim: true, unique: true, index: true }) email: string;
  @Prop({ select: false, required: true }) passwordHash: string;
  @Prop({ select: false }) refreshTokenHash?: string;
  @Prop({ select: false }) passwordResetTokenHash?: string;
  @Prop({ select: false }) passwordResetExpiresAt?: Date;
  @Prop({ enum: Role, type: [String], default: [Role.CUSTOMER] }) roles: Role[];
  @Prop({ enum: ['ACTIVE', 'SUSPENDED'], default: 'ACTIVE' }) status: string;
  @Prop() phone?: string;
  @Prop() profileImage?: string;
  @Prop({ type: [{ type: MongooseSchema.Types.ObjectId, ref: 'Product' }], default: [] }) wishlist: Types.ObjectId[];
}
export const UserSchema = SchemaFactory.createForClass(User);

@Schema({ timestamps: true, collection: 'seller_profiles' })
export class SellerProfile {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, unique: true, index: true }) userId: Types.ObjectId;
  @Prop({ required: true, trim: true }) businessName: string;
  @Prop({ required: true }) businessType: string;
  @Prop({ required: true }) businessAddress: string;
  @Prop({ required: true, index: true }) city: string;
  @Prop({ required: true }) state: string;
  @Prop({ required: true }) pincode: string;
  @Prop() gstNumber?: string;
  @Prop({ enum: ['PENDING', 'APPROVED', 'REJECTED'], default: 'PENDING', index: true }) verificationStatus: string;
  @Prop({ type: [String], default: [] }) documents: string[];
}
export const SellerProfileSchema = SchemaFactory.createForClass(SellerProfile);

@Schema({ timestamps: true, collection: 'categories' })
export class Category {
  @Prop({ required: true, trim: true }) name: string;
  @Prop({ required: true, unique: true, lowercase: true, index: true }) slug: string;
  @Prop() description?: string;
  @Prop() image?: string;
  @Prop({ default: 0, index: true }) sortOrder: number;
  @Prop({ default: true, index: true }) isActive: boolean;
}
export const CategorySchema = SchemaFactory.createForClass(Category);

@Schema({ timestamps: true, collection: 'products' })
export class Product {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: SellerProfile.name, required: true, index: true }) sellerId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Category.name, required: true, index: true }) categoryId: Types.ObjectId;
  @Prop({ required: true, trim: true, index: 'text' }) name: string;
  @Prop({ required: true, lowercase: true, index: true }) slug: string;
  @Prop({ required: true }) description: string;
  @Prop() brand?: string;
  @Prop({ type: [String], default: [] }) images: string[];
  @Prop({ type: MongooseSchema.Types.Mixed, default: {} }) specifications: Record<string, unknown>;
  @Prop({ required: true, min: 0 }) regularPrice: number;
  @Prop({ default: 0, min: 0 }) stockQuantity: number;
  @Prop({ required: true, index: true }) city: string;
  @Prop({ enum: ['PENDING_APPROVAL', 'ACTIVE', 'REJECTED', 'INACTIVE'], default: 'PENDING_APPROVAL', index: true }) status: string;
}
export const ProductSchema = SchemaFactory.createForClass(Product);
ProductSchema.index({ categoryId: 1, status: 1, regularPrice: 1 });
ProductSchema.index({ sellerId: 1, status: 1 });

@Schema({ _id: false })
export class PriceTier {
  @Prop({ required: true, min: 1 }) buyers: number;
  @Prop({ required: true, min: 0 }) unitPrice: number;
}
export const PriceTierSchema = SchemaFactory.createForClass(PriceTier);

@Schema({ timestamps: true, collection: 'campaigns' })
export class Campaign {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: SellerProfile.name, required: true, index: true }) sellerId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Product.name, required: true, index: true }) productId: Types.ObjectId;
  @Prop({ required: true, trim: true }) title: string;
  @Prop({ required: true }) description: string;
  @Prop({ required: true, min: 1 }) minimumBuyers: number;
  @Prop({ required: true, min: 1 }) maximumBuyers: number;
  @Prop({ default: 0, min: 0 }) currentEligibleBuyers: number;
  @Prop({ type: [PriceTierSchema], required: true }) priceTiers: PriceTier[];
  @Prop({ required: true, index: true }) deadline: Date;
  @Prop({ required: true }) location: string;
  @Prop() termsAndConditions?: string;
  @Prop({ enum: CampaignStatus, default: CampaignStatus.DRAFT, index: true }) status: CampaignStatus;
  @Prop() qualifiedAt?: Date;
  @Prop() lockedUnitPrice?: number;
}
export const CampaignSchema = SchemaFactory.createForClass(Campaign);
CampaignSchema.index({ status: 1, deadline: 1 });
CampaignSchema.index({ productId: 1, status: 1 });

@Schema({ timestamps: true, collection: 'campaign_members' })
export class CampaignMember {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Campaign.name, required: true }) campaignId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true }) userId: Types.ObjectId;
  @Prop({ default: 1, min: 1 }) quantity: number;
  @Prop({ enum: ['ELIGIBLE', 'CANCELLED', 'ORDERED'], default: 'ELIGIBLE', index: true }) membershipStatus: string;
  @Prop({ default: Date.now }) joinedAt: Date;
}
export const CampaignMemberSchema = SchemaFactory.createForClass(CampaignMember);
CampaignMemberSchema.index({ campaignId: 1, userId: 1 }, { unique: true });
CampaignMemberSchema.index({ campaignId: 1, membershipStatus: 1 });

@Schema({ timestamps: true, collection: 'group_requests' })
export class GroupRequest {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) createdBy: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Category.name, required: true, index: true }) categoryId: Types.ObjectId;
  @Prop({ required: true }) productName: string;
  @Prop() brand?: string;
  @Prop({ required: true, min: 1 }) quantity: number;
  @Prop({ required: true, min: 0 }) targetPrice: number;
  @Prop({ required: true, index: true }) location: string;
  @Prop({ required: true, index: true }) deadline: Date;
  @Prop({ maxlength: 2000 }) description?: string;
  @Prop({ enum: ['OPEN', 'FULFILLED', 'EXPIRED', 'CANCELLED'], default: 'OPEN', index: true }) status: string;
  @Prop({ default: 1, min: 1 }) participantCount: number;
  @Prop({ type: [MongooseSchema.Types.ObjectId], ref: User.name, default: [] }) participants: Types.ObjectId[];
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: 'SellerOffer' }) acceptedOfferId?: Types.ObjectId;
}
export const GroupRequestSchema = SchemaFactory.createForClass(GroupRequest);
GroupRequestSchema.index({ categoryId: 1, status: 1, deadline: 1 });

@Schema({ timestamps: true, collection: 'seller_offers' })
export class SellerOffer {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: GroupRequest.name, required: true, index: true }) groupRequestId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: SellerProfile.name, required: true, index: true }) sellerId: Types.ObjectId;
  @Prop({ required: true, min: 0 }) unitPrice: number;
  @Prop({ required: true, min: 1 }) minimumQuantity: number;
  @Prop({ required: true, min: 1 }) maximumQuantity: number;
  @Prop({ required: true }) description: string;
  @Prop({ required: true, index: true }) expiresAt: Date;
  @Prop({ enum: ['PENDING', 'ACCEPTED', 'REJECTED', 'EXPIRED'], default: 'PENDING' }) status: string;
}
export const SellerOfferSchema = SchemaFactory.createForClass(SellerOffer);
SellerOfferSchema.index({ groupRequestId: 1, sellerId: 1 }, { unique: true });

@Schema({ timestamps: true, collection: 'orders' })
export class Order {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Campaign.name, required: true, index: true }) campaignId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) userId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: SellerProfile.name, required: true, index: true }) sellerId: Types.ObjectId;
  @Prop({ required: true, min: 1 }) quantity: number;
  @Prop({ required: true, min: 0 }) unitPrice: number;
  @Prop({ required: true, min: 0 }) totalAmount: number;
  @Prop({ enum: ['PENDING_CONFIRMATION', 'CONFIRMED', 'PROCESSING', 'COMPLETED', 'CANCELLED'], default: 'PENDING_CONFIRMATION', index: true }) orderStatus: string;
  @Prop({ enum: ['NOT_REQUIRED', 'PENDING', 'PAID', 'REFUNDED', 'FAILED'], default: 'NOT_REQUIRED' }) paymentStatus: string;
}
export const OrderSchema = SchemaFactory.createForClass(Order);
OrderSchema.index({ campaignId: 1, userId: 1 }, { unique: true });

@Schema({ timestamps: true, collection: 'notifications' })
export class Notification {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) userId: Types.ObjectId;
  @Prop({ required: true }) title: string;
  @Prop({ required: true }) message: string;
  @Prop({ required: true, index: true }) type: string;
  @Prop({ type: MongooseSchema.Types.Mixed }) data?: Record<string, unknown>;
  @Prop({ default: false, index: true }) isRead: boolean;
}
export const NotificationSchema = SchemaFactory.createForClass(Notification);

@Schema({ timestamps: true, collection: 'addresses' })
export class Address {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) userId: Types.ObjectId;
  @Prop({ required: true }) label: string;
  @Prop({ required: true }) recipientName: string;
  @Prop({ required: true }) phone: string;
  @Prop({ required: true }) line1: string;
  @Prop() line2?: string;
  @Prop({ required: true, index: true }) city: string;
  @Prop({ required: true }) state: string;
  @Prop({ required: true }) pincode: string;
  @Prop({ default: false }) isDefault: boolean;
}
export const AddressSchema = SchemaFactory.createForClass(Address);
AddressSchema.index({ userId: 1, isDefault: 1 }, { unique: true, partialFilterExpression: { isDefault: true } });

@Schema({ timestamps: true, collection: 'reviews' })
export class Review {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Product.name, required: true, index: true }) productId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) userId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Order.name, required: true }) orderId: Types.ObjectId;
  @Prop({ required: true, min: 1, max: 5 }) rating: number;
  @Prop({ maxlength: 2000 }) comment?: string;
}
export const ReviewSchema = SchemaFactory.createForClass(Review);
ReviewSchema.index({ orderId: 1, userId: 1 }, { unique: true });

export const MARKETPLACE_SCHEMAS = [
  { name: User.name, schema: UserSchema }, { name: SellerProfile.name, schema: SellerProfileSchema },
  { name: Category.name, schema: CategorySchema }, { name: Product.name, schema: ProductSchema },
  { name: Campaign.name, schema: CampaignSchema }, { name: CampaignMember.name, schema: CampaignMemberSchema },
  { name: GroupRequest.name, schema: GroupRequestSchema }, { name: SellerOffer.name, schema: SellerOfferSchema },
  { name: Order.name, schema: OrderSchema }, { name: Notification.name, schema: NotificationSchema },
  { name: Address.name, schema: AddressSchema }, { name: Review.name, schema: ReviewSchema },
];
