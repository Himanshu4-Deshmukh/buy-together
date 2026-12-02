import { Body, Controller, Delete, Get, Param, Patch, Post, Query, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { ConstructionOrdersService } from './construction-orders.service';
import { CreateConstructionDiscountDto, SetCementBrandPriceDto, SetConstructionDiscountDto, UpdateConstructionDiscountDto, UpdateSteelBrandConfigDto } from './dto/construction-order.dto';

@ApiTags('Admin Construction Orders')
@ApiBearerAuth()
@UseGuards(AuthGuard('jwt'), RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
@Controller('admin/construction-orders')
export class ConstructionOrdersAdminController {
  constructor(private readonly orders: ConstructionOrdersService) {}

  @Get()
  list() {
    return this.orders.adminGroups();
  }

  @Get('discounts')
  discounts(@Query('periodType') periodType?: string) {
    return this.orders.adminDiscounts(periodType);
  }

  @Get('discounts/history')
  discountHistory() {
    return this.orders.discountHistoryRows();
  }

  @Post('discounts')
  createDiscount(@Req() req: any, @Body() dto: CreateConstructionDiscountDto) {
    return this.orders.createDiscount(dto, req.user.userId);
  }

  @Patch('discounts/:id')
  updateDiscount(@Param('id') id: string, @Req() req: any, @Body() dto: UpdateConstructionDiscountDto) {
    return this.orders.updateDiscount(id, dto, req.user.userId);
  }

  @Delete('discounts/:id')
  deleteDiscount(@Param('id') id: string, @Req() req: any) {
    return this.orders.deleteDiscount(id, req.user.userId);
  }

  @Patch('cement-brands/:brand/price')
  setCementBrandPrice(@Param('brand') brand: string, @Body() dto: SetCementBrandPriceDto) {
    return this.orders.setCementBrandPrice(brand, dto);
  }

  @Patch('steel-brands/:brand/config')
  updateSteelBrand(@Param('brand') brand: string, @Body() dto: UpdateSteelBrandConfigDto) {
    return this.orders.updateSteelBrandConfig(brand, dto);
  }

  @Patch('groups/:groupKey/discount')
  setDiscount(
    @Param('groupKey') groupKey: string,
    @Body() dto: SetConstructionDiscountDto,
  ) {
    return this.orders.setGroupDiscount(groupKey, dto);
  }

  @Patch(':id/send-delivery')
  sendDelivery(@Param('id') id: string) {
    return this.orders.sendDelivery(id);
  }
}
