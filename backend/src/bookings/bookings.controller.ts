import { Controller, Get, Param, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { BookingsService } from './bookings.service';

@ApiTags('Bookings') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) @Controller('bookings')
export class BookingsController {
  constructor(private readonly bookings: BookingsService) {}
  @Get('me') mine(@Req() req: any) { return this.bookings.mine(req.user.userId); }
  @Get(':id') get(@Param('id') id: string, @Req() req: any) { return this.bookings.get(id, req.user.userId); }
}
