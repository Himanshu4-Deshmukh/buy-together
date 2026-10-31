import { Body, Controller, Get, Param, Patch, Post, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiProperty, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { IsBoolean, IsOptional, IsString, MinLength } from 'class-validator';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { CategoriesService } from './categories.service';
class CreateCategoryDto {
  @ApiProperty() @IsString() @MinLength(2) name: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() description?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() image?: string;
}
class CategoryActiveDto { @ApiProperty() @IsBoolean() isActive: boolean; }
@ApiTags('Categories') @Controller('categories')
export class CategoriesController {
  constructor(private categories: CategoriesService) {}
  @Get() list() { return this.categories.list(); }
  @Get('admin') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') adminList() { return this.categories.listAll(); }
  @Get(':id') get(@Param('id') id: string) { return this.categories.get(id); }
  @Post() @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') create(@Body() dto: CreateCategoryDto) { return this.categories.create(dto); }
  @Patch(':id') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') setActive(@Param('id') id: string, @Body() dto: CategoryActiveDto) { return this.categories.setActive(id, dto.isActive); }
}
