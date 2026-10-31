import { ApiProperty, PartialType } from '@nestjs/swagger';
import { IsBoolean, IsOptional, IsString, MaxLength, MinLength } from 'class-validator';
export class AddressDto {
  @ApiProperty() @IsString() @MinLength(2) @MaxLength(30) label: string;
  @ApiProperty() @IsString() @MinLength(2) recipientName: string;
  @ApiProperty() @IsString() @MinLength(8) phone: string;
  @ApiProperty() @IsString() @MinLength(3) line1: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() line2?: string;
  @ApiProperty() @IsString() city: string;
  @ApiProperty() @IsString() state: string;
  @ApiProperty() @IsString() @MinLength(4) @MaxLength(10) pincode: string;
}
export class SetDefaultAddressDto { @ApiProperty() @IsBoolean() isDefault: boolean; }
export class UpdateAddressDto extends PartialType(AddressDto) {}
