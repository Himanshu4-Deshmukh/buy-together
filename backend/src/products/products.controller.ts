import { BadRequestException, Controller, Get, Post, Query, Param, Body, Req, UseGuards, Patch, UploadedFile, UseInterceptors } from '@nestjs/common';
import { ApiBearerAuth, ApiBody, ApiConsumes, ApiQuery, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { CreateProductDto, ProductAvailabilityDto, UpdateProductDto } from './dto/product.dto';
import { ProductsService } from './products.service';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { FileInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { randomUUID } from 'crypto';
import { extname } from 'path';
import { ApprovedSellerGuard } from './approved-seller.guard';
const acceptedImages: Record<string, string> = { '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.png': 'image/png', '.webp': 'image/webp' };
@ApiTags('Products') @Controller('products')
export class ProductsController {
  constructor(private products: ProductsService) {}
  @Get() @ApiQuery({ name: 'categoryId', required: false }) @ApiQuery({ name: 'search', required: false }) @ApiQuery({ name: 'city', required: false }) @ApiQuery({ name: 'minPrice', required: false, type: Number }) @ApiQuery({ name: 'maxPrice', required: false, type: Number }) @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) list(@Query() query: any) { return this.products.list(query); }
  @Get('showrooms') @ApiQuery({ name: 'city', required: false }) @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) showrooms(@Query() query: any) { return this.products.showrooms(query); }
  @Get(':id') get(@Param('id') id: string) { return this.products.get(id); }
  @Post() @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) create(@Req() req: any, @Body() dto: CreateProductDto) { return this.products.create(req.user.userId, dto); }
  @Post('images') @ApiBearerAuth() @ApiConsumes('multipart/form-data') @ApiBody({ schema: { type: 'object', properties: { file: { type: 'string', format: 'binary' } } } }) @UseGuards(AuthGuard('jwt'), ApprovedSellerGuard) @UseInterceptors(FileInterceptor('file', { storage: diskStorage({ destination: 'uploads/products', filename: (_req, file, cb) => cb(null, `${randomUUID()}${extname(file.originalname).toLowerCase()}`) }), limits: { fileSize: 5 * 1024 * 1024 }, fileFilter: (_req, file, cb) => { const extension = extname(file.originalname).toLowerCase(); return acceptedImages[extension] === file.mimetype ? cb(null, true) : cb(new BadRequestException('Upload a JPG, PNG, or WebP image'), false); } })) async uploadImage(@Req() req: any, @UploadedFile() file: Express.Multer.File) { if (!file) throw new BadRequestException('An image file is required'); return { url: `${req.protocol}://${req.get('host')}/uploads/products/${file.filename}` }; }
  @Patch(':id') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) update(@Param('id') id: string, @Req() req: any, @Body() dto: UpdateProductDto) { return this.products.updateOwn(req.user.userId, id, dto); }
  @Patch(':id/availability') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) availability(@Param('id') id: string, @Req() req: any, @Body() dto: ProductAvailabilityDto) { return this.products.setAvailability(req.user.userId, id, dto.active); }
  @Patch('admin/:id/approve') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') approve(@Param('id') id: string) { return this.products.review(id, true); }
  @Patch('admin/:id/reject') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') reject(@Param('id') id: string) { return this.products.review(id, false); }
}
