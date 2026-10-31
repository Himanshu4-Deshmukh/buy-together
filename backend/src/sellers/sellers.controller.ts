import { Body, Controller, Get, Param, Patch, Post, Query, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiQuery, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { SellerApplicationDto, UpdateSellerProfileDto } from './dto/seller.dto';
import { SellersService } from './sellers.service';
@ApiTags('Sellers') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) @Controller('sellers')
export class SellersController {
  constructor(private sellers: SellersService) {}
  @Post('register') apply(@Req() req: any, @Body() dto: SellerApplicationDto) { return this.sellers.apply(req.user.userId, dto); }
  @Get('profile') profile(@Req() req: any) { return this.sellers.profile(req.user.userId); }
  @Patch('profile') updateProfile(@Req() req: any, @Body() dto: UpdateSellerProfileDto) { return this.sellers.updateProfile(req.user.userId, dto); }
  @Get('products') products(@Req() req: any) { return this.sellers.productsFor(req.user.userId); }
  @Get('campaigns') campaigns(@Req() req: any) { return this.sellers.campaignsFor(req.user.userId); }
  @Get('admin/applications') @UseGuards(RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') @ApiQuery({ name: 'status', required: false }) applications(@Query('status') status?: string) { return this.sellers.listApplications(status); }
  @Patch('admin/:id/approve') @UseGuards(RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') approve(@Param('id') id: string) { return this.sellers.decide(id, true); }
  @Patch('admin/:id/reject') @UseGuards(RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') reject(@Param('id') id: string) { return this.sellers.decide(id, false); }
}
