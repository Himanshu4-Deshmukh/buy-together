import { Controller, Get, Param, Patch, Query, Req, UseGuards, Body } from '@nestjs/common';
import { ApiBearerAuth, ApiQuery, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { OrdersService } from './orders.service';
import { SellerOrderStatusDto } from './dto/order-status.dto';
@ApiTags('Orders') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) @Controller('orders')
export class OrdersController {
  constructor(private orders: OrdersService) {}
  @Get() @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) mine(@Req() req: any, @Query('page') page?: number, @Query('limit') limit?: number) { return this.orders.customerOrders(req.user.userId, page, limit); }
  @Get('seller') @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) seller(@Req() req: any, @Query('page') page?: number, @Query('limit') limit?: number) { return this.orders.sellerOrders(req.user.userId, page, limit); }
  @Get(':id') get(@Param('id') id: string, @Req() req: any) { return this.orders.get(id, req.user.userId); }
  @Patch(':id/confirm') confirm(@Param('id') id: string, @Req() req: any) { return this.orders.confirm(id, req.user.userId); }
  @Patch(':id/cancel') cancel(@Param('id') id: string, @Req() req: any) { return this.orders.cancel(id, req.user.userId); }
  @Patch(':id/status') sellerUpdate(@Param('id') id: string, @Req() req: any, @Body() dto: SellerOrderStatusDto) { return this.orders.sellerUpdate(id, req.user.userId, dto.orderStatus); }
}
