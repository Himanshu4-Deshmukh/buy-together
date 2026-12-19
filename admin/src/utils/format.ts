export function formatCurrency(value?: number | null): string {
  if (value == null || !Number.isFinite(value)) return '—';
  return new Intl.NumberFormat('en-IN', {
    style: 'currency',
    currency: 'INR',
    maximumFractionDigits: value % 1 === 0 ? 0 : 2,
  }).format(value);
}

export function formatNumber(value?: number | null): string {
  if (value == null || !Number.isFinite(value)) return '0';
  return new Intl.NumberFormat('en-IN').format(value);
}

export function formatDate(value?: string | Date | null): string {
  if (!value) return '—';
  const date = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(date.getTime())) return '—';
  return new Intl.DateTimeFormat('en-IN', {
    dateStyle: 'medium',
    timeZone: 'Asia/Kolkata',
  }).format(date);
}

export function formatDateTime(value?: string | Date | null): string {
  if (!value) return '—';
  const date = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(date.getTime())) return '—';
  return new Intl.DateTimeFormat('en-IN', {
    dateStyle: 'medium',
    timeStyle: 'short',
    timeZone: 'Asia/Kolkata',
  }).format(date);
}

export function toDateTimeLocalInput(value?: string | Date | null): string {
  if (!value) return '';
  const date = value instanceof Date ? value : new Date(value);
  if (Number.isNaN(date.getTime())) return '';
  const pad = (n: number) => String(n).padStart(2, '0');
  return `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}T${pad(date.getHours())}:${pad(date.getMinutes())}`;
}

export function humanizeLabel(value?: string | null): string {
  if (!value) return '—';
  return value
    .replace(/_/g, ' ')
    .toLowerCase()
    .replace(/\b\w/g, (ch) => ch.toUpperCase());
}

export function getRefName(
  ref?: { fullName?: string; name?: string; businessName?: string } | string | null,
  fallback = '—',
): string {
  if (!ref) return fallback;
  if (typeof ref === 'string') return ref;
  return ref.fullName || ref.name || ref.businessName || fallback;
}

export function getRefEmail(ref?: { email?: string } | string | null): string {
  if (!ref || typeof ref === 'string') return '';
  return ref.email || '';
}

export function getRefId(ref?: { _id?: string } | string | null): string {
  if (!ref) return '';
  return typeof ref === 'string' ? ref : ref._id || '';
}

export type BadgeTone = 'success' | 'warning' | 'danger' | 'emerald' | 'gold' | 'neutral';

export function statusTone(status?: string | null): BadgeTone {
  switch ((status || '').toUpperCase()) {
    case 'ACTIVE':
    case 'OPEN':
    case 'PUBLISHED':
    case 'APPROVED':
    case 'DELIVERED':
    case 'COMPLETED':
    case 'READY':
    case 'ACCEPTED':
    case 'PAID':
    case 'RAZORPAY':
    case 'CREATED':
    case 'SWITCHED_ON':
      return 'success';
    case 'PENDING':
    case 'PENDING_APPROVAL':
    case 'REQUESTED':
    case 'SCHEDULED':
    case 'DRAFT':
    case 'GROUP_BUILDING':
    case 'FINAL_PRICE_READY':
    case 'BEING_FINALISED':
    case 'PRICE_ACCEPTED':
    case 'DELIVERY_DETAILS_GIVEN':
    case 'OUT_FOR_DELIVERY':
    case 'DISPATCHED':
    case 'SIMULATED':
    case 'EDITED':
      return 'warning';
    case 'SUSPENDED':
    case 'CANCELLED':
    case 'REJECTED':
    case 'DELETED':
    case 'SWITCHED_OFF':
      return 'danger';
    case 'CONFIRMED':
    case 'PAID_TO_SELLER':
    case 'MANUAL':
    case 'ADMIN':
    case 'SUPER_ADMIN':
      return 'emerald';
    case 'CLOSED':
    case 'SOLD':
    case 'SELLER':
      return 'gold';
    default:
      return 'neutral';
  }
}
