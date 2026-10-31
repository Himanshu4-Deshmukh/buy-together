import { Body, Controller, Delete, Get, Param, Patch, Post, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { AddressDto, UpdateAddressDto } from './dto/address.dto';
import { AddressesService } from './addresses.service';
@ApiTags('Addresses') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) @Controller('addresses')
export class AddressesController {
  constructor(private addresses: AddressesService) {}
  @Get() list(@Req() req: any) { return this.addresses.list(req.user.userId); }
  @Post() create(@Req() req: any, @Body() dto: AddressDto) { return this.addresses.create(req.user.userId, dto); }
  @Patch(':id') update(@Req() req: any, @Param('id') id: string, @Body() dto: UpdateAddressDto) { return this.addresses.update(req.user.userId, id, dto); }
  @Patch(':id/default') setDefault(@Req() req: any, @Param('id') id: string) { return this.addresses.setDefault(req.user.userId, id); }
  @Delete(':id') remove(@Req() req: any, @Param('id') id: string) { return this.addresses.remove(req.user.userId, id); }
}
