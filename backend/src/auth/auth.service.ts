import { ConflictException, Injectable, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { InjectModel } from '@nestjs/mongoose';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcrypt';
import { createHash, randomBytes } from 'crypto';
import { Model } from 'mongoose';
import { Role, User, UserDocument } from '../database/schemas/marketplace.schemas';
import { LoginDto, RegisterDto } from './dto/auth.dto';
import { ForgotPasswordDto, ResetPasswordDto } from './dto/auth.dto';
import { MailerService } from './mailer.service';

@Injectable()
export class AuthService {
  constructor(@InjectModel(User.name) private users: Model<UserDocument>, private jwt: JwtService, private config: ConfigService, private mailer: MailerService) {}

  async register(dto: RegisterDto) {
    const email = dto.email.toLowerCase().trim();
    if (await this.users.exists({ email })) throw new ConflictException('An account with this email already exists');
    const user = await this.users.create({ fullName: dto.fullName.trim(), email, passwordHash: await bcrypt.hash(dto.password, 12), roles: [Role.CUSTOMER] });
    return this.issueTokens(user);
  }

  async login(dto: LoginDto) {
    const user = await this.users.findOne({ email: dto.email.toLowerCase().trim() }).select('+passwordHash +refreshTokenHash');
    if (!user || !(await bcrypt.compare(dto.password, user.passwordHash))) throw new UnauthorizedException('Invalid email or password');
    if (user.status !== 'ACTIVE') throw new UnauthorizedException('This account is not active');
    return this.issueTokens(user);
  }

  async refresh(rawToken: string) {
    let payload: { sub: string; typ: string };
    try { payload = await this.jwt.verifyAsync(rawToken, { secret: this.config.getOrThrow('JWT_REFRESH_SECRET') }); }
    catch { throw new UnauthorizedException('Invalid or expired refresh token'); }
    if (payload.typ !== 'refresh') throw new UnauthorizedException('Invalid refresh token');
    const user = await this.users.findById(payload.sub).select('+refreshTokenHash');
    if (!user?.refreshTokenHash || !(await bcrypt.compare(rawToken, user.refreshTokenHash))) throw new UnauthorizedException('Refresh token has already been used');
    if (user.status !== 'ACTIVE') throw new UnauthorizedException('This account is not active');
    return this.issueTokens(user, user.refreshTokenHash);
  }

  async logout(userId: string) {
    await this.users.updateOne({ _id: userId }, { $unset: { refreshTokenHash: 1 } });
    return { message: 'Logged out' };
  }

  async forgotPassword(dto: ForgotPasswordDto) {
    const user = await this.users.findOne({ email: dto.email.toLowerCase().trim(), status: 'ACTIVE' });
    if (!user) return { message: 'If an active account exists, password reset instructions will be sent.' };
    const token = randomBytes(32).toString('hex');
    user.passwordResetTokenHash = createHash('sha256').update(token).digest('hex');
    user.passwordResetExpiresAt = new Date(Date.now() + 60 * 60 * 1000);
    await user.save();
    const delivery = await this.mailer.sendPasswordReset(user.email, token);
    return { message: 'If an active account exists, password reset instructions will be sent.', ...delivery };
  }

  async resetPassword(dto: ResetPasswordDto) {
    const hash = createHash('sha256').update(dto.token).digest('hex');
    const passwordHash = await bcrypt.hash(dto.password, 12);
    const result = await this.users.updateOne(
      { passwordResetTokenHash: hash, passwordResetExpiresAt: { $gt: new Date() }, status: 'ACTIVE' },
      { $set: { passwordHash }, $unset: { passwordResetTokenHash: 1, passwordResetExpiresAt: 1, refreshTokenHash: 1 } },
    );
    if (result.modifiedCount !== 1) throw new UnauthorizedException('Reset token is invalid or expired');
    return { message: 'Password reset successfully. Please log in again.' };
  }

  private async issueTokens(user: UserDocument, expectedRefreshHash?: string) {
    const common = { sub: user.id, email: user.email, roles: user.roles };
    const [accessToken, refreshToken] = await Promise.all([
      this.jwt.signAsync({ ...common, typ: 'access' }, { secret: this.config.getOrThrow('JWT_ACCESS_SECRET'), expiresIn: this.config.get('ACCESS_TOKEN_EXPIRY', '15m') as any }),
      this.jwt.signAsync({ sub: user.id, typ: 'refresh' }, { secret: this.config.getOrThrow('JWT_REFRESH_SECRET'), expiresIn: this.config.get('REFRESH_TOKEN_EXPIRY', '30d') as any }),
    ]);
    const refreshTokenHash = await bcrypt.hash(refreshToken, 12);
    if (expectedRefreshHash) {
      const rotated = await this.users.updateOne({ _id: user._id, refreshTokenHash: expectedRefreshHash }, { $set: { refreshTokenHash } });
      if (rotated.modifiedCount !== 1) throw new UnauthorizedException('Refresh token has already been used');
    } else {
      user.refreshTokenHash = refreshTokenHash;
      await user.save();
    }
    return { accessToken, refreshToken, tokenType: 'Bearer', user: { id: user.id, fullName: user.fullName, email: user.email, roles: user.roles } };
  }
}
