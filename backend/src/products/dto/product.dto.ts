import { ApiProperty, PartialType } from '@nestjs/swagger';
import { IsArray, IsBoolean, IsMongoId, IsNumber, IsObject, IsOptional, IsString, Max, Min, MinLength } from 'class-validator';
import { Type } from 'class-transformer';
export class CreateProductDto {
  @ApiProperty() @IsMongoId() categoryId: string;
  @ApiProperty() @IsString() @MinLength(2) name: string;
  @ApiProperty() @IsString() @MinLength(3) description: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() brand?: string;
  @ApiProperty({ type: [String], required: false }) @IsOptional() @IsArray() @IsString({ each: true }) images?: string[];
  @ApiProperty({ type: Object, required: false }) @IsOptional() @IsObject() specifications?: Record<string, unknown>;
  @ApiProperty({ minimum: 0 }) @Type(() => Number) @IsNumber() @Min(0) regularPrice: number;
  @ApiProperty({ minimum: 0.01, maximum: 100, required: false }) @IsOptional() @Type(() => Number) @IsNumber() @Min(0.01) @Max(100) maxDiscountPercent?: number;
  @ApiProperty({ minimum: 0, required: false }) @IsOptional() @Type(() => Number) @IsNumber() @Min(0) stockQuantity?: number;
  @ApiProperty() @IsString() city: string;
}
export class UpdateProductDto extends PartialType(CreateProductDto) {}
export class ProductAvailabilityDto {
  @ApiProperty() @IsBoolean() active: boolean;
}
