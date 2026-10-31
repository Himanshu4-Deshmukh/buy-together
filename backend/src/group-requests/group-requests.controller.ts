import { Body, Controller, Get, Param, Post, Query, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiProperty, ApiQuery, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { IsDateString, IsInt, IsNumber, IsString, Min, MinLength } from 'class-validator';
import { Type } from 'class-transformer';
import { CreateGroupRequestDto } from './dto/group-request.dto';
import { GroupRequestsService } from './group-requests.service';
class CreateOfferDto {
  @ApiProperty({ minimum: 0 }) @Type(() => Number) @IsNumber() @Min(0) unitPrice: number;
  @ApiProperty({ minimum: 1 }) @Type(() => Number) @IsInt() @Min(1) minimumQuantity: number;
  @ApiProperty({ minimum: 1 }) @Type(() => Number) @IsInt() @Min(1) maximumQuantity: number;
  @ApiProperty() @IsString() @MinLength(3) description: string;
  @ApiProperty({ format: 'date-time' }) @IsDateString() expiresAt: string;
}
@ApiTags('Group requests') @Controller('group-requests')
export class GroupRequestsController {
  constructor(private requests: GroupRequestsService) {}
  @Get() @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) @ApiQuery({ name: 'location', required: false }) list(@Query('page') page?: number, @Query('limit') limit?: number, @Query('location') location?: string) { return this.requests.list(page, limit, location); }
  @Post() @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) create(@Req() req: any, @Body() dto: CreateGroupRequestDto) { return this.requests.create(req.user.userId, dto); }
  @Post(':id/join') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) join(@Param('id') id: string, @Req() req: any) { return this.requests.join(id, req.user.userId); }
  @Post(':id/offers') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) offer(@Param('id') id: string, @Req() req: any, @Body() dto: CreateOfferDto) { return this.requests.submitOffer(id, req.user.userId, dto); }
  @Get(':id/offers') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) offers(@Param('id') id: string, @Req() req: any) { return this.requests.listOffers(id, req.user.userId, req.user.roles); }
  @Post(':id/offers/:offerId/accept') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) accept(@Param('id') id: string, @Param('offerId') offerId: string, @Req() req: any) { return this.requests.acceptOffer(id, offerId, req.user.userId); }
}
