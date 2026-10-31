import { Body, Controller, Get, Param, Post, Query, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiQuery, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { CreateReviewDto } from './dto/create-review.dto';
import { ReviewsService } from './reviews.service';

@ApiTags('Reviews')
@Controller('products/:productId/reviews')
export class ReviewsController {
  constructor(private reviews: ReviewsService) {}
  @Get() @ApiQuery({ name: 'page', required: false, type: Number }) @ApiQuery({ name: 'limit', required: false, type: Number }) list(@Param('productId') productId: string, @Query('page') page?: number, @Query('limit') limit?: number) { return this.reviews.list(productId, page, limit); }
  @Post() @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) create(@Param('productId') productId: string, @Req() req: any, @Body() dto: CreateReviewDto) { return this.reviews.create(req.user.userId, productId, dto); }
}
