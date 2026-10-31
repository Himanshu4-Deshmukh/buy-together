import { Controller, Get, Param, Patch, Query, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiQuery, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { NotificationsService } from './notifications.service';
@ApiTags('Notifications') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) @Controller('notifications')
export class NotificationsController {
  constructor(private notifications: NotificationsService) {}
  @Get() @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) list(@Req() req: any, @Query('page') page?: number, @Query('limit') limit?: number) { return this.notifications.list(req.user.userId, page, limit); }
  @Patch('read-all') readAll(@Req() req: any) { return this.notifications.markAllRead(req.user.userId); }
  @Patch(':id/read') read(@Req() req: any, @Param('id') id: string) { return this.notifications.markRead(req.user.userId, id); }
}
