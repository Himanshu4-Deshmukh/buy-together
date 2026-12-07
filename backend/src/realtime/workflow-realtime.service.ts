import { Injectable } from '@nestjs/common';
import { Namespace } from 'socket.io';

@Injectable()
export class WorkflowRealtimeService {
  private server?: Namespace;

  attach(server: Namespace) {
    this.server = server;
  }

  toUser(userId: string, event: string, payload: unknown) {
    this.server?.to(`user:${userId}`).emit(event, payload);
  }

  toAdmins(event: string, payload: unknown) {
    this.server?.to('admins').emit(event, payload);
  }

  notification(userId: string, notification: unknown) {
    this.toUser(userId, 'notification:new', notification);
  }
}
