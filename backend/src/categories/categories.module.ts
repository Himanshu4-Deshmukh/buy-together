import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { Category, CategorySchema } from '../database/schemas/marketplace.schemas';
import { AdminCategoriesController, CategoriesController } from './categories.controller';
import { CategoriesService } from './categories.service';
import { RolesGuard } from '../common/roles.guard';
import { AdminAuditModule } from '../admin/admin-audit.module';
@Module({ imports: [MongooseModule.forFeature([{ name: Category.name, schema: CategorySchema }]), AdminAuditModule], controllers: [CategoriesController, AdminCategoriesController], providers: [CategoriesService, RolesGuard] })
export class CategoriesModule {}
