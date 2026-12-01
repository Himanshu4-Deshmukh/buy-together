import { Body, Controller, Get, Param, Patch, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { ConstructionOrdersService } from './construction-orders.service';
import { SetConstructionDiscountDto } from './dto/construction-order.dto';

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
