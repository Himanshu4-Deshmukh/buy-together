import { Body, Controller, Get, Param, Patch, Post, Query, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiProperty, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { Transform } from 'class-transformer';
import { Type } from 'class-transformer';
import { IsBoolean, IsEnum, IsInt, IsOptional, IsString, Length, Max, MaxLength, Min } from 'class-validator';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { CategoryKind } from '../database/schemas/marketplace.schemas';
import { AdminPaginationDto } from '../admin/admin.dto';
import { CategoriesService } from './categories.service';
class CreateCategoryDto {
  @ApiProperty() @Transform(({ value }) => typeof value === 'string' ? value.trim() : value) @IsString() @Length(2, 60) name: string;
  @ApiProperty({ required: false, maxLength: 200 }) @IsOptional() @IsString() @MaxLength(200) description?: string;
  @ApiProperty({ enum: CategoryKind, required: false, default: CategoryKind.SLOT }) @IsOptional() @IsEnum(CategoryKind) kind = CategoryKind.SLOT;
  @ApiProperty({ required: false }) @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(100000) sortOrder?: number;
}
class CategoryActiveDto { @ApiProperty() @IsBoolean() isActive: boolean; }
@ApiTags('Categories') @Controller('categories')
export class CategoriesController {
  constructor(private categories: CategoriesService) {}
  @Get() list() { return this.categories.list(); }
  @Get('admin') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') adminList(@Query('page') page?: number, @Query('limit') limit?: number) { return this.categories.listAll(page, limit); }
  @Get(':id') get(@Param('id') id: string) { return this.categories.get(id); }
  @Post() @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') create(@Body() dto: CreateCategoryDto, @Req() req: any) { return this.categories.create(dto, req.user.userId); }
  @Patch(':id') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') setActive(@Param('id') id: string, @Body() dto: CategoryActiveDto) { return this.categories.setActive(id, dto.isActive); }
}

@ApiTags('Admin Categories')
@ApiBearerAuth()
@UseGuards(AuthGuard('jwt'), RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
@Controller('admin/categories')
export class AdminCategoriesController {
  constructor(private readonly categories: CategoriesService) {}

  @Get() list(@Query() query: AdminPaginationDto) {
    return this.categories.listAll(query.page, query.limit);
  }

  @Post() create(@Body() dto: CreateCategoryDto, @Req() req: any) {
    return this.categories.create(dto, req.user.userId);
  }
}
