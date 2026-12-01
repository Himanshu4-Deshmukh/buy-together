import { Body, Controller, Get, Param, Patch, Post, Query, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { AdminService } from './admin.service';
import {
  AdminBookingListDto,
  AdminPaginationDto,
  AdminProductListDto,
  AdminSellerListDto,
  AdminSlotListDto,
  AdminUserListDto,
  CancelSlotDto,
  FinalDiscountDto,
  UpdateAdminBookingDto,
  AdminUserStatusDto,
} from './admin.dto';

@ApiTags('Admin')
@ApiBearerAuth()
@UseGuards(AuthGuard('jwt'), RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
@Controller('admin')
export class AdminController {
  constructor(private readonly admin: AdminService) {}

  @Get('dashboard') dashboard() { return this.admin.dashboard(); }
  @Get('users') users(@Query() query: AdminUserListDto) { return this.admin.listUsers(query); }
  @Patch('users/:id/status') updateUserStatus(@Param('id') id: string, @Body() dto: AdminUserStatusDto, @Req() req: any) {
    return this.admin.updateUserStatus(id, dto.status, req.user.userId);
  }
  @Get('sellers') sellers(@Query() query: AdminSellerListDto) {
    return this.admin.listSellers(query.page, query.limit, query.verificationStatus);
  }
  @Get('slots') slots(@Query() query: AdminSlotListDto) { return this.admin.listSlots(query); }
  @Get('slots/:id') slot(@Param('id') id: string) { return this.admin.getSlot(id); }
  @Post('slots/:id/cancel') cancelSlot(@Param('id') id: string, @Body() dto: CancelSlotDto, @Req() req: any) {
    return this.admin.cancelSlot(id, dto.reason, req.user.userId);
  }
  @Post('slots/:id/final-discount') setFinalDiscount(@Param('id') id: string, @Body() dto: FinalDiscountDto, @Req() req: any) {
    return this.admin.setFinalDiscount(id, dto.percent, req.user.userId);
  }
  @Post('slots/:id/reveal') reveal(@Param('id') id: string, @Req() req: any) {
    return this.admin.revealSlotDiscount(id, req.user.userId);
  }
  @Get('bookings') bookings(@Query() query: AdminBookingListDto) { return this.admin.listBookings(query); }
  @Get('bookings/:id') booking(@Param('id') id: string) { return this.admin.getBooking(id); }
  @Patch('bookings/:id') updateBooking(@Param('id') id: string, @Body() dto: UpdateAdminBookingDto, @Req() req: any) {
    return this.admin.updateBooking(id, dto, req.user.userId);
  }
  @Get('audit-logs') auditLogs(@Query() query: AdminPaginationDto) { return this.admin.listAuditLogs(query); }
  @Get('products') products(@Query() query: AdminProductListDto) {
    return this.admin.listProducts(query.page, query.limit, query.status);
  }
}
