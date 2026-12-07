import { WorkflowRealtimeService } from './workflow-realtime.service';

describe('WorkflowRealtimeService', () => {
  it('emits private workflow events only to the requested user room', () => {
    const emitted: Array<{ room: string; event: string; payload: unknown }> = [];
    const service = new WorkflowRealtimeService();
    service.attach({
      to: (room: string) => ({
        emit: (event: string, payload: unknown) => emitted.push({ room, event, payload }),
      }),
    } as any);

    service.toUser('session-a', 'property:offer-ready', { bookingId: 'booking-a' });

    expect(emitted).toEqual([{
      room: 'user:session-a', event: 'property:offer-ready', payload: { bookingId: 'booking-a' },
    }]);
    expect(emitted.some((event) => event.room === 'user:session-b')).toBe(false);
  });
});
