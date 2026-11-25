import { Body, Controller, Get, Param, Post, Query, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiQuery, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { CreateSlotDto, JoinSlotDto } from './dto/slot.dto';
import { SlotsService } from './slots.service';
import { OptionalJwtAuthGuard } from './optional-jwt.guard';

@ApiTags('Slots')
@Controller('slots')
export class SlotsController {
  constructor(private readonly slots: SlotsService) {}

  @Get() @UseGuards(OptionalJwtAuthGuard) @ApiQuery({ name: 'categoryId', required: false }) @ApiQuery({ name: 'city', required: false })
  list(@Query('categoryId') categoryId?: string, @Query('city') city?: string, @Req() req?: any) { return this.slots.list(categoryId, city, req?.user?.userId); }

  @Get('mine') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) @ApiQuery({ name: 'limit', required: false, type: Number }) @ApiQuery({ name: 'cursor', required: false })
  mine(@Req() req: any, @Query('limit') limit?: string, @Query('cursor') cursor?: string) { return this.slots.mine(req.user.userId, limit, cursor); }

  @Get('config') configuration() { return this.slots.configuration(); }

  @Get(':id') @UseGuards(OptionalJwtAuthGuard) get(@Param('id') id: string, @Req() req: any) { return this.slots.get(id, req.user?.userId); }

  @Post() @ApiBearerAuth() @UseGuards(AuthGuard('jwt'))
  create(@Req() req: any, @Body() dto: CreateSlotDto) { return this.slots.create(req.user.userId, dto); }

  @Post(':id/join') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'))
  join(@Param('id') id: string, @Req() req: any, @Body() dto: JoinSlotDto) { return this.slots.join(id, req.user.userId, dto.quantityPerUser); }

  @Post(':id/leave') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'))
  leave(@Param('id') id: string, @Req() req: any) { return this.slots.leave(id, req.user.userId); }
}
