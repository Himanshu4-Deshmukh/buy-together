import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Category, CategorySchema, Product, ProductSchema, SellerProfile, SellerProfileSchema } from '../database/schemas/marketplace.schemas';
import { ProductsController } from './products.controller';
import { ProductsService } from './products.service';
import { RolesGuard } from '../common/roles.guard';
import { ApprovedSellerGuard } from './approved-seller.guard';
import { CloudinaryModule } from '../cloudinary/cloudinary.module';
@Module({ imports: [CloudinaryModule, MongooseModule.forFeature([{ name: Product.name, schema: ProductSchema }, { name: Category.name, schema: CategorySchema }, { name: SellerProfile.name, schema: SellerProfileSchema }])], controllers: [ProductsController], providers: [ProductsService, RolesGuard, ApprovedSellerGuard] })
export class ProductsModule {}
