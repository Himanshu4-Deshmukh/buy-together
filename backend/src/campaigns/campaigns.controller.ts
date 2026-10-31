import { Body, Controller, Get, Param, Patch, Post, Query, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiQuery, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { Roles } from '../common/roles.decorator';
import { RolesGuard } from '../common/roles.guard';
import { CampaignsService } from './campaigns.service';
import { CreateCampaignDto, JoinCampaignDto } from './dto/campaign.dto';

@ApiTags('Campaigns') @Controller('campaigns')
export class CampaignsController {
  constructor(private campaigns: CampaignsService) {}
  @Get() @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) @ApiQuery({ name: 'productId', required: false }) @ApiQuery({ name: 'location', required: false }) list(@Query('page') page?: number, @Query('limit') limit?: number, @Query('productId') productId?: string, @Query('location') location?: string) { return this.campaigns.list(page, limit, productId, location); }
  @Get(':id') get(@Param('id') id: string) { return this.campaigns.get(id); }
  @Post() @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) create(@Req() req: any, @Body() dto: CreateCampaignDto) { return this.campaigns.create(req.user.userId, dto); }
  @Post(':id/join') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) join(@Param('id') id: string, @Req() req: any, @Body() dto: JoinCampaignDto) { return this.campaigns.join(id, req.user.userId, dto.quantity); }
  @Get(':id/members') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) members(@Param('id') id: string, @Req() req: any) { return this.campaigns.participants(id, req.user.userId, req.user.roles); }
  @Patch('admin/:id/approve') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') approve(@Param('id') id: string) { return this.campaigns.approve(id, true); }
  @Patch('admin/:id/reject') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') reject(@Param('id') id: string) { return this.campaigns.approve(id, false); }
  @Patch('admin/:id/suspend') @ApiBearerAuth() @UseGuards(AuthGuard('jwt'), RolesGuard) @Roles('ADMIN', 'SUPER_ADMIN') suspend(@Param('id') id: string) { return this.campaigns.suspend(id); }
}
