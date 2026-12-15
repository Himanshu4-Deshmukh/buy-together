import { Type } from 'class-transformer';
import {
  IsIn,
  IsBoolean,
  IsInt,
  IsOptional,
  IsNumber,
  IsPositive,
  IsMongoId,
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
  @IsOptional() @IsMongoId() categoryId?: string;
}

export class AdminUserListDto extends AdminPaginationDto {
  @IsOptional() @IsString() @MaxLength(100) q?: string;
  @IsOptional() @IsIn(['CUSTOMER', 'ADMIN', 'SUPER_ADMIN']) role?: string;
  @IsOptional() @IsIn(['ACTIVE', 'SUSPENDED']) status?: string;
}

export class AdminBookingListDto extends AdminPaginationDto {
  @IsOptional() @IsString() slotId?: string;
  @IsOptional() @IsIn(['PENDING', 'CONFIRMED', 'PAID_TO_SELLER', 'DISPATCHED', 'OUT_FOR_DELIVERY', 'DELIVERED', 'CANCELLED']) status?: string;
  @IsOptional() @IsIn(['READY', 'BEING_FINALISED']) discountStatus?: string;
  @IsOptional() @IsString() @MaxLength(100) q?: string;
}

export class AdminTokenPaymentListDto extends AdminPaginationDto {
  @IsOptional() @IsIn(['SIMULATED', 'MANUAL', 'RAZORPAY']) mode?: 'SIMULATED' | 'MANUAL' | 'RAZORPAY';
}

export class CancelSlotDto {
  @IsString() @Length(5, 200) reason: string;
}

export class FinalDiscountDto {
  @Type(() => Number) @IsNumber() @Min(0) @Max(100) percent: number;
}

export class UpdateAdminPropertySlotDto {
  @IsOptional() @IsIn(['REQUESTED', 'SCHEDULED', 'COMPLETED']) siteVisitStatus?: 'REQUESTED' | 'SCHEDULED' | 'COMPLETED';
  @IsOptional() @IsString() siteVisitAt?: string;
  @IsOptional() @Type(() => Number) @IsNumber() @Min(1) tokenAmount?: number;
  @IsOptional() @IsString() @MaxLength(100) sellerName?: string;
  @IsOptional() @IsString() @MaxLength(30) sellerPhone?: string;
  @IsOptional() @IsString() @MaxLength(500) sellerPaymentDetails?: string;
}

export class UpdateAdminBookingDto {
  @IsOptional() @Type(() => Number) @IsInt() @Min(0) @Max(7)
  vehicleBookingStep?: number;

  @IsOptional() @IsIn(['PENDING', 'CONFIRMED', 'PAID_TO_SELLER', 'DISPATCHED', 'OUT_FOR_DELIVERY', 'DELIVERED', 'CANCELLED'])
  fulfillmentStatus?: 'PENDING' | 'CONFIRMED' | 'PAID_TO_SELLER' | 'DISPATCHED' | 'OUT_FOR_DELIVERY' | 'DELIVERED' | 'CANCELLED';

  @ValidateIf((_object, value) => value !== undefined)
  @IsString() @MaxLength(300) adminNote?: string;

  @IsOptional() @IsIn(['CONFIRMED', 'DELIVERED']) propertyStatus?: 'CONFIRMED' | 'DELIVERED';
  @IsOptional() @IsString() @MaxLength(120) tokenPaymentReference?: string;
}

export class SetBookingTokenAmountDto {
  @Type(() => Number) @IsNumber() @IsPositive() tokenAmount: number;
}

export class AdminUserStatusDto {
  @IsIn(['ACTIVE', 'SUSPENDED']) status: 'ACTIVE' | 'SUSPENDED';
}
