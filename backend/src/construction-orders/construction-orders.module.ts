import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import {
  Category,
  CategorySchema,
  CementBrandPrice,
  CementBrandPriceSchema,
  SteelBrand,
  SteelBrandSchema,
  ConstructionDiscount,
  ConstructionDiscountSchema,
  ConstructionDiscountHistory,
  ConstructionDiscountHistorySchema,
  ConstructionOrder,
  ConstructionOrderSchema,
  Notification,
  NotificationSchema,
  User,
  UserSchema,
  Product,
  ProductSchema,
} from '../database/schemas/marketplace.schemas';
import { RolesGuard } from '../common/roles.guard';
import { ConstructionOrdersAdminController } from './construction-orders-admin.controller';
import { CategoryPricingController, ConstructionOrdersController } from './construction-orders.controller';
import { ConstructionOrdersService } from './construction-orders.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: ConstructionOrder.name, schema: ConstructionOrderSchema },
      { name: Category.name, schema: CategorySchema },
      { name: CementBrandPrice.name, schema: CementBrandPriceSchema },
      { name: SteelBrand.name, schema: SteelBrandSchema },
      { name: ConstructionDiscount.name, schema: ConstructionDiscountSchema },
      { name: ConstructionDiscountHistory.name, schema: ConstructionDiscountHistorySchema },
      { name: Product.name, schema: ProductSchema },
      { name: Notification.name, schema: NotificationSchema },
      { name: User.name, schema: UserSchema },
    ]),
  ],
  controllers: [ConstructionOrdersController, CategoryPricingController, ConstructionOrdersAdminController],
  providers: [ConstructionOrdersService, RolesGuard],
})
export class ConstructionOrdersModule {}
