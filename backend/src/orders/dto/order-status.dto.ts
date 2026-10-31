import { ApiProperty } from '@nestjs/swagger';
import { IsIn } from 'class-validator';
export class SellerOrderStatusDto {
  @ApiProperty({ enum: ['PROCESSING', 'COMPLETED'] }) @IsIn(['PROCESSING', 'COMPLETED']) orderStatus: 'PROCESSING' | 'COMPLETED';
}
