import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import {
  Category,
  CategorySchema,
  ConstructionOrder,
  ConstructionOrderSchema,
  Notification,
  NotificationSchema,
  Product,
  ProductSchema,
} from '../database/schemas/marketplace.schemas';
import { RolesGuard } from '../common/roles.guard';
import { ConstructionOrdersAdminController } from './construction-orders-admin.controller';
import { ConstructionOrdersController } from './construction-orders.controller';
import { ConstructionOrdersService } from './construction-orders.service';

@Module({
  imports: [
    MongooseModule.forFeature([
      { name: ConstructionOrder.name, schema: ConstructionOrderSchema },
      { name: Category.name, schema: CategorySchema },
      { name: Product.name, schema: ProductSchema },
      { name: Notification.name, schema: NotificationSchema },
    ]),
  ],
  controllers: [ConstructionOrdersController, ConstructionOrdersAdminController],
  providers: [ConstructionOrdersService, RolesGuard],
})
export class ConstructionOrdersModule {}
