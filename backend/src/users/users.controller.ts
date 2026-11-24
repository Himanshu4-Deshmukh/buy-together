import { Body, Controller, Delete, Get, Param, Patch, Post, Query, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiProperty, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { IsOptional, IsString, MaxLength } from 'class-validator';
import { UsersService } from './users.service';

class UpdateProfileDto {
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(100) fullName?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(30) phone?: string;
  @ApiProperty({ required: false }) @IsOptional() @IsString() @MaxLength(500) profileImage?: string;
}

@ApiTags('Users') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) @Controller('users')
export class UsersController {
  constructor(private users: UsersService) {}
  @Get('me') me(@Req() req: any) { return this.users.getProfile(req.user.userId); }
  @Get('me/slots') slots(@Req() req: any, @Query('limit') limit?: string, @Query('cursor') cursor?: string) { return this.users.getSlots(req.user.userId, limit, cursor); }
  @Get('me/wishlist') wishlist(@Req() req: any) { return this.users.getWishlist(req.user.userId); }
  @Post('me/wishlist/:productId') addWishlist(@Req() req: any, @Param('productId') productId: string) { return this.users.addWishlistItem(req.user.userId, productId); }
  @Delete('me/wishlist/:productId') removeWishlist(@Req() req: any, @Param('productId') productId: string) { return this.users.removeWishlistItem(req.user.userId, productId); }
  @Patch('me') update(@Req() req: any, @Body() dto: UpdateProfileDto) { return this.users.updateProfile(req.user.userId, dto); }
}
