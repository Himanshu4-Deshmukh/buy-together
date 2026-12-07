import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { ClientSession, Model } from 'mongoose';
import {
  Category,
  CementBrandPrice,
  SteelBrand,
  ConstructionDiscount,
  ConstructionDiscountHistory,
  ConstructionOrder,
  ConstructionOrderStatus,
  Notification,
  Product,
  User,
} from '../database/schemas/marketplace.schemas';
import {
  CreateConstructionOrderDto,
  ConfirmConstructionPaymentDto,
  DeliveryAddressDto,
  DeliveryDetailsDto,
  SetConstructionDiscountDto,
  SetCementBrandPriceDto,
  UpdateSteelBrandConfigDto,
  CreateConstructionDiscountDto,
  UpdateConstructionDiscountDto,
} from './dto/construction-order.dto';
import { discountedPrice as applyDiscount, selectDiscount, validateDiscount } from './discount-rules';

const materialRules: Record<
  string,
  { min: number; unit: string; priceUnit: string; unitsPerOrder: number; brands: string[] }
> = {
  cement: {
    min: 100,
    unit: 'bags',
    priceUnit: 'bag',
    unitsPerOrder: 1,
    brands: ['UltraTech', 'Ambuja', 'Shree', 'ACC', 'Dalmia'],
  },
  steel: {
    min: 1,
    unit: 'ton',
    priceUnit: 'ton',
    unitsPerOrder: 1,
    brands: ['Tata Tiscon', 'JSW Neosteel', 'SAIL TMT', 'Jindal Panther'],
  },
  sand: {
    min: 2,
    unit: 'trucks',
    priceUnit: 'cuft',
    unitsPerOrder: 600,
    brands: [],
  },
  aggregate: {
    min: 1200,
    unit: 'cuft',
    priceUnit: 'cuft',
    unitsPerOrder: 1,
    brands: [],
  },
  bricks: {
    min: 6000,
    unit: 'bricks',
    priceUnit: 'brick',
    unitsPerOrder: 1,
    brands: ['Red bricks', 'Fly ash bricks'],
  },
};

const displayUnits: Record<
  string,
  { label: string; unit: string; quantityScale: number; priceScale: number }
> = {
  cement: { label: 'Cement', unit: 'bag', quantityScale: 1, priceScale: 1 },
  steel: { label: 'Steel', unit: 'tonne', quantityScale: 1, priceScale: 1 },
  bricks: { label: 'Bricks', unit: 'brick', quantityScale: 1, priceScale: 1 },
  sand: { label: 'Sand', unit: 'brass', quantityScale: 0.01, priceScale: 100 },
  aggregate: { label: 'Aggregate', unit: 'cu ft', quantityScale: 1, priceScale: 1 },
};

function calculateOrderTotals(
  quantity: number,
  unitPrice: number,
  discountPercent: number,
) {
  const subtotal = quantity * unitPrice;
  const discountAmount = subtotal * discountPercent / 100;
  return { subtotal, discountAmount, total: subtotal - discountAmount };
}

@Injectable()
export class ConstructionOrdersService {
  constructor(
    @InjectModel(ConstructionOrder.name)
    private readonly orders: Model<ConstructionOrder>,
    @InjectModel(Category.name) private readonly categories: Model<Category>,
    @InjectModel(Product.name) private readonly products: Model<Product>,
    @InjectModel(CementBrandPrice.name) private readonly cementPrices: Model<CementBrandPrice>,
    @InjectModel(SteelBrand.name) private readonly steelBrands: Model<SteelBrand>,
    @InjectModel(ConstructionDiscount.name) private readonly discounts: Model<ConstructionDiscount>,
    @InjectModel(ConstructionDiscountHistory.name) private readonly discountHistory: Model<ConstructionDiscountHistory>,
    @InjectModel(Notification.name)
    private readonly notifications: Model<Notification>,
    @InjectModel(User.name) private readonly users: Model<User>,
  ) {}

  async create(userId: string, dto: CreateConstructionOrderDto) {
    const rule = materialRules[dto.materialKey];
    if (!rule) throw new BadRequestException('Choose a supported material');
    const brand = rule.brands.length
      ? rule.brands.find((item) => item === dto.brand)
      : dto.materialKey === 'sand'
          ? 'Sand'
          : dto.materialKey === 'aggregate'
              ? 'Aggregate'
              : undefined;
    if (!brand) throw new BadRequestException('Choose a valid brand');

    let minimum = rule.min;
    let steelSizePrice: number | undefined;
    if (dto.materialKey === 'steel') {
      if (dto.sizeMm == null) throw new BadRequestException('Choose a steel size');
      const steelBrand = await this.steelBrands.findOne({ name: brand, isActive: true }).lean();
      if (!steelBrand) throw new BadRequestException('Steel brand configuration is unavailable');
      minimum = steelBrand.min_order_ton;
      steelSizePrice = steelBrand.sizes.find((size) => size.mm === dto.sizeMm)?.price_per_ton;
      if (!steelBrand.sizes.some((size) => size.mm === dto.sizeMm)) throw new BadRequestException('Choose an available steel size');
    }
    if (dto.quantity < minimum) {
      throw new BadRequestException(`Minimum order is ${minimum} ${rule.unit}`);
    }

    const category = await this.categories
      .findOne({ slug: 'construction-material', isActive: true })
      .select('_id name')
      .lean();
    if (!category) throw new NotFoundException('Construction Material category is unavailable');

    const brandPattern = new RegExp(this.escape(brand), 'i');
    const product = await this.products
      .findOne({
        categoryId: category._id,
        status: 'ACTIVE',
        $or: [{ brand: brandPattern }, { name: brandPattern }],
      })
      .select('name regularPrice')
      .lean();
    const groupKey = `${dto.materialKey}:${this.slug(brand)}${dto.materialKey === 'steel' ? `:${dto.sizeMm}mm` : ''}`;
    const existingTerms: any = await this.orders
      .findOne({ groupKey, finalDiscountPercent: { $exists: true } })
      .sort({ createdAt: -1 })
      .lean();
    let listedPrice = product ? Number(product.regularPrice) : undefined;
    if (dto.materialKey === 'cement') {
      const cementPrice = await this.getCementPricePerBag(brand, category._id, listedPrice);
      listedPrice = cementPrice?.price_per_bag;
    }
    if (dto.materialKey === 'steel') listedPrice = steelSizePrice;
    const currentListedPrice = listedPrice != null && listedPrice > 0 ? listedPrice : undefined;
    const baseUnitPrice = existingTerms?.baseUnitPrice ??
      (dto.materialKey === 'cement'
        ? currentListedPrice
        : existingTerms?.unitPrice ?? currentListedPrice);
    const promotion = baseUnitPrice == null
      ? { price: undefined, discount: null }
      : await this.discountedPrice(dto.materialKey, brand, baseUnitPrice);
    const unitPrice = promotion.price;
    const finalDiscountPercent = existingTerms?.finalDiscountPercent;
    const finalUnitPrice = finalDiscountPercent == null || unitPrice == null
      ? undefined
      : unitPrice * (1 - Number(finalDiscountPercent) / 100);
    const displayUnit = displayUnits[dto.materialKey];
    const displayQuantity = dto.quantity * rule.unitsPerOrder * displayUnit.quantityScale;
    const snapshotUnitPrice = dto.unitPrice ?? baseUnitPrice;
    const snapshotDiscountPercent =
      dto.discountPercent ?? promotion.discount?.percentOff ?? 0;
    const displayUnitPrice = snapshotUnitPrice == null
      ? undefined
      : snapshotUnitPrice * displayUnit.priceScale;
    const totals = displayUnitPrice == null
      ? undefined
      : calculateOrderTotals(displayQuantity, displayUnitPrice, snapshotDiscountPercent);
    const bookingTotal =
      totals?.total ??
      dto.bookingTotal ??
      (unitPrice != null
        ? unitPrice * dto.quantity * rule.unitsPerOrder
        : undefined);
    const order = await this.orders.create({
      userId,
      categoryId: category._id,
      materialKey: dto.materialKey,
      categoryName: displayUnit.label,
      ...(product?._id && { productId: product._id }),
      brand,
      productName: product?.name ?? brand,
      ...(dto.sizeMm != null && { sizeMm: dto.sizeMm }),
      fullName: dto.fullName.trim(),
      mobile: dto.mobile,
      quantity: dto.quantity,
      ...(bookingTotal != null && { bookingTotal }),
      ...(totals && {
        subtotal: totals.subtotal,
        discountAmount: totals.discountAmount,
      }),
      discountPercent: snapshotDiscountPercent,
      ...(displayUnitPrice != null && { displayUnitPrice }),
      displayQuantity,
      displayUnit: displayUnit.unit,
      ...(baseUnitPrice != null && { baseUnitPrice }),
      ...(promotion.discount != null && { discountUsed: promotion.discount }),
      unit: rule.unit,
      priceUnit: rule.priceUnit,
      unitsPerOrder: rule.unitsPerOrder,
      groupKey,
      ...(unitPrice != null && { unitPrice }),
      ...(finalDiscountPercent != null && {
        finalDiscountPercent,
        finalUnitPrice,
        finalPrice: finalUnitPrice! * dto.quantity * rule.unitsPerOrder,
      }),
      status: finalDiscountPercent == null
        ? ConstructionOrderStatus.GROUP_BUILDING
        : ConstructionOrderStatus.FINAL_PRICE_READY,
    });
    await this.notify(order, 'Order placed', `You joined the ${brand} ${category.name.toLowerCase()} group.`, 'CONSTRUCTION_ORDER_PLACED');
    if (finalDiscountPercent != null) {
      await this.notify(order, 'Final discount ready', 'Your final price is ready to review.', 'CONSTRUCTION_FINAL_PRICE_READY');
    }
    return this.get(order.id, userId);
  }

  async mine(userId: string) {
    return this.orders
      .find({ userId })
      .populate('categoryId', 'name slug')
      .sort({ createdAt: -1 })
      .lean();
  }

  async get(id: string, userId: string) {
    const order = await this.orders
      .findById(id)
      .select('+finalDiscountPercent +finalUnitPrice +finalPrice')
      .populate('categoryId', 'name slug')
      .lean();
    if (!order) throw new NotFoundException('Order not found');
    if (String(order.userId) !== userId) throw new ForbiddenException();
    return order;
  }

  async acceptFinalPrice(id: string, userId: string) {
    const order = await this.orders.findOneAndUpdate(
      { _id: id, userId, status: ConstructionOrderStatus.FINAL_PRICE_READY, finalPrice: { $gte: 0 } },
      { $set: { status: ConstructionOrderStatus.PRICE_ACCEPTED, priceAcceptedAt: new Date() } },
      { new: true },
    );
    if (!order) throw new ConflictException('The final price is not ready to accept');
    return this.get(order.id, userId);
  }

  async confirmPayment(id: string, userId: string, dto: ConfirmConstructionPaymentDto) {
    const current = await this.orders.findOne({ _id: id, userId }).lean();
    if (!current) throw new NotFoundException('Order not found');
    if (current.paymentStatus?.toLowerCase() === 'paid') return this.get(id, userId);
    const bookingTotal = Number(current.bookingTotal);
    if (!current.deliveryDetails || !Number.isFinite(bookingTotal) || bookingTotal <= 0) {
      throw new ConflictException('A saved delivery address and booking total are required');
    }
    if (Math.abs(bookingTotal - dto.amount) > 0.01) {
      throw new ConflictException('Payment amount does not match the saved booking total');
    }

    const order = await this.orders.findOneAndUpdate(
      { _id: id, userId, paymentStatus: { $nin: ['paid', 'PAID', 'COMPLETED'] } },
      {
        $set: {
          paymentStatus: 'paid',
          paymentId: dto.paymentId,
          paidAt: new Date(),
          paidAmount: bookingTotal,
        },
      },
      { new: true, runValidators: true },
    );
    if (!order) {
      const latest = await this.orders.findOne({ _id: id, userId }).lean();
      if (latest?.paymentStatus?.toLowerCase() === 'paid' ||
          latest?.paymentStatus === 'COMPLETED') return this.get(id, userId);
      throw new ConflictException('Could not save payment confirmation');
    }
    return this.get(order.id, userId);
  }

  async setDeliveryDetails(id: string, userId: string, dto: DeliveryDetailsDto) {
    const order = await this.orders.findOneAndUpdate(
      { _id: id, userId, status: ConstructionOrderStatus.PRICE_ACCEPTED },
      {
        $set: {
          deliveryDetails: {
            siteAddress: dto.siteAddress.trim(),
            city: dto.city.trim(),
            pincode: dto.pincode,
            preferredDeliveryDate: dto.preferredDeliveryDate,
            contactAtSite: dto.contactAtSite.trim(),
          },
          status: ConstructionOrderStatus.DELIVERY_DETAILS_GIVEN,
        },
      },
      { new: true },
    );
    if (!order) throw new ConflictException('Accept the final price before adding delivery details');
    return this.get(order.id, userId);
  }

  async saveDeliveryAddress(id: string, userId: string, dto: DeliveryAddressDto) {
    const current = await this.orders
      .findOne({ _id: id, userId })
      .select('status')
      .lean();
    if (!current) throw new NotFoundException('Order not found');
    if (current.status === ConstructionOrderStatus.DELIVERED) {
      throw new ConflictException('A delivered order address cannot be changed');
    }

    const update: Record<string, unknown> = {
      deliveryDetails: {
        name: dto.name?.trim() ?? '',
        mobile: dto.mobile?.trim() ?? '',
        address: dto.address.trim(),
        locality: dto.locality.trim(),
        city: dto.city.trim(),
        state: dto.state.trim(),
        pincode: dto.pincode,
        landmark: dto.landmark?.trim() ?? '',
        type: dto.type,
        location: dto.location,
        alternatePhone: dto.alternatePhone?.trim() ?? '',
      },
    };
    if (current.status === ConstructionOrderStatus.PRICE_ACCEPTED) {
      update.status = ConstructionOrderStatus.DELIVERY_DETAILS_GIVEN;
    }

    const order = await this.orders.findOneAndUpdate(
      { _id: id, userId },
      { $set: update },
      { new: true, runValidators: true },
    );
    if (!order) throw new NotFoundException('Order not found');
    return this.get(order.id, userId);
  }

  async confirmReceived(id: string, userId: string) {
    const order = await this.orders.findOneAndUpdate(
      { _id: id, userId, status: ConstructionOrderStatus.OUT_FOR_DELIVERY },
      { $set: { status: ConstructionOrderStatus.DELIVERED, deliveredAt: new Date() } },
      { new: true },
    );
    if (!order) throw new ConflictException('This order is not out for delivery');
    return this.get(order.id, userId);
  }

  async adminGroups() {
    const rows = await this.orders
      .find()
      .populate('categoryId', 'name slug')
      .sort({ createdAt: -1 })
      .lean();
    const grouped = new Map<string, any>();
    for (const order of rows as any[]) {
      const group = grouped.get(order.groupKey) ?? {
        groupKey: order.groupKey,
        materialKey: order.materialKey,
        categoryName: order.categoryId?.name ?? 'Construction Material',
        brand: order.brand,
        unit: order.unit,
        priceUnit: order.priceUnit,
        unitPrice: order.unitPrice ?? null,
        finalDiscountPercent: order.finalDiscountPercent ?? null,
        orders: [],
      };
      if (group.unitPrice == null && order.unitPrice != null) {
        group.unitPrice = order.unitPrice;
      }
      group.orders.push(order);
      grouped.set(order.groupKey, group);
    }
    return [...grouped.values()];
  }

  async cementBrandPrices() {
    const category = await this.categories.findOne({ slug: 'construction-material', isActive: true }).select('_id').lean();
    const brands = ['UltraTech', 'Ambuja', 'Shree', 'ACC', 'Dalmia'];
    return Promise.all(brands.map(async (brand) => {
      const price = await this.getCementPricePerBag(brand, category?._id)
        ?? await this.cementPrices.findOneAndUpdate(
          { brand },
          { $setOnInsert: { brand } },
          { upsert: true, new: true },
        );
      return { brand, pricePerBag: price?.price_per_bag ?? null };
    }));
  }

  async categoryBrands(materialKey: string) {
    const rule = materialRules[materialKey];
    if (!rule) throw new NotFoundException('Construction material category not found');
    let brands: Array<Record<string, any>> = [];
    if (materialKey === 'steel') {
      const config = await this.steelConfig();
      brands = config.brands.map((brand) => ({
        name: brand.name,
        minimumOrder: brand.minOrderTon,
        minOrderTon: brand.minOrderTon,
        unit: 'ton',
        priceUnit: 'ton',
        sizes: brand.sizes,
      }));
    } else {
      const names = rule.brands.length
        ? rule.brands
        : [materialKey === 'sand' ? 'Sand' : 'Aggregate'];
      const constructionCategory = await this.categories.findOne({ slug: 'construction-material', isActive: true }).select('_id').lean();
      for (const name of names) {
        let basePrice: number | null = null;
        if (materialKey === 'cement') {
          const entry = await this.getCementPricePerBag(name, constructionCategory?._id);
          basePrice = entry?.price_per_bag ?? null;
        } else {
          const pattern = new RegExp(this.escape(name), 'i');
          const product = await this.products.findOne({
            ...(constructionCategory?._id && { categoryId: constructionCategory._id }),
            status: 'ACTIVE',
            $or: [{ brand: pattern }, { name: pattern }],
          }).select('regularPrice').lean();
          basePrice = product?.regularPrice != null ? Number(product.regularPrice) : null;
        }
        const discounted = basePrice != null && basePrice > 0
          ? await this.discountedPrice(materialKey, name, basePrice)
          : { price: basePrice, discount: null };
        brands.push({
          name,
          minimumOrder: rule.min,
          unit: rule.unit,
          priceUnit: rule.priceUnit,
          basePrice,
          discountedPrice: discounted.price,
          discount: discounted.discount,
        });
      }
    }

    if (materialKey === 'steel') {
      for (const brand of brands) {
        brand.sizes = await Promise.all((brand.sizes as Array<Record<string, any>>).map(async (size) => {
          const basePrice = size.pricePerTon == null ? null : Number(size.pricePerTon);
          const discounted = basePrice != null && basePrice > 0
            ? await this.discountedPrice(materialKey, brand.name, basePrice)
            : { price: basePrice, discount: null };
          return {
            ...size,
            basePrice,
            discountedPrice: discounted.price,
            discount: discounted.discount,
            oldPrice: discounted.discount ? basePrice : null,
            newPrice: discounted.price ?? basePrice,
            tag: discounted.discount?.percentOff == null
              ? null
              : `${this.formatPercent(discounted.discount.percentOff)}% off${discounted.discount.scopeType === 'brand' ? ' · brand offer' : ''}`,
          };
        }));
        const defaultSize = (brand.sizes as Array<Record<string, any>>).find((size) => size.mm === 12)
          ?? (brand.sizes as Array<Record<string, any>>)[0];
        brand.basePrice = defaultSize?.basePrice ?? null;
        brand.discountedPrice = defaultSize?.discountedPrice ?? null;
        brand.discount = defaultSize?.discount ?? null;
      }
    }

    const allDiscounts = await this.getActiveDiscounts();
    const broadDiscounts = allDiscounts.filter((row: any) => row.scope !== 'brand' &&
      (row.scope === 'all' || row.category_id === materialKey));
    const broadDiscount = this.sortDiscounts(broadDiscounts)[0] ?? null;
    const brandOfferExists = allDiscounts.some((row: any) =>
      row.scope === 'brand' && row.category_id === materialKey,
    );
    let banner: Record<string, any> | null = null;
    if (broadDiscount) {
      const representative = brands.find((brand) => Number(brand.basePrice) > 0);
      const bannerPercent = representative
        ? applyDiscount(Number(representative.basePrice), broadDiscount as any).percentOff
        : broadDiscount.type === 'percent' ? broadDiscount.value : null;
      banner = {
        title: `${this.periodTitle(broadDiscount.period)} discount: ${bannerPercent == null ? `₹${broadDiscount.value}` : `${this.formatPercent(bannerPercent)}%`} off on ${broadDiscount.scope === 'category' ? `all ${materialKey} brands` : 'all categories'}`,
        validity: `Valid till ${this.validUntilLabel(broadDiscount.period)}`,
        periodType: broadDiscount.period,
        scopeType: broadDiscount.scope,
        discountType: broadDiscount.type,
        value: broadDiscount.value,
        validUntil: this.validUntilLabel(broadDiscount.period),
        brandOfferExists,
      };
    }
    const pricingBrands = brands.map((brand) => ({
      ...brand,
      oldPrice: brand.basePrice ?? null,
      newPrice: brand.discountedPrice ?? brand.basePrice ?? null,
      tag: brand.discount?.percentOff == null
        ? null
        : `${this.formatPercent(brand.discount.percentOff)}% off${brand.discount.scopeType === 'brand' ? ' · brand offer' : ''}`,
    }));
    return { categoryId: materialKey, brands: pricingBrands, banner };
  }

  async adminDiscounts(periodType?: string) {
    return this.discounts.find(periodType ? { period: periodType.toLowerCase() } : {}).sort({ period: 1, created_at: -1 }).lean();
  }

  async discountHistoryRows() {
    return this.discountHistory.find().sort({ at: -1 }).limit(100).lean();
  }

  async createDiscount(dto: CreateConstructionDiscountDto, actorId: string) {
    validateDiscount(dto);
    const window = this.periodWindow(dto.periodType.toUpperCase());
    return this.withDiscountTransaction(async (session) => {
      const [row] = await this.discounts.create([{
        period: dto.periodType.toLowerCase(),
        scope: dto.scopeType.toLowerCase(),
        category_id: dto.scopeType === 'ALL' ? undefined : dto.categoryId,
        brand_id: dto.scopeType === 'BRAND' ? dto.brandId?.trim() : undefined,
        type: dto.discountType.toLowerCase(),
        value: dto.value,
        start_at: window.start,
        end_at: window.end,
        active: dto.isActive ?? true,
        created_by: actorId,
      }], { session });
      await this.recordDiscountHistory(row.id, 'created', actorId, undefined, row.toObject(), session);
      return row;
    });
  }

  async updateDiscount(id: string, dto: UpdateConstructionDiscountDto, actorId: string) {
    return this.withDiscountTransaction(async (session) => {
      const current = await this.discounts.findById(id).session(session);
      if (!current) throw new NotFoundException('Discount not found');
      const next = {
        scopeType: (dto.scopeType ?? current.scope).toUpperCase(),
        categoryId: dto.categoryId ?? current.category_id,
        brandId: dto.brandId ?? current.brand_id,
        discountType: (dto.discountType ?? current.type).toUpperCase(),
        value: dto.value ?? current.value,
      };
      validateDiscount(next);
      const before = current.toObject();
      const wasActive = current.active;
      const isToggleOnly = dto.isActive != null && Object.keys(dto).every((key) => key === 'isActive');
      const nextPeriod = (dto.periodType ?? current.period).toUpperCase();
      const window = this.periodWindow(nextPeriod);
      current.period = nextPeriod.toLowerCase();
      current.scope = next.scopeType.toLowerCase();
      current.category_id = next.scopeType === 'ALL' ? undefined : next.categoryId;
      current.brand_id = next.scopeType === 'BRAND' ? next.brandId?.trim() : undefined;
      current.type = next.discountType.toLowerCase();
      current.value = next.value;
      if (!current.created_by) current.created_by = actorId;
      if (!isToggleOnly) {
        current.start_at = window.start;
        current.end_at = window.end;
      }
      if (dto.isActive != null) current.active = dto.isActive;
      await current.save({ session });
      const action = current.active !== wasActive
        ? (dto.isActive ? 'switched_on' : 'switched_off')
        : 'edited';
      await this.recordDiscountHistory(current.id, action, actorId, before, current.toObject(), session);
      return current;
    });
  }

  async deleteDiscount(id: string, actorId: string) {
    return this.withDiscountTransaction(async (session) => {
      const current = await this.discounts.findById(id).session(session);
      if (!current) throw new NotFoundException('Discount not found');
      const before = current.toObject();
      await this.discounts.deleteOne({ _id: id }, { session });
      await this.recordDiscountHistory(id, 'deleted', actorId, before, undefined, session);
      return { deleted: true, id };
    });
  }

  async steelConfig() {
    const defaults = ['Tata Tiscon', 'JSW Neosteel', 'SAIL TMT', 'Jindal Panther'];
    if (!(await this.steelBrands.exists({}))) {
      await this.steelBrands.insertMany(defaults.map((name, sortOrder) => ({
        name,
        min_order_ton: 1,
        sortOrder,
        sizes: [8, 10, 12, 16, 20, 25, 32].map((mm) => ({ mm })),
      })));
    }
    const brands = await this.steelBrands.find({ isActive: true }).sort({ sortOrder: 1, name: 1 }).lean();
    const minimumTon = brands.length ? Math.min(...brands.map((brand) => brand.min_order_ton)) : 1;
    const sizes = [...new Set(brands.flatMap((brand) => brand.sizes.map((size) => size.mm)))].sort((a, b) => a - b);
    return {
      minimumTon,
      sizes,
      brands: brands.map((brand) => ({
        name: brand.name,
        minOrderTon: brand.min_order_ton,
        sizes: brand.sizes.map((size) => ({ mm: size.mm, pricePerTon: size.price_per_ton ?? null })),
      })),
    };
  }

  async updateSteelBrandConfig(name: string, dto: UpdateSteelBrandConfigDto) {
    if (!materialRules.steel.brands.includes(name)) throw new NotFoundException('Steel brand not found');
    const sizes = dto.sizes.map((size) => ({ mm: size.mm, ...(size.pricePerTon != null && { price_per_ton: size.pricePerTon }) }));
    const brand = await this.steelBrands.findOneAndUpdate(
      { name },
      { $set: { min_order_ton: dto.minOrderTon, sizes, isActive: true } },
      { upsert: true, new: true, runValidators: true, setDefaultsOnInsert: true },
    ).lean();
    return { name: brand.name, minOrderTon: brand.min_order_ton, sizes: brand.sizes.map((size) => ({ mm: size.mm, pricePerTon: size.price_per_ton ?? null })) };
  }

  async setCementBrandPrice(brand: string, dto: SetCementBrandPriceDto) {
    if (brand !== dto.brand) throw new BadRequestException('Brand does not match the selected price');
    const update: any = dto.pricePerBag == null
      ? { $unset: { price_per_bag: 1 } }
      : { $set: { price_per_bag: dto.pricePerBag } };
    return this.cementPrices.findOneAndUpdate(
      { brand },
      { ...update, $setOnInsert: { brand } },
      { upsert: true, new: true, runValidators: true },
    ).lean();
  }

  private async getCementPricePerBag(brand: string, categoryId?: any, legacyTotal?: number) {
    let price = await this.cementPrices.findOne({ brand });
    if (price?.price_per_bag === 22500 && brand === 'UltraTech') {
      price.price_per_bag = 225;
      await price.save();
    }
    if (!price && legacyTotal != null && legacyTotal > 0) {
      const perBag = legacyTotal / 100;
      price = await this.cementPrices.findOneAndUpdate(
        { brand },
        { $setOnInsert: { brand, price_per_bag: perBag } },
        { upsert: true, new: true, runValidators: true },
      );
    }
    if (!price && categoryId) {
      const pattern = new RegExp(this.escape(brand), 'i');
      const product = await this.products.findOne({
        categoryId,
        status: 'ACTIVE',
        $or: [{ brand: pattern }, { name: pattern }],
      }).select('regularPrice').lean();
      const totalFor100Bags = product ? Number(product.regularPrice) : 0;
      if (totalFor100Bags > 0) {
        price = await this.cementPrices.findOneAndUpdate(
          { brand },
          { $setOnInsert: { brand, price_per_bag: totalFor100Bags / 100 } },
          { upsert: true, new: true, runValidators: true },
        );
      }
    }
    return price;
  }

  async setGroupDiscount(groupKey: string, dto: SetConstructionDiscountDto) {
    const orders = await this.orders.find({
      groupKey,
      status: ConstructionOrderStatus.GROUP_BUILDING,
    });
    if (!orders.length) throw new ConflictException('This group has no orders waiting for a final discount');
    const baseUnitPrice = dto.unitPrice ?? orders.find((order) => order.unitPrice != null)?.unitPrice;
    if (baseUnitPrice == null || baseUnitPrice <= 0) {
      throw new BadRequestException('Enter the price per unit before setting the final discount');
    }
    const finalUnitPrice = baseUnitPrice * (1 - dto.discountPercent / 100);
    for (const order of orders) {
      order.unitPrice = baseUnitPrice;
      order.baseUnitPrice = baseUnitPrice;
      order.finalDiscountPercent = dto.discountPercent;
      order.finalUnitPrice = finalUnitPrice;
      order.finalPrice = finalUnitPrice * order.quantity * order.unitsPerOrder;
      order.status = ConstructionOrderStatus.FINAL_PRICE_READY;
      await order.save();
      await this.notify(order, 'Final discount ready', 'Your final price is ready to review.', 'CONSTRUCTION_FINAL_PRICE_READY');
    }
    return this.adminGroups();
  }

  async sendDelivery(id: string) {
    const order = await this.orders.findOneAndUpdate(
      {
        _id: id,
        status: ConstructionOrderStatus.DELIVERY_DETAILS_GIVEN,
        deliveryDetails: { $exists: true },
      },
      {
        $set: {
          status: ConstructionOrderStatus.OUT_FOR_DELIVERY,
          outForDeliveryAt: new Date(),
        },
      },
      { new: true },
    );
    if (!order) throw new ConflictException('Customer delivery details are required before dispatch');
    await this.notify(order, 'Order out for delivery', 'Your construction material order is on its way.', 'CONSTRUCTION_OUT_FOR_DELIVERY');
    return this.adminGroups();
  }

  private async notify(order: ConstructionOrder, title: string, message: string, type: string) {
    const orderId = String((order as any)._id);
    const key = `${type.toLowerCase()}:${orderId}`;
    await this.notifications.updateOne(
      { dedupeKey: key },
      {
        $setOnInsert: {
          userId: order.userId,
          title,
          message,
          type,
          data: { constructionOrderId: orderId },
          dedupeKey: key,
        },
      },
      { upsert: true },
    );
  }

  private async getActiveDiscounts() {
    const now = new Date();
    return this.discounts.find({ active: true, start_at: { $lte: now }, end_at: { $gte: now } }).lean();
  }

  private sortDiscounts(rows: any[]) {
    const scopePriority: Record<string, number> = { brand: 0, category: 1, all: 2 };
    const periodPriority: Record<string, number> = { daily: 0, weekly: 1, monthly: 2 };
    return [...rows].sort((a, b) =>
      (scopePriority[a.scope] ?? 3) - (scopePriority[b.scope] ?? 3) ||
      (periodPriority[a.period] ?? 3) - (periodPriority[b.period] ?? 3) ||
        new Date(b.updated_at ?? b.updatedAt ?? b.created_at ?? b.createdAt).getTime() - new Date(a.updated_at ?? a.updatedAt ?? a.created_at ?? a.createdAt).getTime(),
    );
  }

  private async discountedPrice(categoryId: string, brandId: string, basePrice: number) {
    const rows: any[] = await this.getActiveDiscounts();
    const discount = selectDiscount(rows as any[], categoryId, brandId);
    if (!discount) return { price: basePrice, discount: null };
    const { price: discountedPrice, percentOff } = applyDiscount(basePrice, discount);
    return {
      price: discountedPrice,
      discount: {
        id: String(discount._id),
        periodType: discount.period,
        scopeType: discount.scope,
        discountType: discount.type,
        value: discount.value,
        discountedPrice,
        percentOff,
        appliedAt: new Date(),
      },
    };
  }

  private periodWindow(periodType: string) {
    const istOffset = 330 * 60 * 1000;
    const nowIst = new Date(Date.now() + istOffset);
    const year = nowIst.getUTCFullYear();
    const month = nowIst.getUTCMonth();
    let day = nowIst.getUTCDate();
    if (periodType === 'WEEKLY') {
      const mondayOffset = (nowIst.getUTCDay() + 6) % 7;
      day -= mondayOffset;
    }
    const startLocal = periodType === 'MONTHLY'
      ? Date.UTC(year, month, 1)
      : Date.UTC(year, month, day);
    const nextLocal = periodType === 'DAILY'
      ? startLocal + 86400000
      : periodType === 'WEEKLY'
          ? startLocal + 7 * 86400000
          : Date.UTC(year, month + 1, 1);
    return {
      start: new Date(startLocal - istOffset),
      end: new Date(nextLocal - istOffset - 1),
    };
  }

  private validUntilLabel(periodType: string) {
    if (periodType.toUpperCase() === 'DAILY') return '11:59 PM today';
    if (periodType.toUpperCase() === 'WEEKLY') return 'Sunday night';
    return 'the end of this month';
  }

  private periodTitle(periodType: string) {
    if (periodType.toUpperCase() === 'DAILY') return "Today's";
    if (periodType.toUpperCase() === 'WEEKLY') return "This week's";
    return "This month's";
  }

  private formatPercent(value: number) {
    return Number(value.toFixed(2)).toString();
  }

  private async recordDiscountHistory(
    discountId: string,
    action: string,
    actorId: string,
    before?: Record<string, any>,
    after?: Record<string, any>,
    session?: ClientSession,
  ) {
    const actor = await this.users.findById(actorId).select('fullName email').session(session ?? null).lean();
    await this.discountHistory.create([{
      discount_id: discountId,
      action,
      actor: actor?.fullName ?? actor?.email ?? actorId,
      before,
      after,
      at: new Date(),
    }], session ? { session } : undefined);
  }

  private async withDiscountTransaction<T>(work: (session: ClientSession) => Promise<T>): Promise<T> {
    const session = await this.discounts.db.startSession();
    try {
      let result: T;
      await session.withTransaction(async () => {
        result = await work(session);
      });
      return result!;
    } finally {
      await session.endSession();
    }
  }

  private slug(value: string) {
    return value.toLowerCase().trim().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
  }

  private escape(value: string) {
    return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  }
}
