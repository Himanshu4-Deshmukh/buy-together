import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsDateString, IsInt, IsMongoId, IsOptional, IsString, MaxLength, Min, MinLength } from 'class-validator';

export class CreateSlotDto {
  @ApiProperty() @IsMongoId() categoryId: string;
  @ApiProperty({ required: false }) @IsOptional() @IsMongoId() productId?: string;
  @ApiProperty() @IsString() @MinLength(2) @MaxLength(150) productName: string;
  @ApiProperty() @IsString() @MinLength(3) @MaxLength(2000) description: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(150) brandModel?: string;
  @ApiProperty({ minimum: 1 }) @Type(() => Number) @IsInt() @Min(1) quantityPerUser: number;
  @ApiProperty({ minimum: 1, required: false, default: 1 }) @IsOptional() @Type(() => Number) @IsInt() @Min(1) minParticipants?: number;
  @ApiProperty() @IsString() @MinLength(2) @MaxLength(100) city: string;
  @ApiProperty({ format: 'date-time' }) @IsDateString() deadline: string;
}

export class JoinSlotDto {
  @ApiProperty({ required: false, minimum: 1 }) @IsOptional() @Type(() => Number) @IsInt() @Min(1) quantityPerUser?: number;
}
