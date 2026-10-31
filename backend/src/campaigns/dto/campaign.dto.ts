import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { ArrayMinSize, IsArray, IsDateString, IsInt, IsMongoId, IsNumber, IsOptional, IsString, Min, MinLength, ValidateNested } from 'class-validator';

export class PriceTierDto {
  @ApiProperty({ minimum: 1 }) @Type(() => Number) @IsInt() @Min(1) buyers: number;
  @ApiProperty({ minimum: 0 }) @Type(() => Number) @IsNumber() @Min(0) unitPrice: number;
}
export class CreateCampaignDto {
  @ApiProperty() @IsMongoId() productId: string;
  @ApiProperty() @IsString() @MinLength(3) title: string;
  @ApiProperty() @IsString() @MinLength(3) description: string;
  @ApiProperty({ minimum: 1 }) @Type(() => Number) @IsInt() @Min(1) minimumBuyers: number;
  @ApiProperty({ minimum: 1 }) @Type(() => Number) @IsInt() @Min(1) maximumBuyers: number;
  @ApiProperty({ type: [PriceTierDto] }) @IsArray() @ArrayMinSize(1) @ValidateNested({ each: true }) @Type(() => PriceTierDto) priceTiers: PriceTierDto[];
  @ApiProperty({ format: 'date-time' }) @IsDateString() deadline: string;
  @ApiProperty() @IsString() location: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() termsAndConditions?: string;
}
export class JoinCampaignDto {
  @ApiProperty({ minimum: 1, maximum: 1, default: 1, description: 'MVP limit: one unit per customer per campaign.' }) @Type(() => Number) @IsInt() @Min(1) quantity: number;
}
