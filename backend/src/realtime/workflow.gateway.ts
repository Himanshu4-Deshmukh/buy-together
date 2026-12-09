import { Injectable, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import { InjectModel } from '@nestjs/mongoose';
import {
  OnGatewayConnection,
  OnGatewayDisconnect,
  OnGatewayInit,
  WebSocketGateway,
} from '@nestjs/websockets';
import { Model } from 'mongoose';
import { Namespace, Socket } from 'socket.io';
import { User } from '../database/schemas/marketplace.schemas';
import { WorkflowRealtimeService } from './workflow-realtime.service';
import { createCorsOptions } from '../cors-options';

@Injectable()
@WebSocketGateway({
  namespace: '/workflow',
  cors: createCorsOptions(
    process.env.FRONTEND_URL,
    process.env.CORS_ALLOW_LOCALHOST?.toLowerCase() === 'true',
  ),
})
export class WorkflowGateway
  implements OnGatewayInit, OnGatewayConnection, OnGatewayDisconnect
{
  private readonly logger = new Logger(WorkflowGateway.name);

  constructor(
    private readonly jwt: JwtService,
    private readonly config: ConfigService,
    private readonly realtime: WorkflowRealtimeService,
    @InjectModel(User.name) private readonly users: Model<User>,
  ) {}

  afterInit(server: Namespace) {
    this.realtime.attach(server);
    server.use((client, next) => {
      void this.authorize(client)
        .then((user) => {
          client.data.user = user;
          next();
        })
        .catch(() => next(new Error('unauthorized')));
    });
  }

  async handleConnection(client: Socket) {
    const user = client.data.user as
      | { userId: string; roles: string[] }
      | undefined;
    if (!user) {
      client.disconnect(true);
      return;
    }
    await client.join(`user:${user.userId}`);
    if (user.roles.some((role) => role === 'ADMIN' || role === 'SUPER_ADMIN')) {
      await client.join('admins');
    }
  }

  handleDisconnect(client: Socket) {
    this.logger.debug(`Workflow client disconnected: ${client.id}`);
  }

  private async authorize(client: Socket) {
    const authToken = client.handshake.auth?.token;
    const header = client.handshake.headers.authorization;
    const token =
      typeof authToken === 'string'
        ? authToken
        : typeof header === 'string'
          ? header.replace(/^Bearer\s+/i, '')
          : '';
    if (!token) throw new Error('Missing access token');

    const payload = await this.jwt.verifyAsync<{
      sub?: string;
      typ?: string;
    }>(token, { secret: this.config.getOrThrow('JWT_ACCESS_SECRET') });
    if (payload.typ !== 'access' || !payload.sub) {
      throw new Error('Invalid access token');
    }
    const user = await this.users
      .findOne({ _id: payload.sub, status: 'ACTIVE' })
      .select('roles')
      .lean();
    if (!user) throw new Error('Inactive account');
    return { userId: String(user._id), roles: user.roles ?? [] };
  }
}
