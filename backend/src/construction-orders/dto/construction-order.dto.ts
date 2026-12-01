import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import {
  IsDateString,
  IsIn,
  IsInt,
  IsNumber,
  IsOptional,
  IsString,
  Matches,
  Max,
  MaxLength,
  Min,
  MinLength,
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

  @ApiProperty({ minimum: 1 })
  @Type(() => Number)
  @IsInt()
  @Min(1)
  quantity: number;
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
