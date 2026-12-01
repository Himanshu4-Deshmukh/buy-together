import { PartialType } from '@nestjs/mapped-types';
import { ApiProperty, ApiPropertyOptional } from '@nestjs/swagger';
import { Transform, Type } from 'class-transformer';
import {
  ArrayMaxSize, IsArray, IsBoolean, IsEnum, IsInt, IsOptional,
  IsString, Length, Matches, Max, MaxLength, Min,
} from 'class-validator';
import { PropertyStatus, PropertyType } from '../../database/schemas/marketplace.schemas';

const relativeImagePath = /^\/uploads\/properties\/[a-zA-Z0-9_-]+\.(?:jpe?g|png|webp)$/i;

export class CreatePropertyDto {
  @ApiProperty({ enum: PropertyType }) @IsEnum(PropertyType) type: PropertyType;
  @ApiProperty() @IsString() @Length(3, 80) title: string;
  @ApiProperty() @IsString() @Length(2, 80) locality: string;
  @ApiProperty() @IsString() @Length(2, 60) city: string;
  @ApiProperty() @Type(() => Number) @IsInt() @Min(1) @Max(100000000000) priceInr: number;
  @ApiProperty() @Type(() => Number) @IsInt() @Min(1) @Max(10000000) areaSqFt: number;
  @ApiPropertyOptional() @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(20) bedrooms?: number;
  @ApiProperty() @IsString() @Length(10, 1500) description: string;
  @ApiPropertyOptional({ type: [String], maxItems: 5 }) @IsOptional() @IsArray() @ArrayMaxSize(5) @IsString({ each: true }) @Matches(relativeImagePath, { each: true }) images?: string[];
  @ApiPropertyOptional() @IsOptional() @IsString() @MaxLength(40) reraNumber?: string;
  @ApiPropertyOptional() @IsOptional() @IsString() @Matches(/^\+?\d{10,15}$/) contactPhone?: string;
  @ApiPropertyOptional() @IsOptional() @IsBoolean() isFeatured?: boolean;
  @ApiPropertyOptional() @IsOptional() @IsBoolean() isSample?: boolean;
  @ApiPropertyOptional({ enum: PropertyStatus }) @IsOptional() @IsEnum(PropertyStatus) status?: PropertyStatus;
}

export class UpdatePropertyDto extends PartialType(CreatePropertyDto) {}

export class PropertyListQueryDto {
  @ApiPropertyOptional({ enum: PropertyType }) @IsOptional() @IsEnum(PropertyType) type?: PropertyType;
  @ApiPropertyOptional() @IsOptional() @IsString() city?: string;
  @ApiPropertyOptional() @IsOptional() @IsString() q?: string;
  @ApiPropertyOptional() @IsOptional() @Type(() => Number) @IsInt() @Min(0) minPrice?: number;
  @ApiPropertyOptional() @IsOptional() @Type(() => Number) @IsInt() @Min(0) maxPrice?: number;
  @ApiPropertyOptional() @IsOptional() @Transform(({ value }) => value === true || value === 'true') @IsBoolean() featured?: boolean;
  @ApiPropertyOptional({ enum: ['newest', 'priceAsc', 'priceDesc'] }) @IsOptional() @IsEnum(['newest', 'priceAsc', 'priceDesc']) sort?: 'newest' | 'priceAsc' | 'priceDesc';
  @ApiPropertyOptional() @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(50) limit?: number;
  @ApiPropertyOptional() @IsOptional() @Type(() => Number) @IsInt() @Min(1) page?: number;
}

export class AdminPropertyListQueryDto extends PropertyListQueryDto {
  @ApiPropertyOptional({ enum: PropertyStatus }) @IsOptional() @IsEnum(PropertyStatus) status?: PropertyStatus;
}

export class RemovePropertyImageDto {
  @ApiProperty() @IsString() @Matches(relativeImagePath) imageUrl: string;
}

export const PROPERTY_IMAGE_PATH_PATTERN = relativeImagePath;
