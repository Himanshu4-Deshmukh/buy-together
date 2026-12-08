import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsDateString,
  IsArray,
  IsBoolean,
  IsIn,
  IsNumber,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
  MinLength,
  ValidateNested,
} from 'class-validator';

const MATERIAL_KEYS = ['cement', 'steel', 'sand', 'aggregate', 'bricks'];

export class CreateConstructionOrderDto {
  @ApiProperty({ enum: MATERIAL_KEYS })
  @IsIn(MATERIAL_KEYS)
  materialKey: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(150)
  brand?: string;

  @ApiProperty({ minLength: 2, maxLength: 100 })
  @IsString()
  @MinLength(2)
  @MaxLength(100)
  fullName: string;

  @ApiProperty({ pattern: '^\\d{10}$' })
  @IsString()
  @Matches(/^\d{10}$/)
  mobile: string;

  @ApiProperty({ minimum: 0.5 })
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 1 })
  @Min(0.5)
  quantity: number;

  @ApiProperty({ required: false, enum: [8, 10, 12, 16, 20, 25, 32] })
  @IsOptional()
  @Type(() => Number)
  @IsIn([8, 10, 12, 16, 20, 25, 32])
  sizeMm?: number;

  @ApiProperty({ required: false, minimum: 0.01 })
  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01)
  bookingTotal?: number;

  @ApiProperty({ required: false, minimum: 0.01 })
  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01)
  unitPrice?: number;

  @ApiProperty({ required: false, minimum: 0, maximum: 100 })
  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0)
  @Max(100)
  discountPercent?: number;
}

export class SteelSizePriceDto {
  @ApiProperty({ enum: [8, 10, 12, 16, 20, 25, 32] })
  @Type(() => Number)
  @IsIn([8, 10, 12, 16, 20, 25, 32])
  mm: number;

  @ApiProperty({ required: false, minimum: 0.01 })
  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01)
  pricePerTon?: number;
}

export class UpdateSteelBrandConfigDto {
  @ApiProperty({ minimum: 0.5 })
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 1 })
  @Min(0.5)
  minOrderTon: number;

  @ApiProperty({ type: [SteelSizePriceDto] })
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => SteelSizePriceDto)
  sizes: SteelSizePriceDto[];
}

export class DeliveryDetailsDto {
  @ApiProperty({ minLength: 5, maxLength: 300 })
  @IsString()
  @MinLength(5)
  @MaxLength(300)
  siteAddress: string;

  @ApiProperty({ minLength: 2, maxLength: 100 })
  @IsString()
  @MinLength(2)
  @MaxLength(100)
  city: string;

  @ApiProperty({ pattern: '^\\d{6}$' })
  @IsString()
  @Matches(/^\d{6}$/)
  pincode: string;

  @ApiProperty({ format: 'date' })
  @IsDateString()
  preferredDeliveryDate: string;

  @ApiProperty({ minLength: 2, maxLength: 100 })
  @IsString()
  @MinLength(2)
  @MaxLength(100)
  contactAtSite: string;
}

export class ConfirmConstructionPaymentDto {
  @ApiProperty({ minLength: 1, maxLength: 200 })
  @IsString()
  @MinLength(1)
  @MaxLength(200)
  paymentId: string;

  @ApiProperty({ minimum: 0.01 })
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01)
  amount: number;
}

export class DeliveryAddressDto {
  @ApiProperty({ required: false, maxLength: 100 })
  @IsOptional()
  @IsString()
  @MaxLength(100)
  name?: string;

  @ApiProperty({ required: false, maxLength: 20 })
  @IsOptional()
  @IsString()
  @MaxLength(20)
  mobile?: string;

  @ApiProperty({ minLength: 5, maxLength: 300 })
  @IsString()
  @MinLength(5)
  @MaxLength(300)
  address: string;

  @ApiProperty({ minLength: 2, maxLength: 100 })
  @IsString()
  @MinLength(2)
  @MaxLength(100)
  locality: string;

  @ApiProperty({ minLength: 2, maxLength: 100 })
  @IsString()
  @MinLength(2)
  @MaxLength(100)
  city: string;

  @ApiProperty({ minLength: 2, maxLength: 100 })
  @IsString()
  @MinLength(2)
  @MaxLength(100)
  state: string;

  @ApiProperty({ pattern: '^\\d{6}$' })
  @IsString()
  @Matches(/^\d{6}$/)
  pincode: string;

  @ApiProperty({ required: false, maxLength: 100 })
  @IsOptional()
  @IsString()
  @MaxLength(100)
  landmark?: string;

  @ApiProperty({ enum: ['Site', 'Home', 'Work'] })
  @IsIn(['Site', 'Home', 'Work'])
  type: string;

  @ApiProperty({ enum: ['current'] })
  @IsIn(['current'])
  location: string;

  @ApiProperty({ required: false, maxLength: 20 })
  @IsOptional()
  @IsString()
  @MaxLength(20)
  alternatePhone?: string;
}

export class SetConstructionDiscountDto {
  @ApiProperty({ minimum: 0.01, maximum: 100 })
  @Type(() => Number)
  @IsNumber()
  @Min(0.01)
  @Max(100)
  discountPercent: number;

  @ApiProperty({ required: false, minimum: 0.01 })
  @IsOptional()
  @Type(() => Number)
  @IsNumber()
  @Min(0.01)
  unitPrice?: number;
}

export class SetCementBrandPriceDto {
  @ApiProperty({ enum: ['UltraTech', 'Ambuja', 'Shree', 'ACC', 'Dalmia'] })
  @IsIn(['UltraTech', 'Ambuja', 'Shree', 'ACC', 'Dalmia'])
  brand: string;

  @ApiProperty({ required: false, minimum: 0.01, maximum: 100000 })
  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01)
  @Max(100000)
  pricePerBag?: number;
}

const DISCOUNT_PERIODS = ['DAILY', 'WEEKLY', 'MONTHLY'];
const DISCOUNT_SCOPES = ['ALL', 'CATEGORY', 'BRAND'];
const DISCOUNT_TYPES = ['PERCENT', 'FLAT'];

export class CreateConstructionDiscountDto {
  @ApiProperty({ enum: DISCOUNT_PERIODS })
  @IsIn(DISCOUNT_PERIODS)
  periodType: string;

  @ApiProperty({ enum: DISCOUNT_SCOPES })
  @IsIn(DISCOUNT_SCOPES)
  scopeType: string;

  @ApiProperty({ required: false, enum: MATERIAL_KEYS })
  @IsOptional()
  @IsIn(MATERIAL_KEYS)
  categoryId?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(150)
  brandId?: string;

  @ApiProperty({ enum: DISCOUNT_TYPES })
  @IsIn(DISCOUNT_TYPES)
  discountType: string;

  @ApiProperty({ minimum: 0.01 })
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01)
  value: number;

  @ApiProperty({ default: true })
  @IsOptional()
  @IsBoolean()
  isActive?: boolean;
}

export class UpdateConstructionDiscountDto {
  @ApiProperty({ required: false, enum: DISCOUNT_PERIODS })
  @IsOptional()
  @IsIn(DISCOUNT_PERIODS)
  periodType?: string;

  @ApiProperty({ required: false, enum: DISCOUNT_SCOPES })
  @IsOptional()
  @IsIn(DISCOUNT_SCOPES)
  scopeType?: string;

  @ApiProperty({ required: false, enum: MATERIAL_KEYS })
  @IsOptional()
  @IsIn(MATERIAL_KEYS)
  categoryId?: string;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsString()
  @MaxLength(150)
  brandId?: string;

  @ApiProperty({ required: false, enum: DISCOUNT_TYPES })
  @IsOptional()
  @IsIn(DISCOUNT_TYPES)
  discountType?: string;

  @ApiProperty({ required: false, minimum: 0.01 })
  @IsOptional()
  @Type(() => Number)
  @IsNumber({ maxDecimalPlaces: 2 })
  @Min(0.01)
  value?: number;

  @ApiProperty({ required: false })
  @IsOptional()
  @IsBoolean()
  isActive?: boolean;
}
