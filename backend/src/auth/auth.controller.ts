import { Body, Controller, HttpCode, HttpStatus, Post, Req, UseGuards } from '@nestjs/common';
import { ApiBearerAuth, ApiTags } from '@nestjs/swagger';
import { AuthGuard } from '@nestjs/passport';
import { Throttle } from '@nestjs/throttler';
import { AuthService } from './auth.service';
import { ForgotPasswordDto, LoginDto, RefreshDto, RegisterDto, ResetPasswordDto } from './dto/auth.dto';

@ApiTags('Authentication')
@Controller('auth')
export class AuthController {
  constructor(private auth: AuthService) {}
  @Post('register') @Throttle({ default: { limit: 5, ttl: 60_000 } }) register(@Body() dto: RegisterDto) { return this.auth.register(dto); }
  @Post('login') @Throttle({ default: { limit: 10, ttl: 60_000 } }) @HttpCode(HttpStatus.OK) login(@Body() dto: LoginDto) { return this.auth.login(dto); }
  @Post('refresh') @Throttle({ default: { limit: 20, ttl: 60_000 } }) @HttpCode(HttpStatus.OK) refresh(@Body() dto: RefreshDto) { return this.auth.refresh(dto.refreshToken); }
  @Post('forgot-password') @Throttle({ default: { limit: 5, ttl: 60_000 } }) @HttpCode(HttpStatus.OK) forgot(@Body() dto: ForgotPasswordDto) { return this.auth.forgotPassword(dto); }
  @Post('reset-password') @Throttle({ default: { limit: 5, ttl: 60_000 } }) @HttpCode(HttpStatus.OK) reset(@Body() dto: ResetPasswordDto) { return this.auth.resetPassword(dto); }
  @Post('logout') @ApiBearerAuth() @UseGuards(AuthGuard('jwt')) logout(@Req() req: any) { return this.auth.logout(req.user.userId); }
}
