import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Req,
  UseGuards,
} from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { ConstructionOrdersService } from './construction-orders.service';
import {
  CreateConstructionOrderDto,
  ConfirmConstructionPaymentDto,
  DeliveryAddressDto,
  DeliveryDetailsDto,
} from './dto/construction-order.dto';

@ApiTags('Construction Orders')
@ApiBearerAuth()
@UseGuards(AuthGuard('jwt'))
@Controller('construction-orders')
export class ConstructionOrdersController {
  constructor(private readonly orders: ConstructionOrdersService) {}

  @Post()
  create(@Req() req: any, @Body() dto: CreateConstructionOrderDto) {
    return this.orders.create(req.user.userId, dto);
  }

  @Get('cement-brand-prices')
  cementBrandPrices() {
    return this.orders.cementBrandPrices();
  }

  @Get('steel-config')
  steelConfig() {
    return this.orders.steelConfig();
  }

  @Get(':materialKey/brands')
  categoryBrands(@Param('materialKey') materialKey: string) {
    return this.orders.categoryBrands(materialKey);
  }

  @Get('me')
  mine(@Req() req: any) {
    return this.orders.mine(req.user.userId);
  }

  @Get(':id')
  get(@Param('id') id: string, @Req() req: any) {
    return this.orders.get(id, req.user.userId);
  }

  @Patch(':id/accept-final-price')
  acceptFinalPrice(@Param('id') id: string, @Req() req: any) {
    return this.orders.acceptFinalPrice(id, req.user.userId);
  }

  @Patch(':id/confirm-payment')
  confirmPayment(
    @Param('id') id: string,
    @Req() req: any,
    @Body() dto: ConfirmConstructionPaymentDto,
  ) {
    return this.orders.confirmPayment(id, req.user.userId, dto);
  }

  @Patch(':id/delivery-details')
  setDeliveryDetails(
    @Param('id') id: string,
    @Req() req: any,
    @Body() dto: DeliveryDetailsDto,
  ) {
    return this.orders.setDeliveryDetails(id, req.user.userId, dto);
  }

  @Patch(':id/delivery-address')
  saveDeliveryAddress(
    @Param('id') id: string,
    @Req() req: any,
    @Body() dto: DeliveryAddressDto,
  ) {
    return this.orders.saveDeliveryAddress(id, req.user.userId, dto);
  }

  @Patch(':id/confirm-received')
  confirmReceived(@Param('id') id: string, @Req() req: any) {
    return this.orders.confirmReceived(id, req.user.userId);
  }
}

@ApiTags('Categories')
@ApiBearerAuth()
@UseGuards(AuthGuard('jwt'))
@Controller('categories')
export class CategoryPricingController {
  constructor(private readonly orders: ConstructionOrdersService) {}

  @Get(':materialKey/pricing')
  pricing(@Param('materialKey') materialKey: string) {
    return this.orders.categoryBrands(materialKey);
  }
}
