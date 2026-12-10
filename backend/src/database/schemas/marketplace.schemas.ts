import { Prop, Schema, SchemaFactory } from '@nestjs/mongoose';
import { HydratedDocument, Schema as MongooseSchema, Types } from 'mongoose';

export type UserDocument = HydratedDocument<User>;
export enum Role { CUSTOMER = 'CUSTOMER', SELLER = 'SELLER', ADMIN = 'ADMIN', SUPER_ADMIN = 'SUPER_ADMIN', AUTOMOBILE_ADMIN = 'AUTOMOBILE_ADMIN', AUTOMOBILE_DEALER = 'AUTOMOBILE_DEALER' }
export enum CategoryKind { SLOT = 'SLOT', LISTING = 'LISTING' }
export enum PropertyType { FLAT = 'FLAT', PLOT = 'PLOT' }
export enum PropertyStatus { DRAFT = 'DRAFT', PUBLISHED = 'PUBLISHED', SOLD = 'SOLD' }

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
  @Prop({ enum: CategoryKind, default: CategoryKind.SLOT, index: true }) kind: CategoryKind;
}
export const CategorySchema = SchemaFactory.createForClass(Category);

@Schema({ timestamps: true, collection: 'properties' })
export class Property {
  @Prop({ enum: PropertyType, required: true, index: true }) type: PropertyType;
  @Prop({ required: true, trim: true, minlength: 3, maxlength: 80 }) title: string;
  @Prop({ required: true, trim: true, minlength: 2, maxlength: 80 }) locality: string;
  @Prop({ required: true, trim: true, minlength: 2, maxlength: 60, index: true }) city: string;
  @Prop({ required: true, min: 1, max: 10000000 }) areaSqFt: number;
  @Prop({ min: 1, max: 20 }) bedrooms?: number;
  @Prop({ required: true, trim: true, minlength: 10, maxlength: 1500 }) description: string;
  @Prop({ type: [String], default: [], validate: [(images: string[]) => images.length <= 5, 'A property can have at most 5 images'] }) images: string[];
  @Prop({ trim: true, maxlength: 40 }) reraNumber?: string;
  @Prop({ trim: true, match: /^\+?\d{10,15}$/ }) contactPhone?: string;
  @Prop({ default: false, index: true }) isFeatured: boolean;
  @Prop({ default: false, index: true }) isSample: boolean;
  @Prop({ enum: PropertyStatus, default: PropertyStatus.DRAFT, index: true }) status: PropertyStatus;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) createdBy: Types.ObjectId;
}
export const PropertySchema = SchemaFactory.createForClass(Property);
PropertySchema.index({ status: 1, isFeatured: 1, createdAt: -1 });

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
  @Prop({ min: 0.01, max: 100 }) maxDiscountPercent?: number;
  @Prop({ default: 0, min: 0 }) stockQuantity: number;
  @Prop({ required: true, index: true }) city: string;
  @Prop({ enum: ['PENDING_APPROVAL', 'ACTIVE', 'REJECTED', 'INACTIVE'], default: 'PENDING_APPROVAL', index: true }) status: string;
}
export const ProductSchema = SchemaFactory.createForClass(Product);
ProductSchema.index({ categoryId: 1, status: 1, regularPrice: 1 });
ProductSchema.index({ sellerId: 1, status: 1 });

export enum SlotStatus { OPEN = 'OPEN', CLOSED = 'CLOSED', CANCELLED = 'CANCELLED' }

@Schema({ timestamps: true, collection: 'slots' })
export class Slot {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) creatorId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Category.name, required: true, index: true }) categoryId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Product.name, index: true }) productId?: Types.ObjectId;
  @Prop({ required: true, trim: true, maxlength: 150 }) productName: string;
  @Prop({ required: true, trim: true, maxlength: 2000 }) description: string;
  @Prop({ trim: true, maxlength: 150 }) brandModel?: string;
  @Prop({ trim: true, lowercase: true }) materialKey?: string;
  @Prop({ required: true, min: 1 }) quantityPerUser: number;
  @Prop({ min: 0 }) unitPrice?: number;
  @Prop({ min: 0.01, max: 100 }) discountTargetPercent?: number;
  @Prop({ default: 1, min: 1 }) minParticipants: number;
  @Prop({ required: true, trim: true, index: true }) city: string;
  @Prop({ required: true, index: true }) deadline: Date;
  @Prop({ default: 1, min: 0 }) participantCount: number;
  @Prop({ enum: SlotStatus, default: SlotStatus.OPEN, index: true }) status: SlotStatus;
  @Prop({ min: 0 }) lockedDiscountPercent?: number;
  @Prop() bookingsCreatedAt?: Date;
  @Prop() closedAt?: Date;
  @Prop() discountRevealAt?: Date;
  @Prop({ enum: ['NOT_REQUESTED', 'REQUESTED', 'SCHEDULED', 'COMPLETED'], default: 'NOT_REQUESTED' }) siteVisitStatus?: string;
  @Prop() siteVisitAt?: Date;
  @Prop({ min: 0 }) tokenAmount?: number;
  @Prop({ trim: true, maxlength: 100 }) sellerName?: string;
  @Prop({ trim: true, maxlength: 30 }) sellerPhone?: string;
  @Prop({ trim: true, maxlength: 500 }) sellerPaymentDetails?: string;
  @Prop() cancelledAt?: Date;
  @Prop({ trim: true, maxlength: 500 }) cancelReason?: string;
  @Prop() cancellationNotifiedAt?: Date;
}
export const SlotSchema = SchemaFactory.createForClass(Slot);
SlotSchema.index({ status: 1, deadline: 1 });
SlotSchema.index({ categoryId: 1, city: 1, status: 1, deadline: 1 });

@Schema({ timestamps: true, collection: 'slot_members' })
export class SlotMember {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Slot.name, required: true, index: true }) slotId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) userId: Types.ObjectId;
  @Prop({ required: true, min: 1 }) quantityPerUser: number;
  @Prop({ default: Date.now }) joinedAt: Date;
}
export const SlotMemberSchema = SchemaFactory.createForClass(SlotMember);
SlotMemberSchema.index({ slotId: 1, userId: 1 }, { unique: true });

@Schema({ timestamps: true, collection: 'bookings' })
export class Booking {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Slot.name, required: true, index: true }) slotId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) userId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Category.name, required: true }) categoryId: Types.ObjectId;
  @Prop({ required: true }) productName: string;
  @Prop({ required: true, min: 1 }) quantityPerUser: number;
  @Prop({ required: true, min: 0, max: 100 }) lockedDiscountPercent: number;
  @Prop({ min: 0 }) productUnitPrice?: number;
  @Prop({ min: 0 }) finalPrice?: number;
  @Prop({ required: true }) slotDeadline: Date;
  @Prop({ required: true }) discountRevealAt: Date;
  @Prop({ default: false, index: true }) discountVisible: boolean;
  @Prop({ default: false }) discountRevealNotified: boolean;
  @Prop({ enum: ['PENDING', 'CONFIRMED', 'PAID_TO_SELLER', 'DISPATCHED', 'OUT_FOR_DELIVERY', 'DELIVERED', 'CANCELLED'], default: 'PENDING', index: true }) fulfillmentStatus: string;
  @Prop({ maxlength: 300 }) adminNote?: string;
  @Prop({ default: false }) manualDiscountReveal?: boolean;
  @Prop({ enum: ['PENDING', 'ACCEPTED', 'REJECTED'], default: 'PENDING', index: true }) offerResponse?: string;
  @Prop() offerRespondedAt?: Date;
  @Prop() siteVisitRequestedAt?: Date;
  @Prop() tokenPaidAt?: Date;
  @Prop({ enum: ['SIMULATED', 'MANUAL', 'RAZORPAY'] }) tokenPaymentMode?: string;
  @Prop({ enum: ['UPI', 'CARD', 'BANK_TRANSFER'] }) tokenPaymentMethod?: string;
  @Prop() tokenPaymentReference?: string;
  @Prop() tokenReceiptNumber?: string;
  @Prop() bookingPaymentReference?: string;
  @Prop() bookingPaymentReportedAt?: Date;
  @Prop({ trim: true, maxlength: 500 }) sellerReceiptUrl?: string;
  @Prop({ trim: true, maxlength: 500 }) agreementDocumentUrl?: string;
  @Prop({ default: false }) agreementSigned?: boolean;
  @Prop() finalPaymentReference?: string;
  @Prop() finalPaymentReportedAt?: Date;
  @Prop() finalPaymentReceivedAt?: Date;
  @Prop({ default: false }) dealClosed?: boolean;
}
export const BookingSchema = SchemaFactory.createForClass(Booking);
BookingSchema.index({ slotId: 1, userId: 1 }, { unique: true });
BookingSchema.index({ discountVisible: 1, discountRevealAt: 1 });

export enum AutomobileBookingStatus {
  BOOKING_RECEIVED = 'BOOKING_RECEIVED',
  PLAN_SELECTED = 'PLAN_SELECTED',
  CAR_CONFIGURED = 'CAR_CONFIGURED',
  ON_ROAD_PRICE_SET = 'ON_ROAD_PRICE_SET',
  LOAN_APPLIED = 'LOAN_APPLIED',
  BANK_APPROVED = 'BANK_APPROVED',
  PAPERWORK_VERIFIED = 'PAPERWORK_VERIFIED',
  TOKEN_CONFIRMED = 'TOKEN_CONFIRMED',
  INSURANCE_COMPLETED = 'INSURANCE_COMPLETED',
  RTO_COMPLETED = 'RTO_COMPLETED',
  VEHICLE_ALLOTTED = 'VEHICLE_ALLOTTED',
  PDI_COMPLETED = 'PDI_COMPLETED',
  DELIVERED = 'DELIVERED',
}

@Schema({ timestamps: true, collection: 'automobile_bookings' })
export class AutomobileBooking {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Booking.name, required: true, unique: true, index: true }) bookingId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) userId: Types.ObjectId;
  @Prop({ enum: AutomobileBookingStatus, default: AutomobileBookingStatus.BOOKING_RECEIVED, index: true }) status: AutomobileBookingStatus;
  @Prop({ trim: true, maxlength: 120 }) plan?: string;
  @Prop({ trim: true, maxlength: 120 }) bank?: string;
  @Prop({ trim: true, maxlength: 120 }) tokenUtr?: string;
  @Prop({ min: 0 }) onRoadPrice?: number;
  @Prop({ type: MongooseSchema.Types.Mixed }) car?: Record<string, unknown>;
  @Prop({ type: MongooseSchema.Types.Mixed }) loan?: Record<string, unknown>;
  @Prop({ type: MongooseSchema.Types.Mixed }) paperwork?: Record<string, unknown>;
  @Prop({ type: MongooseSchema.Types.Mixed }) deliveryChecklist?: Record<string, unknown>;
}
export const AutomobileBookingSchema = SchemaFactory.createForClass(AutomobileBooking);

export enum ConstructionOrderStatus {
  GROUP_BUILDING = 'GROUP_BUILDING',
  FINAL_PRICE_READY = 'FINAL_PRICE_READY',
  PRICE_ACCEPTED = 'PRICE_ACCEPTED',
  DELIVERY_DETAILS_GIVEN = 'DELIVERY_DETAILS_GIVEN',
  OUT_FOR_DELIVERY = 'OUT_FOR_DELIVERY',
  DELIVERED = 'DELIVERED',
}

@Schema({ timestamps: true, collection: 'construction_orders' })
export class ConstructionOrder {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) userId: Types.ObjectId;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Category.name, required: true, index: true }) categoryId: Types.ObjectId;
  @Prop({ required: true, enum: ['cement', 'steel', 'sand', 'aggregate', 'bricks'], index: true }) materialKey: string;
  @Prop({ trim: true }) categoryName?: string;
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: Product.name }) productId?: Types.ObjectId;
  @Prop({ required: true, trim: true }) brand: string;
  @Prop({ trim: true }) productName?: string;
  @Prop({ enum: [8, 10, 12, 16, 20, 25, 32] }) sizeMm?: number;
  @Prop({ required: true, trim: true, maxlength: 100 }) fullName: string;
  @Prop({ required: true, match: /^\d{10}$/ }) mobile: string;
  @Prop({ required: true, min: 0.5 }) quantity: number;
  @Prop({ min: 0 }) bookingTotal?: number;
  @Prop({ min: 0 }) subtotal?: number;
  @Prop({ min: 0 }) discountAmount?: number;
  @Prop({ min: 0, default: 0 }) discountPercent?: number;
  @Prop({ min: 0 }) displayQuantity?: number;
  @Prop({ min: 0 }) displayUnitPrice?: number;
  @Prop({ trim: true }) displayUnit?: string;
  @Prop({ min: 0 }) baseUnitPrice?: number;
  @Prop({ type: MongooseSchema.Types.Mixed }) discountUsed?: Record<string, any>;
  @Prop({ required: true, trim: true }) unit: string;
  @Prop({ required: true, trim: true }) priceUnit: string;
  @Prop({ required: true, min: 1, default: 1 }) unitsPerOrder: number;
  @Prop({ trim: true, lowercase: true, required: true, index: true }) groupKey: string;
  @Prop({ min: 0 }) unitPrice?: number;
  @Prop({ min: 0.01, max: 100 }) finalDiscountPercent?: number;
  @Prop({ min: 0 }) finalUnitPrice?: number;
  @Prop({ min: 0 }) finalPrice?: number;
  @Prop({ enum: ConstructionOrderStatus, default: ConstructionOrderStatus.GROUP_BUILDING, index: true }) status: ConstructionOrderStatus;
  @Prop() priceAcceptedAt?: Date;
  @Prop({ type: MongooseSchema.Types.Mixed }) deliveryDetails?: Record<string, unknown>;
  @Prop({ enum: ['unpaid', 'paid'], default: 'unpaid', index: true }) paymentStatus: string;
  @Prop({ trim: true, maxlength: 200 }) paymentId?: string;
  @Prop() paidAt?: Date;
  @Prop({ min: 0 }) paidAmount?: number;
  @Prop() outForDeliveryAt?: Date;
  @Prop() deliveredAt?: Date;
}
export const ConstructionOrderSchema = SchemaFactory.createForClass(ConstructionOrder);
ConstructionOrderSchema.index({ userId: 1, createdAt: -1 });
ConstructionOrderSchema.index({ groupKey: 1, status: 1 });

@Schema({ timestamps: true, collection: 'cement_brand_prices' })
export class CementBrandPrice {
  @Prop({ required: true, unique: true, enum: ['UltraTech', 'Ambuja', 'Shree', 'ACC', 'Dalmia'] }) brand: string;
  @Prop({ min: 0.01 }) price_per_bag?: number;
}
export const CementBrandPriceSchema = SchemaFactory.createForClass(CementBrandPrice);

@Schema({ _id: false })
export class SteelSizePrice {
  @Prop({ required: true, enum: [8, 10, 12, 16, 20, 25, 32] }) mm: number;
  @Prop({ min: 0.01 }) price_per_ton?: number;
}
export const SteelSizePriceSchema = SchemaFactory.createForClass(SteelSizePrice);

@Schema({ timestamps: true, collection: 'steel_brands' })
export class SteelBrand {
  @Prop({ required: true, unique: true, trim: true }) name: string;
  @Prop({ required: true, min: 0.5, default: 1 }) min_order_ton: number;
  @Prop({ type: [SteelSizePriceSchema], default: [] }) sizes: SteelSizePrice[];
  @Prop({ default: true, index: true }) isActive: boolean;
  @Prop({ default: 0 }) sortOrder: number;
}
export const SteelBrandSchema = SchemaFactory.createForClass(SteelBrand);

@Schema({ timestamps: { createdAt: 'created_at', updatedAt: 'updated_at' }, collection: 'discounts' })
export class ConstructionDiscount {
  @Prop({ required: true, enum: ['daily', 'weekly', 'monthly'], index: true }) period: string;
  @Prop({ required: true, enum: ['all', 'category', 'brand'], index: true }) scope: string;
  @Prop({ index: true }) category_id?: string;
  @Prop({ index: true }) brand_id?: string;
  @Prop({ required: true, enum: ['percent', 'flat'] }) type: string;
  @Prop({ required: true, min: 0.01 }) value: number;
  @Prop({ required: true, index: true }) start_at: Date;
  @Prop({ required: true, index: true }) end_at: Date;
  @Prop({ default: true, index: true }) active: boolean;
  @Prop({ required: true, index: true }) created_by: string;
}
export const ConstructionDiscountSchema = SchemaFactory.createForClass(ConstructionDiscount);
ConstructionDiscountSchema.index({ active: 1, start_at: 1, end_at: 1, scope: 1 });

@Schema({ collection: 'discount_history' })
export class ConstructionDiscountHistory {
  @Prop({ required: true, index: true }) discount_id: string;
  @Prop({ required: true, enum: ['created', 'edited', 'switched_off', 'switched_on', 'deleted'] }) action: string;
  @Prop({ required: true }) actor: string;
  @Prop({ type: MongooseSchema.Types.Mixed }) before?: Record<string, any>;
  @Prop({ type: MongooseSchema.Types.Mixed }) after?: Record<string, any>;
  @Prop({ required: true, default: Date.now, index: true }) at: Date;
}
export const ConstructionDiscountHistorySchema = SchemaFactory.createForClass(ConstructionDiscountHistory);

@Schema({ timestamps: true, collection: 'notifications' })
export class Notification {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) userId: Types.ObjectId;
  @Prop({ required: true }) title: string;
  @Prop({ required: true }) message: string;
  @Prop({ required: true, index: true }) type: string;
  @Prop({ type: MongooseSchema.Types.Mixed }) data?: Record<string, unknown>;
  @Prop({ unique: true, sparse: true, index: true }) dedupeKey?: string;
  @Prop({ default: false, index: true }) isRead: boolean;
}
export const NotificationSchema = SchemaFactory.createForClass(Notification);

@Schema({ timestamps: { createdAt: true, updatedAt: false }, collection: 'admin_audit_logs' })
export class AdminAuditLog {
  @Prop({ type: MongooseSchema.Types.ObjectId, ref: User.name, required: true, index: true }) adminId: Types.ObjectId;
  @Prop({ required: true, index: true }) action: string;
  @Prop({ required: true, index: true }) targetType: string;
  @Prop({ required: true, index: true }) targetId: string;
  @Prop({ trim: true, maxlength: 300 }) reason?: string;
}
export const AdminAuditLogSchema = SchemaFactory.createForClass(AdminAuditLog);
AdminAuditLogSchema.index({ createdAt: -1 });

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

export const MARKETPLACE_SCHEMAS = [
  { name: User.name, schema: UserSchema }, { name: SellerProfile.name, schema: SellerProfileSchema },
  { name: Category.name, schema: CategorySchema }, { name: Product.name, schema: ProductSchema },
  { name: Property.name, schema: PropertySchema },
  { name: Slot.name, schema: SlotSchema }, { name: SlotMember.name, schema: SlotMemberSchema },
  { name: Booking.name, schema: BookingSchema }, { name: AutomobileBooking.name, schema: AutomobileBookingSchema },
  { name: ConstructionOrder.name, schema: ConstructionOrderSchema },
  { name: CementBrandPrice.name, schema: CementBrandPriceSchema },
  { name: SteelBrand.name, schema: SteelBrandSchema },
  { name: ConstructionDiscount.name, schema: ConstructionDiscountSchema },
  { name: ConstructionDiscountHistory.name, schema: ConstructionDiscountHistorySchema },
  { name: Notification.name, schema: NotificationSchema }, { name: Address.name, schema: AddressSchema },
  { name: AdminAuditLog.name, schema: AdminAuditLogSchema },
];
