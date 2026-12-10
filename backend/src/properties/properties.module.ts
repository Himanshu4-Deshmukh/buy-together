import { Module } from '@nestjs/common';
import { MongooseModule } from '@nestjs/mongoose';
import { RolesGuard } from '../common/roles.guard';
import { Property, PropertySchema } from '../database/schemas/marketplace.schemas';
import { AdminPropertiesController, PropertiesController } from './properties.controller';
import { PropertiesService } from './properties.service';
import { AdminAuditModule } from '../admin/admin-audit.module';
import { CloudinaryModule } from '../cloudinary/cloudinary.module';

@Module({
  imports: [MongooseModule.forFeature([{ name: Property.name, schema: PropertySchema }]), AdminAuditModule, CloudinaryModule],
  controllers: [PropertiesController, AdminPropertiesController],
  providers: [PropertiesService, RolesGuard],
  exports: [PropertiesService],
})
export class PropertiesModule {}
