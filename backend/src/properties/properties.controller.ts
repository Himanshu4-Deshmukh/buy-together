import {
  BadRequestException, Body, Controller, Delete, Get, HttpException,
  Param, Patch, Post, Query, Req, UploadedFile, UseGuards, UseInterceptors,
} from '@nestjs/common';
import { ApiBearerAuth, ApiBody, ApiConsumes, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { FileInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { randomUUID } from 'crypto';
import { mkdir, unlink } from 'fs/promises';
import { basename, extname, join, resolve, sep } from 'path';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import {
  AdminPropertyListQueryDto, CreatePropertyDto, PropertyListQueryDto,
  RemovePropertyImageDto, UpdatePropertyDto,
} from './dto/property.dto';
import { PropertiesService } from './properties.service';
import { PROPERTY_IMAGE_MAX_BYTES, PROPERTY_IMAGE_TYPES, validatePropertyImage } from './property-upload';

const uploadsDirectory = resolve(process.cwd(), 'uploads', 'properties');

@ApiTags('Properties')
@Controller('properties')
export class PropertiesController {
  constructor(private readonly properties: PropertiesService) {}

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
  constructor(private readonly properties: PropertiesService) {}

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
    await Promise.all((property.images ?? []).map(removePropertyFile));
    return { deleted: true, id: String(property._id) };
  }

  @Post(':id/images')
  @ApiConsumes('multipart/form-data')
  @ApiBody({ schema: { type: 'object', properties: { file: { type: 'string', format: 'binary' } } } })
  @UseInterceptors(FileInterceptor('file', {
    storage: diskStorage({
      destination: (_req, _file, callback) => {
        mkdir(uploadsDirectory, { recursive: true }).then(
          () => callback(null, uploadsDirectory),
          (error) => callback(error, uploadsDirectory),
        );
      },
      filename: (_req, file, callback) => callback(null, `${randomUUID()}${extname(file.originalname).toLowerCase()}`),
    }),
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
  async uploadImage(@Param('id') id: string, @UploadedFile() file?: Express.Multer.File) {
    if (!file) throw new BadRequestException('An image file is required');
    const imageUrl = `/uploads/properties/${file.filename}`;
    try {
      return await this.properties.addImage(id, imageUrl);
    } catch (error) {
      await removePropertyFile(imageUrl);
      if (error instanceof HttpException) throw error;
      throw error;
    }
  }

  @Delete(':id/images')
  async removeImage(@Param('id') id: string, @Body() dto: RemovePropertyImageDto) {
    const updated = await this.properties.removeImage(id, dto.imageUrl);
    await removePropertyFile(dto.imageUrl);
    return updated;
  }
}

async function removePropertyFile(imageUrl: string) {
  const filename = basename(imageUrl);
  const filePath = resolve(uploadsDirectory, filename);
  if (!filePath.startsWith(`${uploadsDirectory}${sep}`)) return;
  try {
    await unlink(filePath);
  } catch (error: any) {
    if (error?.code !== 'ENOENT') throw error;
  }
}

export const propertyImageUploadConfig = {
  fileSizeLimit: PROPERTY_IMAGE_MAX_BYTES,
  acceptedTypes: PROPERTY_IMAGE_TYPES,
};
