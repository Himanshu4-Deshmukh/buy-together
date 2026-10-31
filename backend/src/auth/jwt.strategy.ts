import { Injectable, UnauthorizedException } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import { InjectModel } from '@nestjs/mongoose';
import { Model } from 'mongoose';
import { User } from '../database/schemas/marketplace.schemas';

@Injectable()
export class JwtStrategy extends PassportStrategy(Strategy) {
  constructor(config: ConfigService, @InjectModel(User.name) private users: Model<User>) {
    super({ jwtFromRequest: ExtractJwt.fromAuthHeaderAsBearerToken(), ignoreExpiration: false, secretOrKey: config.get<string>('JWT_ACCESS_SECRET') });
  }
  async validate(payload: { sub: string; email: string; roles: string[]; typ: string }) {
    if (payload.typ !== 'access') throw new UnauthorizedException();
    const user = await this.users.findOne({ _id: payload.sub, status: 'ACTIVE' }).select('email roles').lean();
    if (!user) throw new UnauthorizedException('Account is not active');
    return { userId: payload.sub, email: user.email, roles: user.roles };
  }
}
