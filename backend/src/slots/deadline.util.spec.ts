import { lastJoinDateFromDeadline, normalizeSlotDeadline, SLOT_CLOSING_TIME_IST } from './deadline.util';

describe('slot deadline normalization', () => {
  const now = new Date('2026-11-23T06:30:00.000Z'); // 12:00 IST on Nov 23

  it('closes at midnight IST on the day after lastDate and returns that last date', () => {
    const result = normalizeSlotDeadline({ lastDate: '2026-11-24' }, now);
    expect(SLOT_CLOSING_TIME_IST).toBe('00:00');
    expect(result.deadline.toISOString()).toBe('2026-11-24T18:30:00.000Z');
    expect(result.lastJoinDate).toBe('2026-11-24');
    expect(result.deadline.getUTCSeconds()).toBe(0);
    expect(result.deadline.getUTCMilliseconds()).toBe(0);
  });

  it('normalizes timestamp input to the end of that timestamp’s IST date', () => {
    const result = normalizeSlotDeadline({ deadline: '2026-11-25T13:45:39.123Z' }, now);
    expect(result.deadline.toISOString()).toBe('2026-11-25T18:30:00.000Z');
    expect(result.lastJoinDate).toBe('2026-11-25');
  });

  it.each(['2026-11-23', '2026-12-24'])('rejects last date %s outside tomorrow to +30 days', (lastDate) => {
    expect(() => normalizeSlotDeadline({ lastDate }, now)).toThrow('from tomorrow through 30 days ahead');
  });

  it('enforces both range endpoints inclusively', () => {
    expect(normalizeSlotDeadline({ lastDate: '2026-11-24' }, now).lastJoinDate).toBe('2026-11-24');
    expect(normalizeSlotDeadline({ lastDate: '2026-12-23' }, now).lastJoinDate).toBe('2026-12-23');
  });

  it('recovers the last date from a normalized close instant', () => {
    expect(lastJoinDateFromDeadline('2026-11-24T18:30:00.000Z')).toBe('2026-11-24');
  });
});
