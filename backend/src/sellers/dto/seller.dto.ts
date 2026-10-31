import { ApiProperty, PartialType } from '@nestjs/swagger';
import { IsOptional, IsString, MaxLength, MinLength } from 'class-validator';
export class SellerApplicationDto {
  @ApiProperty() @IsString() @MinLength(2) @MaxLength(150) businessName: string;
  @ApiProperty({ example: 'SHOWROOM' }) @IsString() businessType: string;
  @ApiProperty() @IsString() @MinLength(5) businessAddress: string;
  @ApiProperty() @IsString() city: string;
  @ApiProperty() @IsString() state: string;
  @ApiProperty() @IsString() @MaxLength(10) pincode: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() gstNumber?: string;
  @ApiProperty({ type: [String], required: false }) @IsOptional() documents?: string[];
}

export class UpdateSellerProfileDto extends PartialType(SellerApplicationDto) {}
