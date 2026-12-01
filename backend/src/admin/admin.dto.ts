import { Type } from 'class-transformer';
import {
  IsIn,
  IsInt,
  IsOptional,
  IsNumber,
  IsString,
  Length,
  Max,
  MaxLength,
  Min,
  ValidateIf,
} from 'class-validator';

export class AdminPaginationDto {
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) page = 1;
  @IsOptional() @Type(() => Number) @IsInt() @Min(1) @Max(50) limit = 20;
}

export class AdminSlotListDto extends AdminPaginationDto {
  @IsOptional() @IsIn(['OPEN', 'CLOSED', 'CANCELLED']) status?: string;
}

export class AdminSellerListDto extends AdminPaginationDto {
  @IsOptional() @IsIn(['PENDING', 'APPROVED', 'REJECTED']) verificationStatus?: string;
}

export class AdminProductListDto extends AdminPaginationDto {
  @IsOptional() @IsIn(['PENDING_APPROVAL', 'ACTIVE', 'REJECTED', 'INACTIVE']) status?: string;
}

export class AdminUserListDto extends AdminPaginationDto {
  @IsOptional() @IsString() @MaxLength(100) q?: string;
  @IsOptional() @IsIn(['CUSTOMER', 'SELLER', 'ADMIN', 'SUPER_ADMIN']) role?: string;
  @IsOptional() @IsIn(['ACTIVE', 'SUSPENDED']) status?: string;
}

export class AdminBookingListDto extends AdminPaginationDto {
  @IsOptional() @IsString() slotId?: string;
  @IsOptional() @IsIn(['PENDING', 'CONFIRMED', 'DELIVERED', 'CANCELLED']) status?: string;
  @IsOptional() @IsIn(['READY', 'BEING_FINALISED']) discountStatus?: string;
  @IsOptional() @IsString() @MaxLength(100) q?: string;
}

export class CancelSlotDto {
  @IsString() @Length(5, 200) reason: string;
}

export class FinalDiscountDto {
  @Type(() => Number) @IsNumber() @Min(0) @Max(100) percent: number;
}

export class UpdateAdminBookingDto {
  @IsOptional() @IsIn(['PENDING', 'CONFIRMED', 'DELIVERED', 'CANCELLED'])
  fulfillmentStatus?: 'PENDING' | 'CONFIRMED' | 'DELIVERED' | 'CANCELLED';

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(300) adminNote?: string;
}

export class AdminUserStatusDto {
  @IsIn(['ACTIVE', 'SUSPENDED']) status: 'ACTIVE' | 'SUSPENDED';
}
