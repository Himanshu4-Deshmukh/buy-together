import { Body, Controller, Get, Param, Patch, Query, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiProperty, ApiQuery, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { IsIn } from 'class-validator';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { AdminService } from './admin.service';
class UserStatusDto { @ApiProperty({ enum: ['ACTIVE', 'SUSPENDED'] }) @IsIn(['ACTIVE', 'SUSPENDED']) status: 'ACTIVE' | 'SUSPENDED'; }
@ApiTags('Admin') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') @Controller('admin')
export class AdminController {
  constructor(private admin: AdminService) {}
  @Get('dashboard') dashboard() { return this.admin.dashboard(); }
  @Get('users') @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) users(@Query('page') page?: number, @Query('limit') limit?: number) { return this.admin.listUsers(page, limit); }
  @Patch('users/:id/status') updateUserStatus(@Param('id') id: string, @Body() dto: UserStatusDto, @Req() req: any) { return this.admin.updateUserStatus(id, dto.status, req.user.userId); }
  @Get('sellers') @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) @ApiQuery({ name: 'verificationStatus', required: false }) sellers(@Query('page') page?: number, @Query('limit') limit?: number, @Query('verificationStatus') status?: string) { return this.admin.listSellers(page, limit, status); }
  @Get('campaigns') @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) @ApiQuery({ name: 'status', required: false }) campaigns(@Query('page') page?: number, @Query('limit') limit?: number, @Query('status') status?: string) { return this.admin.listCampaigns(page, limit, status); }
  @Get('orders') @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) orders(@Query('page') page?: number, @Query('limit') limit?: number) { return this.admin.listOrders(page, limit); }
  @Get('products') @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) @ApiQuery({ name: 'status', required: false }) products(@Query('page') page?: number, @Query('limit') limit?: number, @Query('status') status?: string) { return this.admin.listProducts(page, limit, status); }
}
