import { ApiProperty } from '@nestjs/swagger';
import { Transform, Type } from 'class-transformer';
import { IsDateString, IsIn, IsInt, IsMongoId, IsNumber, IsOptional, IsString, Matches, Max, MaxLength, Min, MinLength } from 'class-validator';

export class CreateSlotDto {
  @ApiProperty() @IsMongoId() categoryId: string;
  @ApiProperty({ required: false }) @IsOptional() @IsMongoId() productId?: string;
  @ApiProperty() @Transform(({ value }) => typeof value === 'string' ? value.trim() : value) @IsString() @Matches(/^(?=.{3,80}$)\S+(?:\s+\S+)+$/, { message: 'Please write brand and model, e.g. Asus TUF F15' }) productName: string;
  @ApiProperty({ required: false, maxLength: 300 }) @IsOptional() @IsString() @MaxLength(300) description?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(150) brandModel?: string;
  @ApiProperty({ required: false, enum: ['cement', 'steel', 'sand', 'aggregate', 'bricks'] }) @IsOptional() @IsIn(['cement', 'steel', 'sand', 'aggregate', 'bricks']) materialKey?: string;
  @ApiProperty({ minimum: 1 }) @Type(() => Number) @IsInt() @Min(1) quantityPerUser: number;
  @ApiProperty({ required: false, minimum: 0.01 }) @IsOptional() @Type(() => Number) @IsNumber() @Min(0.01) unitPrice?: number;
  @ApiProperty({ required: false, minimum: 0.01, maximum: 100 }) @IsOptional() @Type(() => Number) @IsNumber() @Min(0.01) @Max(100) discountTargetPercent?: number;
  @ApiProperty({ minimum: 1, required: false, default: 1 }) @IsOptional() @Type(() => Number) @IsInt() @Min(1) minParticipants?: number;
  @ApiProperty() @IsString() @MinLength(2) @MaxLength(100) city: string;
  @ApiProperty({ required: false, format: 'date-time' }) @IsOptional() @IsDateString() deadline?: string;
  @ApiProperty({ required: false, format: 'date' }) @IsOptional() @IsString() @Matches(/^\d{4}-\d{2}-\d{2}$/) lastDate?: string;
}

export class JoinSlotDto {
  @ApiProperty({ required: false, minimum: 1 }) @IsOptional() @Type(() => Number) @IsInt() @Min(1) quantityPerUser?: number;
}
