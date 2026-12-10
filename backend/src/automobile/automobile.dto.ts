import { IsEnum, IsNumber, IsObject, IsOptional, IsString, MaxLength, Min } from 'class-validator';
import { AutomobileBookingStatus } from '../database/schemas/marketplace.schemas';

export class UpdateAutomobileBookingDto {
  @IsOptional() @IsEnum(AutomobileBookingStatus) status?: AutomobileBookingStatus;
  @IsOptional() @IsString() @MaxLength(120) plan?: string;
  @IsOptional() @IsString() @MaxLength(120) bank?: string;
  @IsOptional() @IsString() @MaxLength(120) tokenUtr?: string;
  @IsOptional() @IsNumber() @Min(0) onRoadPrice?: number;
  @IsOptional() @IsObject() car?: Record<string, unknown>;
  @IsOptional() @IsObject() loan?: Record<string, unknown>;
  @IsOptional() @IsObject() paperwork?: Record<string, unknown>;
  @IsOptional() @IsObject() deliveryChecklist?: Record<string, unknown>;
}
