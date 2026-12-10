import {
  Body,
  Controller,
  Get,
  Header,
  Param,
  Patch,
  Req,
  Res,
  UseGuards,
} from '@nestjs/common';
import { AuthGuard } from '@nestjs/passport';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { Response } from 'express';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { UpdateAutomobileBookingDto } from './automobile.dto';
import { AutomobileService } from './automobile.service';

@ApiTags('Automobile bookings')
@ApiBearerAuth()
@UseGuards(AuthGuard('jwt'))
@Controller('bookings')
export class AutomobileCustomerController {
  constructor(private readonly automobile: AutomobileService) {}

  @Get(':id/automobile')
  get(@Param('id') id: string, @Req() req: any) {
    return this.automobile.getForCustomer(id, req.user.userId);
  }

  @Get(':id/automobile/receipt')
  @Header('Content-Type', 'application/pdf')
  @Header('Content-Disposition', 'attachment; filename="automobile-token-receipt.pdf"')
  async receipt(@Param('id') id: string, @Res() response: Response, @Req() req: any) {
    const pdf = await this.automobile.receiptForCustomer(id, req.user.userId);
    response.send(pdf);
  }
}

@ApiTags('Automobile administration')
@ApiBearerAuth()
@UseGuards(AuthGuard('jwt'), RolesGuard)
@Roles('AUTOMOBILE_ADMIN', 'AUTOMOBILE_DEALER')
@Controller('admin/automobile-bookings')
export class AutomobileAdminController {
  constructor(private readonly automobile: AutomobileService) {}

  @Get()
  list() {
    return this.automobile.listForStaff();
  }

  @Get(':id')
  get(@Param('id') id: string) {
    return this.automobile.getForStaff(id);
  }

  @Patch(':id')
  update(@Param('id') id: string, @Body() dto: UpdateAutomobileBookingDto, @Req() req: any) {
    return this.automobile.updateForStaff(id, dto, req.user.userId);
  }
}
