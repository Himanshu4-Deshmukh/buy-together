import { createServer as createHttpServer } from 'http';
import { AddressInfo } from 'net';
import { Server } from 'socket.io';
import { io as createSocketClient, Socket } from 'socket.io-client';
import { WorkflowGateway } from './workflow.gateway';
import { WorkflowRealtimeService } from './workflow-realtime.service';

function waitFor(socket: Socket, event: string) {
  return new Promise<any>((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error(`Timed out waiting for ${event}`)), 3000);
    socket.once(event, (payload) => {
      clearTimeout(timer);
      resolve(payload);
    });
  });
}

describe('WorkflowGateway authenticated sessions', () => {
  it('delivers offer and payment events only to their user/admin sessions', async () => {
    const http = createHttpServer();
    const io = new Server(http);
    const namespace = io.of('/workflow');
    const realtime = new WorkflowRealtimeService();
    const users = {
      findOne: jest.fn((filter: any) => ({
        select: () => ({ lean: async () => ({
          _id: filter._id,
          roles: filter._id === 'admin-session' ? ['ADMIN'] : ['CUSTOMER'],
        }) }),
      })),
    };
    const jwt = { verifyAsync: jest.fn(async (token: string) => ({ sub: token, typ: 'access' })) };
    const config = { getOrThrow: () => 'test-secret' };
    const gateway = new WorkflowGateway(jwt as any, config as any, realtime, users as any);
    gateway.afterInit(namespace);
    namespace.on('connection', (socket) => void gateway.handleConnection(socket as any));

    await new Promise<void>((resolve) => http.listen(0, '127.0.0.1', resolve));
    const port = (http.address() as AddressInfo).port;
    const connect = (token: string) => {
      const socket = createSocketClient(`http://127.0.0.1:${port}/workflow`, {
        auth: { token }, transports: ['websocket'], reconnection: false, timeout: 3000,
      });
      return { socket, ready: waitFor(socket, 'connect') };
    };

    const customerA = connect('customer-a');
    const customerB = connect('customer-b');
    const admin = connect('admin-session');
    const customerBOffer = jest.fn();
    const customerBPayment = jest.fn();
    const customerAAdminEvent = jest.fn();
    customerB.socket.on('property:offer-ready', customerBOffer);
    customerB.socket.on('token-payment:updated', customerBPayment);
    customerA.socket.on('token-payment:updated', customerAAdminEvent);

    try {
      await Promise.all([customerA.ready, customerB.ready, admin.ready]);
      await new Promise((resolve) => setTimeout(resolve, 25));
      const offerReady = waitFor(customerA.socket, 'property:offer-ready');
      const adminPayment = waitFor(admin.socket, 'token-payment:updated');
      realtime.toUser('customer-a', 'property:offer-ready', { bookingId: 'booking-a' });
      realtime.toAdmins('token-payment:updated', { bookingId: 'booking-a' });

      await expect(offerReady).resolves.toEqual({ bookingId: 'booking-a' });
      await expect(adminPayment).resolves.toEqual({ bookingId: 'booking-a' });
      await new Promise((resolve) => setTimeout(resolve, 50));
      expect(customerBOffer).not.toHaveBeenCalled();
      expect(customerBPayment).not.toHaveBeenCalled();
      expect(customerAAdminEvent).not.toHaveBeenCalled();
    } finally {
      customerA.socket.disconnect();
      customerB.socket.disconnect();
      admin.socket.disconnect();
      await new Promise<void>((resolve) => io.close(() => resolve()));
    }
  });
});
