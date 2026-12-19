export type Role = 'CUSTOMER' | 'SELLER' | 'ADMIN' | 'SUPER_ADMIN';
export type UserStatus = 'ACTIVE' | 'SUSPENDED';
export type SlotStatus = 'OPEN' | 'CLOSED' | 'CANCELLED';
export type CategoryKind = 'SLOT' | 'LISTING';
export type PropertyType = 'FLAT' | 'PLOT';
export type PropertyStatus = 'DRAFT' | 'PUBLISHED' | 'SOLD';
export type FulfillmentStatus =
  | 'PENDING'
  | 'CONFIRMED'
  | 'PAID_TO_SELLER'
  | 'DISPATCHED'
  | 'OUT_FOR_DELIVERY'
  | 'DELIVERED'
  | 'CANCELLED';
export type SiteVisitStatus = 'NOT_REQUESTED' | 'REQUESTED' | 'SCHEDULED' | 'COMPLETED';
export type TokenPaymentMode = 'SIMULATED' | 'MANUAL' | 'RAZORPAY';
export type ConstructionOrderStatus =
  | 'GROUP_BUILDING'
  | 'FINAL_PRICE_READY'
  | 'PRICE_ACCEPTED'
  | 'DELIVERY_DETAILS_GIVEN'
  | 'OUT_FOR_DELIVERY'
  | 'DELIVERED';
export type SellerVerificationStatus = 'PENDING' | 'APPROVED' | 'REJECTED';

export interface Pagination {
  page: number;
  limit: number;
  total: number;
  pages: number;
}

export interface PaginatedResponse<T> {
  items: T[];
  pagination: Pagination;
}

export interface AuthUser {
  id: string;
  fullName: string;
  email: string;
  roles: Role[];
}

export interface AuthResponse {
  accessToken: string;
  refreshToken: string;
  tokenType: string;
  user: AuthUser;
}

export interface DashboardStats {
  users: number;
  slots: number;
  openSlots: number;
  closedSlotsAwaitingReveal: number;
  bookings: number;
  properties: number;
  bookingsByFulfillmentStatus: {
    PENDING: number;
    CONFIRMED: number;
    DELIVERED: number;
    CANCELLED: number;
  };
}

export interface AdminUser {
  _id: string;
  fullName: string;
  email: string;
  phone?: string;
  roles: Role[];
  status: UserStatus;
  createdAt?: string;
}

export interface CategoryRef {
  _id: string;
  name: string;
  slug?: string;
  kind?: CategoryKind;
}

export interface UserRef {
  _id: string;
  fullName: string;
  email: string;
  phone?: string;
}

export interface Category {
  _id: string;
  name: string;
  slug: string;
  description?: string;
  image?: string;
  sortOrder: number;
  isActive: boolean;
  kind: CategoryKind;
  createdAt?: string;
}

export interface Slot {
  _id: string;
  productName: string;
  description?: string;
  brandModel?: string;
  materialKey?: string;
  quantityPerUser: number;
  unitPrice?: number;
  discountTargetPercent?: number;
  minParticipants?: number;
  city: string;
  deadline: string;
  lastJoinDate?: string;
  participantCount: number;
  status: SlotStatus;
  lockedDiscountPercent?: number;
  discountRevealAt?: string;
  closedAt?: string;
  cancelledAt?: string;
  cancelReason?: string;
  siteVisitStatus?: SiteVisitStatus;
  siteVisitAt?: string;
  tokenAmount?: number;
  sellerName?: string;
  sellerPhone?: string;
  sellerPaymentDetails?: string;
  categoryId?: CategoryRef | string;
  categoryName?: string;
  creatorId?: UserRef | string;
  productId?: { _id: string; name: string; regularPrice?: number } | string;
  createdAt?: string;
}

export interface SlotParticipant {
  name: string;
  email: string;
  phone?: string;
  joinedAt: string;
  status: string;
  bookingId: string | null;
}

export interface SlotBookingSummary {
  bookingId: string;
  name: string;
  email: string;
  fulfillmentStatus: FulfillmentStatus;
  discountStatus: 'READY' | 'BEING_FINALISED';
  lockedDiscountPercent?: number;
  finalPrice?: number;
  quantityPerUser: number;
}

export interface SlotDetailResponse {
  slot: Slot;
  participants: SlotParticipant[];
  bookings: SlotBookingSummary[];
}

export interface Booking {
  _id: string;
  slotId?: {
    _id: string;
    productName?: string;
    city?: string;
    status?: SlotStatus;
    deadline?: string;
    lockedDiscountPercent?: number;
    tokenAmount?: number;
    sellerName?: string;
    sellerPhone?: string;
    sellerPaymentDetails?: string;
    siteVisitStatus?: SiteVisitStatus;
    siteVisitAt?: string;
  } | string;
  userId?: UserRef | string;
  categoryId?: CategoryRef | string;
  productName: string;
  quantityPerUser: number;
  lockedDiscountPercent?: number;
  productUnitPrice?: number;
  finalPrice?: number;
  tokenAmount?: number | null;
  slotDeadline?: string;
  discountRevealAt?: string;
  discountVisible: boolean;
  discountStatus: 'READY' | 'BEING_FINALISED';
  fulfillmentStatus: FulfillmentStatus;
  vehicleBookingStep?: number;
  vehicleBookingCompletedAt?: string[];
  adminNote?: string;
  offerResponse?: 'PENDING' | 'ACCEPTED' | 'REJECTED';
  offerRespondedAt?: string;
  siteVisitRequestedAt?: string;
  showroomVisitAt?: string;
  tokenPaidAt?: string;
  tokenPaymentMode?: TokenPaymentMode;
  tokenPaymentMethod?: string;
  tokenPaymentReference?: string;
  tokenPaymentOrderId?: string;
  tokenPaymentId?: string;
  tokenPaymentAmount?: number;
  tokenReceiptNumber?: string;
  dealClosed?: boolean;
  createdAt?: string;
  updatedAt?: string;
}

export interface Property {
  _id: string;
  type: PropertyType;
  title: string;
  locality: string;
  city: string;
  areaSqFt: number;
  bedrooms?: number;
  description: string;
  images: string[];
  publicIds?: string[];
  reraNumber?: string;
  contactPhone?: string;
  isFeatured: boolean;
  isSample: boolean;
  status: PropertyStatus;
  createdAt?: string;
  updatedAt?: string;
}

export interface ConstructionOrder {
  _id: string;
  groupKey: string;
  materialKey: string;
  categoryName?: string;
  brand: string;
  productName?: string;
  sizeMm?: number;
  fullName: string;
  mobile: string;
  quantity: number;
  unit: string;
  priceUnit: string;
  unitsPerOrder: number;
  unitPrice?: number;
  baseUnitPrice?: number;
  bookingTotal?: number;
  finalDiscountPercent?: number;
  finalUnitPrice?: number;
  finalPrice?: number;
  status: ConstructionOrderStatus;
  paymentStatus?: string;
  paymentId?: string;
  paidAmount?: number;
  paidAt?: string;
  deliveryDetails?: Record<string, unknown>;
  createdAt?: string;
}

export interface ConstructionOrderGroup {
  groupKey: string;
  materialKey: string;
  categoryName: string;
  brand: string;
  unit: string;
  priceUnit: string;
  unitPrice: number | null;
  finalDiscountPercent: number | null;
  orders: ConstructionOrder[];
}

export interface ConstructionDiscount {
  _id: string;
  period: 'daily' | 'weekly' | 'monthly';
  scope: 'all' | 'category' | 'brand';
  category_id?: string;
  brand_id?: string;
  type: 'percent' | 'flat';
  value: number;
  start_at: string;
  end_at: string;
  active: boolean;
  created_by: string;
  created_at?: string;
  updated_at?: string;
}

export interface ConstructionDiscountHistory {
  _id: string;
  discount_id: string;
  action: 'created' | 'edited' | 'switched_off' | 'switched_on' | 'deleted';
  actor: string;
  before?: Record<string, unknown>;
  after?: Record<string, unknown>;
  at: string;
}

export interface CementBrandPrice {
  brand: string;
  pricePerBag: number | null;
}

export interface SteelBrandConfig {
  name: string;
  minOrderTon: number;
  sizes: Array<{ mm: number; pricePerTon: number | null }>;
}

export interface SteelConfig {
  minimumTon: number;
  sizes: number[];
  brands: SteelBrandConfig[];
}

export interface SellerApplication {
  _id: string;
  userId?: UserRef | string;
  businessName: string;
  businessType: string;
  businessAddress: string;
  city: string;
  state: string;
  pincode: string;
  gstNumber?: string;
  verificationStatus: SellerVerificationStatus;
  documents?: string[];
  createdAt?: string;
}

export interface Product {
  _id: string;
  name: string;
  slug: string;
  description: string;
  brand?: string;
  images: string[];
  regularPrice: number;
  maxDiscountPercent?: number;
  stockQuantity: number;
  city: string;
  status: 'PENDING_APPROVAL' | 'ACTIVE' | 'REJECTED' | 'INACTIVE';
  categoryId?: CategoryRef | string;
  sellerId?: { _id: string; businessName: string; city?: string } | string;
  createdAt?: string;
}

export interface AuditLog {
  _id: string;
  adminId?: UserRef | string;
  action: string;
  targetType: string;
  targetId: string;
  reason?: string;
  createdAt: string;
}
