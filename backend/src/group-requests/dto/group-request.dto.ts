import { ApiProperty } from '@nestjs/swagger';
import { Type } from 'class-transformer';
import { IsDateString, IsInt, IsMongoId, IsNumber, IsOptional, IsString, MaxLength, Min, MinLength } from 'class-validator';
export class CreateGroupRequestDto {
  @ApiProperty() @IsMongoId() categoryId: string;
  @ApiProperty() @IsString() @MinLength(2) productName: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() brand?: string;
  @ApiProperty({ minimum: 1 }) @Type(() => Number) @IsInt() @Min(1) quantity: number;
  @ApiProperty({ minimum: 0 }) @Type(() => Number) @IsNumber() @Min(0) targetPrice: number;
  @ApiProperty() @IsString() location: string;
  @ApiProperty({ format: 'date-time' }) @IsDateString() deadline: string;
  @ApiProperty({ required: false, maxLength: 2000 }) @IsOptional() @IsString() @MaxLength(2000) description?: string;
}
