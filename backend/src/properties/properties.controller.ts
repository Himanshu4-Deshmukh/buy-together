import {
  BadRequestException, Body, Controller, Delete, Get, HttpException, InternalServerErrorException,
  Param, Patch, Post, Query, Req, UploadedFile, UseGuards, UseInterceptors,
} from '@nestjs/common';
import { ApiBearerAuth, ApiBody, ApiConsumes, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { FileInterceptor } from '@nestjs/platform-express';
import { memoryStorage } from 'multer';
import { randomUUID } from 'crypto';
import { CloudinaryService } from '../cloudinary/cloudinary.service';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { AdminPropertyListQueryDto, CreatePropertyDto, PropertyListQueryDto, RemovePropertyImageDto, UpdatePropertyDto } from './dto/property.dto';
import { PropertiesService } from './properties.service';
import { PROPERTY_IMAGE_MAX_BYTES, PROPERTY_IMAGE_TYPES, validatePropertyImage } from './property-upload';

@ApiTags('Properties')
@Controller('properties')
export class PropertiesController {
  constructor(
    private readonly properties: PropertiesService,
    private readonly cloudinary: CloudinaryService,
  ) {}

  @Get()
  list(@Query() query: PropertyListQueryDto) {
    return this.properties.listPublic(query);
  }

  @Get(':id')
  get(@Param('id') id: string) {
    return this.properties.getPublic(id);
  }
}

@ApiTags('Admin Properties')
@ApiBearerAuth()
@UseGuards(AuthGuard('jwt'), RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
@Controller('admin/properties')
export class AdminPropertiesController {
  constructor(
    private readonly properties: PropertiesService,
    private readonly cloudinary: CloudinaryService,
  ) {}

  @Get()
  list(@Query() query: AdminPropertyListQueryDto) {
    return this.properties.listAdmin(query);
  }

  @Post()
  create(@Req() req: any, @Body() dto: CreatePropertyDto) {
    return this.properties.create(dto, req.user.userId);
  }

  @Patch(':id')
  update(@Param('id') id: string, @Body() dto: UpdatePropertyDto) {
    return this.properties.update(id, dto);
  }

  @Delete(':id')
  async delete(@Param('id') id: string, @Req() req: any) {
    const property = await this.properties.delete(id, req.user.userId);
    await Promise.all((property.publicIds ?? []).map((pubId) => this.cloudinary.deleteImage(pubId)));
    return { deleted: true, id: String(property._id) };
  }

  @Post(':id/images')
  @ApiConsumes('multipart/form-data')
  @ApiBody({ schema: { type: 'object', properties: { file: { type: 'string', format: 'binary' } } } })
  @UseInterceptors(FileInterceptor('file', {
    storage: memoryStorage(),
    limits: { fileSize: PROPERTY_IMAGE_MAX_BYTES },
    fileFilter: (_req, file, callback) => {
      try {
        validatePropertyImage(file);
        callback(null, true);
      } catch (error) {
        callback(error as Error, false);
      }
    },
  }))
  async uploadImage(@Param('id') id: string, @Req() req: any, @UploadedFile() file?: Express.Multer.File) {
    const requestId = this.getRequestId(req);
    console.info(`[property-image-upload] requestId=${requestId} endpoint=reached propertyId=${id}`);
    try {
      if (!file) throw new BadRequestException('An image file is required');
      const bufferLength = Buffer.isBuffer(file.buffer) ? file.buffer.length : 0;
      console.info(`[property-image-upload] requestId=${requestId} fileReceived=true bufferExists=${bufferLength > 0} fileSize=${file.size} bufferSize=${bufferLength} mimetype=${file.mimetype}`);
      if (bufferLength === 0) throw new BadRequestException('The uploaded image is empty');

      console.info(`[property-image-upload] requestId=${requestId} cloudinary=started folder=buy-together/properties`);
      const result = await this.cloudinary.uploadImage(file, 'buy-together/properties');
      console.info(`[property-image-upload] requestId=${requestId} cloudinary=success secure_url=${result.secure_url} public_id=${result.public_id}`);

      const updated = await this.properties.addImage(id, result.secure_url, result.public_id);
      console.info(`[property-image-upload] requestId=${requestId} mongodb=update_success propertyId=${id}`);
      return updated;
    } catch (error) {
      const message = this.safeErrorMessage(error);
      console.error(`[property-image-upload] requestId=${requestId} failed=${message}`);
      if (error instanceof HttpException) throw error;
      throw new InternalServerErrorException(`Property image upload failed (request ${requestId})`);
    }
  }

  private getRequestId(req: any): string {
    const supplied = req?.headers?.['x-request-id'];
    if (typeof supplied === 'string' && /^[a-zA-Z0-9._-]{1,80}$/.test(supplied)) return supplied;
    return randomUUID();
  }

  private safeErrorMessage(error: unknown): string {
    const raw = error instanceof Error ? error.message : String(error);
    return [process.env.CLOUDINARY_API_SECRET, process.env.CLOUDINARY_API_KEY]
      .filter((secret): secret is string => Boolean(secret))
      .reduce((message, secret) => message.split(secret).join('[REDACTED]'), raw);
  }

  @Delete(':id/images')
  async removeImage(@Param('id') id: string, @Body() dto: RemovePropertyImageDto) {
    const updated = await this.properties.removeImage(id, dto.imageUrl);
    await this.cloudinary.deleteImage(dto.publicId);
    return updated;
  }
}

export const propertyImageUploadConfig = {
  fileSizeLimit: PROPERTY_IMAGE_MAX_BYTES,
  acceptedTypes: PROPERTY_IMAGE_TYPES,
};
