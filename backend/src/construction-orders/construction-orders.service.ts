import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import {
  Category,
  ConstructionOrder,
  ConstructionOrderStatus,
  Notification,
  Product,
} from '../database/schemas/marketplace.schemas';
import {
  CreateConstructionOrderDto,
  DeliveryDetailsDto,
  SetConstructionDiscountDto,
} from './dto/construction-order.dto';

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
    min: 2,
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

@Injectable()
export class ConstructionOrdersService {
  constructor(
    @InjectModel(ConstructionOrder.name)
    private readonly orders: Model<ConstructionOrder>,
    @InjectModel(Category.name) private readonly categories: Model<Category>,
    @InjectModel(Product.name) private readonly products: Model<Product>,
    @InjectModel(Notification.name)
    private readonly notifications: Model<Notification>,
  ) {}

  async create(userId: string, dto: CreateConstructionOrderDto) {
    const rule = materialRules[dto.materialKey];
    if (!rule) throw new BadRequestException('Choose a supported material');
    if (dto.quantity < rule.min) {
      throw new BadRequestException(`Minimum order is ${rule.min} ${rule.unit}`);
    }
    const brand = rule.brands.length
      ? rule.brands.find((item) => item === dto.brand)
      : dto.materialKey === 'sand'
          ? 'Sand'
          : dto.materialKey === 'aggregate'
              ? 'Aggregate'
              : undefined;
    if (!brand) throw new BadRequestException('Choose a valid brand');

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
      .select('regularPrice')
      .lean();
    const groupKey = `${dto.materialKey}:${this.slug(brand)}`;
    const existingTerms: any = await this.orders
      .findOne({ groupKey, finalDiscountPercent: { $exists: true } })
      .sort({ createdAt: -1 })
      .lean();
    const listedPrice = product ? Number(product.regularPrice) : undefined;
    const unitPrice = existingTerms?.unitPrice ??
      (listedPrice != null && listedPrice > 0 ? listedPrice : undefined);
    const finalDiscountPercent = existingTerms?.finalDiscountPercent;
    const finalUnitPrice = finalDiscountPercent == null || unitPrice == null
      ? undefined
      : unitPrice * (1 - Number(finalDiscountPercent) / 100);
    const order = await this.orders.create({
      userId,
      categoryId: category._id,
      materialKey: dto.materialKey,
      brand,
      fullName: dto.fullName.trim(),
      mobile: dto.mobile,
      quantity: dto.quantity,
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

  private slug(value: string) {
    return value.toLowerCase().trim().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '');
  }

  private escape(value: string) {
    return value.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
  }
}
