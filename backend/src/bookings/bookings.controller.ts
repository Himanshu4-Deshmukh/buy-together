import { BadRequestException, Body, Controller, Get, Headers, HttpCode, Param, Post, Query, Req, Res, UploadedFile, UploadedFiles, UseGuards, UseInterceptors } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { FileFieldsInterceptor, FileInterceptor } from '@nestjs/platform-express';
import { memoryStorage } from 'multer';
import type { Response } from 'express';
import { BookingsService } from './bookings.service';
import { IsDateString, IsIn, IsNumber, IsString, Length, Min } from 'class-validator';

class DemoTokenPaymentDto { @IsIn(['UPI', 'CARD', 'BANK_TRANSFER']) paymentMethod: 'UPI' | 'CARD' | 'BANK_TRANSFER'; }
class VerifyTokenPaymentDto {
  @IsString() @Length(1, 100) razorpay_order_id: string;
  @IsString() @Length(1, 100) razorpay_payment_id: string;
  @IsString() @Length(64, 64) razorpay_signature: string;
}
class FinalOfferResponseDto { @IsIn(['ACCEPTED', 'REJECTED']) response: 'ACCEPTED' | 'REJECTED'; }
class BookingDocumentsDto { @IsIn(['BUSINESS', 'JOB']) incomeType: 'BUSINESS' | 'JOB'; }
class ShowroomVisitDto { @IsDateString() visitAt: string; }
class DownPaymentOrderDto { @IsNumber({ maxDecimalPlaces: 2 }) @Min(0.01) amount: number; }

const documentFields = ['aadhar', 'pan', 'income', 'bankPrep'] as const;
const allowedDocumentMimeTypes = new Set([
  'application/pdf',
  'image/jpeg',
  'image/png',
  'image/webp',
]);

@ApiTags('Bookings') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) @Controller('bookings')
export class BookingsController {
  constructor(private readonly bookings: BookingsService) {}
  @Get(['', 'me']) mine(@Req() req: any) { return this.bookings.mine(req.user.userId); }
  @Get(':id') get(@Param('id') id: string, @Req() req: any) { return this.bookings.get(id, req.user.userId); }
  @Post(':id/token-payment/order')
  createTokenPaymentOrder(@Param('id') id: string, @Req() req: any) {
    return this.bookings.createTokenPaymentOrder(id, req.user.userId);
  }
  @Post(':id/token-payment/verify')
  verifyTokenPayment(@Param('id') id: string, @Req() req: any, @Body() dto: VerifyTokenPaymentDto) {
    return this.bookings.verifyTokenPayment(id, req.user.userId, dto);
  }
  @Get(':id/receipt')
  receipt(@Param('id') id: string, @Req() req: any) {
    return this.bookings.getTokenReceipt(id, req.user.userId);
  }
  @Get(':id/receipt/pdf')
  async receiptPdf(@Param('id') id: string, @Req() req: any, @Res() response: Response) {
    const pdf = await this.bookings.getTokenReceiptPdf(id, req.user.userId);
    response.set({
      'Content-Type': 'application/pdf',
      'Content-Disposition': `attachment; filename="token-receipt-${id}.pdf"`,
      'Content-Length': pdf.length,
    });
    response.send(pdf);
  }
  @Post(':id/down-payment/order')
  createDownPaymentOrder(@Param('id') id: string, @Req() req: any, @Body() dto: DownPaymentOrderDto) {
    return this.bookings.createDownPaymentOrder(id, req.user.userId, dto.amount);
  }
  @Post(':id/down-payment/cash')
  recordCashDownPayment(@Param('id') id: string, @Req() req: any, @Body() dto: DownPaymentOrderDto) {
    return this.bookings.recordCashDownPayment(id, req.user.userId, dto.amount);
  }
  @Post(':id/down-payment/verify')
  verifyDownPayment(@Param('id') id: string, @Req() req: any, @Body() dto: VerifyTokenPaymentDto) {
    return this.bookings.verifyDownPayment(id, req.user.userId, dto);
  }
  @Get(':id/down-payment/receipt')
  downPaymentReceipt(@Param('id') id: string, @Req() req: any, @Query('paymentId') paymentId?: string) {
    return this.bookings.getDownPaymentReceipt(id, req.user.userId, paymentId);
  }
  @Get(':id/down-payment/receipt/pdf')
  async downPaymentReceiptPdf(@Param('id') id: string, @Req() req: any, @Res() response: Response, @Query('paymentId') paymentId?: string) {
    const pdf = await this.bookings.getDownPaymentReceiptPdf(id, req.user.userId, paymentId);
    response.set({
      'Content-Type': 'application/pdf',
      'Content-Disposition': `attachment; filename="down-payment-receipt-${id}.pdf"`,
      'Content-Length': pdf.length,
    });
    response.send(pdf);
  }
  @Post(':id/documents')
  @UseInterceptors(FileFieldsInterceptor(
    documentFields.map((name) => ({ name, maxCount: 1 })),
    {
      storage: memoryStorage(),
      limits: { fileSize: 8 * 1024 * 1024, files: documentFields.length },
      fileFilter: (_req, file, callback) => {
        if (!allowedDocumentMimeTypes.has(file.mimetype)) {
          callback(new BadRequestException('Only PDF, JPG, PNG, and WebP documents are allowed.'), false);
          return;
        }
        callback(null, true);
      },
    },
  ))
  submitDocuments(
    @Param('id') id: string,
    @Req() req: any,
    @Body() dto: BookingDocumentsDto,
    @UploadedFiles() files: Record<string, Express.Multer.File[]>,
  ) {
    return this.bookings.submitDocuments(id, req.user.userId, dto.incomeType, files);
  }
  @Post(':id/paperwork/agreement')
  @UseInterceptors(FileInterceptor('file', {
    storage: memoryStorage(),
    limits: { fileSize: 8 * 1024 * 1024 },
    fileFilter: (_req, file, callback) => {
      if (!allowedDocumentMimeTypes.has(file.mimetype)) {
        callback(new BadRequestException('Only PDF, JPG, PNG, and WebP documents are allowed.'), false);
        return;
      }
      callback(null, true);
    },
  }))
  uploadAgreement(@Param('id') id: string, @Req() req: any, @UploadedFile() file: Express.Multer.File) {
    return this.bookings.uploadVehicleAgreement(id, req.user.userId, file);
  }
  @Post(':id/site-visit') requestSiteVisit(@Param('id') id: string, @Req() req: any) { return this.bookings.requestSiteVisit(id, req.user.userId); }
  @Post(':id/showroom-visit') scheduleShowroomVisit(@Param('id') id: string, @Req() req: any, @Body() dto: ShowroomVisitDto) { return this.bookings.scheduleShowroomVisit(id, req.user.userId, dto.visitAt); }
  @Post(':id/offer-response') respondToOffer(@Param('id') id: string, @Req() req: any, @Body() dto: FinalOfferResponseDto) { return this.bookings.respondToFinalOffer(id, req.user.userId, dto.response); }
  @Post(':id/token-payment-link') createTokenPaymentLink(@Param('id') id: string, @Req() req: any) { return this.bookings.createTokenPaymentLink(id, req.user.userId); }
  @Post(':id/simulate-token-payment') simulateToken(@Param('id') id: string, @Req() req: any, @Body() dto: DemoTokenPaymentDto) { return this.bookings.simulateTokenPayment(id, req.user.userId, dto.paymentMethod); }
}

@ApiTags('Payment webhooks')
@Controller('webhooks/razorpay')
export class RazorpayWebhookController {
  constructor(private readonly bookings: BookingsService) {}

  @Post('payment-link')
  @HttpCode(200)
  receive(@Req() req: any, @Headers('x-razorpay-signature') signature?: string) {
    return this.bookings.receiveRazorpayWebhook(req.rawBody, signature);
  }

  @Post('token-payment')
  @HttpCode(200)
  receiveTokenPayment(@Req() req: any, @Headers('x-razorpay-signature') signature?: string) {
    return this.bookings.receiveTokenPaymentWebhook(req.rawBody, signature);
  }
}
