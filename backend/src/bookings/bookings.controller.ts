import { Body, Controller, Get, Param, Patch, Post, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { BookingsService } from './bookings.service';
import { IsIn, IsOptional, IsString, Length } from 'class-validator';

class SellerPaymentReferenceDto { @IsString() @Length(3, 120) paymentReference: string; @IsOptional() @IsIn(['BOOKING', 'FINAL']) paymentType?: 'BOOKING' | 'FINAL'; }
class DemoTokenPaymentDto { @IsIn(['UPI', 'CARD', 'BANK_TRANSFER']) paymentMethod: 'UPI' | 'CARD' | 'BANK_TRANSFER'; }

@ApiTags('Bookings') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) @Controller('bookings')
export class BookingsController {
  constructor(private readonly bookings: BookingsService) {}
  @Get('me') mine(@Req() req: any) { return this.bookings.mine(req.user.userId); }
  @Get(':id') get(@Param('id') id: string, @Req() req: any) { return this.bookings.get(id, req.user.userId); }
  @Post(':id/site-visit') requestSiteVisit(@Param('id') id: string, @Req() req: any) { return this.bookings.requestSiteVisit(id, req.user.userId); }
  @Post(':id/simulate-token-payment') simulateToken(@Param('id') id: string, @Req() req: any, @Body() dto: DemoTokenPaymentDto) { return this.bookings.simulateTokenPayment(id, req.user.userId, dto.paymentMethod); }
  @Patch(':id/seller-payment') reportSellerPayment(@Param('id') id: string, @Req() req: any, @Body() dto: SellerPaymentReferenceDto) { return this.bookings.reportSellerPayment(id, req.user.userId, dto.paymentReference, dto.paymentType); }
}
