export const SLOT_CLOSING_TIME_IST = '00:00';
const IST_OFFSET_MINUTES = 5 * 60 + 30;

export interface NormalizedSlotDeadline {
  deadline: Date;
  lastJoinDate: string;
}

function istDateString(instant: Date): string {
  const shifted = new Date(instant.getTime() + IST_OFFSET_MINUTES * 60_000);
  return `${shifted.getUTCFullYear()}-${String(shifted.getUTCMonth() + 1).padStart(2, '0')}-${String(shifted.getUTCDate()).padStart(2, '0')}`;
}

export function lastJoinDateFromDeadline(deadline: Date | string): string {
  const closingIst = new Date(new Date(deadline).getTime() + IST_OFFSET_MINUTES * 60_000);
  const isMidnight = closingIst.getUTCHours() === 0 && closingIst.getUTCMinutes() === 0 &&
    closingIst.getUTCSeconds() === 0 && closingIst.getUTCMilliseconds() === 0;
  if (isMidnight) closingIst.setUTCDate(closingIst.getUTCDate() - 1);
  return `${closingIst.getUTCFullYear()}-${String(closingIst.getUTCMonth() + 1).padStart(2, '0')}-${String(closingIst.getUTCDate()).padStart(2, '0')}`;
}

function validCalendarDate(value: string): boolean {
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);
  if (!match) return false;
  const date = new Date(Date.UTC(Number(match[1]), Number(match[2]) - 1, Number(match[3])));
  return date.toISOString().slice(0, 10) === value;
}

function closingInstant(lastJoinDate: string): Date {
  const [year, month, day] = lastJoinDate.split('-').map(Number);
  const [hour, minute] = SLOT_CLOSING_TIME_IST.split(':').map(Number);
  const nextUtcMidnight = Date.UTC(year, month - 1, day + 1, hour, minute);
  // End of D is 00:00 IST on D+1, expressed in UTC.
  return new Date(nextUtcMidnight - IST_OFFSET_MINUTES * 60_000);
}

export function normalizeSlotDeadline(
  input: { lastDate?: string; deadline?: string },
  now = new Date(),
): NormalizedSlotDeadline {
  if (!input.lastDate && !input.deadline) throw new Error('A lastDate or end timestamp is required');
  const fromTimestamp = input.deadline ? new Date(input.deadline) : null;
  if (fromTimestamp && !Number.isFinite(fromTimestamp.getTime())) throw new Error('Invalid end timestamp');
  if (input.lastDate && !validCalendarDate(input.lastDate)) throw new Error('Invalid lastDate');
  const lastJoinDate = input.lastDate ?? istDateString(fromTimestamp!);
  const today = istDateString(now);
  const tomorrow = new Date(Date.parse(`${today}T00:00:00Z`) + 86_400_000).toISOString().slice(0, 10);
  const latest = new Date(Date.parse(`${today}T00:00:00Z`) + 30 * 86_400_000).toISOString().slice(0, 10);
  if (lastJoinDate < tomorrow || lastJoinDate > latest) {
    throw new Error('Choose an end date from tomorrow through 30 days ahead (IST)');
  }
  const deadline = closingInstant(lastJoinDate);
  if (deadline.getTime() - now.getTime() < 60 * 60_000) {
    throw new Error('Buying period end must be at least 1 hour from now');
  }
  return { deadline, lastJoinDate };
}
