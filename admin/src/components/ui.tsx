import type { ButtonHTMLAttributes, InputHTMLAttributes, ReactNode, SelectHTMLAttributes, TextareaHTMLAttributes } from 'react';
import { AlertTriangle, ChevronLeft, ChevronRight, Inbox, Loader2, X } from 'lucide-react';
import type { Pagination } from '../types/api';
import { statusTone } from '../utils/format';
import type { BadgeTone } from '../utils/format';

export function PageHeader({
  title,
  subtitle,
  actions,
}: {
  title: string;
  subtitle?: string;
  actions?: ReactNode;
}) {
  return (
    <div className="mb-6 flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
      <div>
        <h1 className="text-2xl font-extrabold tracking-tight text-heading">{title}</h1>
        {subtitle ? <p className="mt-1 text-sm text-body">{subtitle}</p> : null}
      </div>
      {actions ? <div className="flex flex-wrap items-center gap-2">{actions}</div> : null}
    </div>
  );
}

export function Card({
  children,
  className = '',
}: {
  children: ReactNode;
  className?: string;
}) {
  return (
    <div className={`rounded-2xl border border-stone bg-surface shadow-soft ${className}`}>
      {children}
    </div>
  );
}

export function StatCard({
  label,
  value,
  hint,
  icon,
  tone = 'emerald',
}: {
  label: string;
  value: string | number;
  hint?: string;
  icon: ReactNode;
  tone?: 'emerald' | 'gold' | 'warning' | 'success' | 'danger';
}) {
  const iconClasses = {
    emerald: 'bg-emerald-soft text-emerald-brand',
    gold: 'bg-gold-soft text-gold-deep',
    warning: 'bg-warning-soft text-warning',
    success: 'bg-success-soft text-success',
    danger: 'bg-danger-soft text-danger',
  }[tone];

  return (
    <Card className="p-5">
      <div className="flex items-start justify-between gap-3">
        <div>
          <p className="text-xs font-semibold tracking-wide text-caption uppercase">{label}</p>
          <p className="mt-2 text-3xl font-extrabold tracking-tight text-heading">{value}</p>
          {hint ? <p className="mt-1 text-xs text-body">{hint}</p> : null}
        </div>
        <div className={`flex h-11 w-11 shrink-0 items-center justify-center rounded-xl ${iconClasses}`}>
          {icon}
        </div>
      </div>
    </Card>
  );
}

export function Badge({
  children,
  tone,
  status,
  className = '',
}: {
  children: ReactNode;
  tone?: BadgeTone;
  status?: string | null;
  className?: string;
}) {
  const resolved = tone ?? statusTone(status);
  const styles: Record<BadgeTone, string> = {
    success: 'bg-success-soft text-success border-success/20',
    warning: 'bg-warning-soft text-warning border-warning/25',
    danger: 'bg-danger-soft text-danger border-danger/20',
    emerald: 'bg-emerald-soft text-emerald-brand border-emerald-brand/15',
    gold: 'bg-gold-soft text-gold-deep border-gold-hairline',
    neutral: 'bg-sand text-body border-stone',
  };
  return (
    <span
      className={`inline-flex items-center whitespace-nowrap rounded-full border px-2.5 py-0.5 text-[11px] font-bold tracking-wide ${styles[resolved]} ${className}`}
    >
      {children}
    </span>
  );
}

type ButtonVariant = 'primary' | 'secondary' | 'gold' | 'danger' | 'ghost';

export function Button({
  variant = 'primary',
  size = 'md',
  loading = false,
  className = '',
  children,
  disabled,
  type = 'button',
  ...props
}: ButtonHTMLAttributes<HTMLButtonElement> & {
  variant?: ButtonVariant;
  size?: 'sm' | 'md';
  loading?: boolean;
}) {
  const variantClasses: Record<ButtonVariant, string> = {
    primary: 'bg-emerald-brand text-ivory hover:bg-emerald-dark border border-transparent',
    secondary: 'bg-surface text-emerald-brand border border-gold-hairline hover:bg-gold-soft',
    gold: 'bg-gold text-dark hover:bg-gold-deep border border-transparent',
    danger: 'bg-danger text-white hover:bg-danger/90 border border-transparent',
    ghost: 'bg-transparent text-body hover:bg-sand hover:text-heading border border-transparent',
  };
  const sizeClasses = size === 'sm' ? 'px-3 py-1.5 text-xs rounded-lg gap-1.5' : 'px-4 py-2.5 text-sm rounded-xl gap-2';

  return (
    <button
      type={type}
      disabled={disabled || loading}
      className={`inline-flex cursor-pointer items-center justify-center font-bold transition disabled:cursor-not-allowed disabled:opacity-50 ${variantClasses[variant]} ${sizeClasses} ${className}`}
      {...props}
    >
      {loading ? <Loader2 className="h-4 w-4 animate-spin" /> : null}
      {children}
    </button>
  );
}

export function Input({
  className = '',
  ...props
}: InputHTMLAttributes<HTMLInputElement>) {
  return (
    <input
      className={`w-full rounded-xl border border-stone bg-surface px-3.5 py-2.5 text-sm text-heading placeholder:text-caption transition focus:border-gold-deep focus:outline-none focus:ring-2 focus:ring-gold/25 disabled:bg-ivory disabled:opacity-70 ${className}`}
      {...props}
    />
  );
}

export function Select({
  className = '',
  children,
  ...props
}: SelectHTMLAttributes<HTMLSelectElement>) {
  return (
    <select
      className={`w-full rounded-xl border border-stone bg-surface px-3.5 py-2.5 text-sm text-heading transition focus:border-gold-deep focus:outline-none focus:ring-2 focus:ring-gold/25 disabled:bg-ivory disabled:opacity-70 ${className}`}
      {...props}
    >
      {children}
    </select>
  );
}

export function Textarea({
  className = '',
  ...props
}: TextareaHTMLAttributes<HTMLTextAreaElement>) {
  return (
    <textarea
      className={`w-full rounded-xl border border-stone bg-surface px-3.5 py-2.5 text-sm text-heading placeholder:text-caption transition focus:border-gold-deep focus:outline-none focus:ring-2 focus:ring-gold/25 disabled:bg-ivory disabled:opacity-70 ${className}`}
      {...props}
    />
  );
}

export function Field({
  label,
  hint,
  required,
  children,
}: {
  label: string;
  hint?: string;
  required?: boolean;
  children: ReactNode;
}) {
  return (
    <label className="block">
      <span className="mb-1.5 block text-xs font-bold tracking-wide text-body uppercase">
        {label}
        {required ? <span className="ml-0.5 text-danger">*</span> : null}
      </span>
      {children}
      {hint ? <span className="mt-1 block text-xs text-caption">{hint}</span> : null}
    </label>
  );
}

export function LoadingState({ label = 'Loading data…' }: { label?: string }) {
  return (
    <div className="flex flex-col items-center justify-center gap-3 py-16 text-caption">
      <Loader2 className="h-7 w-7 animate-spin text-emerald-brand" />
      <p className="text-sm font-medium">{label}</p>
    </div>
  );
}

export function EmptyState({
  title,
  description,
  action,
}: {
  title: string;
  description?: string;
  action?: ReactNode;
}) {
  return (
    <div className="flex flex-col items-center justify-center px-6 py-14 text-center">
      <div className="mb-3 flex h-12 w-12 items-center justify-center rounded-2xl bg-sand text-caption">
        <Inbox className="h-6 w-6" />
      </div>
      <h3 className="text-base font-bold text-heading">{title}</h3>
      {description ? <p className="mt-1 max-w-md text-sm text-body">{description}</p> : null}
      {action ? <div className="mt-4">{action}</div> : null}
    </div>
  );
}

export function ErrorBanner({
  message,
  onRetry,
}: {
  message: string;
  onRetry?: () => void;
}) {
  return (
    <div className="mb-4 flex flex-wrap items-center justify-between gap-3 rounded-xl border border-danger/25 bg-danger-soft px-4 py-3 text-sm text-danger">
      <div className="flex items-center gap-2.5">
        <AlertTriangle className="h-4 w-4 shrink-0" />
        <span className="font-medium">{message}</span>
      </div>
      {onRetry ? (
        <Button size="sm" variant="secondary" onClick={onRetry}>
          Retry
        </Button>
      ) : null}
    </div>
  );
}

export function PaginationBar({
  pagination,
  onPageChange,
}: {
  pagination: Pagination;
  onPageChange: (nextPage: number) => void;
}) {
  const { page, pages, total, limit } = pagination;
  if (total === 0) return null;
  const start = (page - 1) * limit + 1;
  const end = Math.min(total, page * limit);
  const safePages = Math.max(1, pages);

  return (
    <div className="flex flex-wrap items-center justify-between gap-3 border-t border-stone px-4 py-3 text-xs text-body">
      <span>
        Showing <strong className="text-heading">{start}</strong>–
        <strong className="text-heading">{end}</strong> of{' '}
        <strong className="text-heading">{total}</strong>
      </span>
      <div className="flex items-center gap-1.5">
        <Button
          size="sm"
          variant="secondary"
          disabled={page <= 1}
          onClick={() => onPageChange(page - 1)}
        >
          <ChevronLeft className="h-3.5 w-3.5" />
          Prev
        </Button>
        <span className="px-2 font-semibold text-heading">
          {page} / {safePages}
        </span>
        <Button
          size="sm"
          variant="secondary"
          disabled={page >= safePages}
          onClick={() => onPageChange(page + 1)}
        >
          Next
          <ChevronRight className="h-3.5 w-3.5" />
        </Button>
      </div>
    </div>
  );
}

export function Modal({
  open,
  title,
  subtitle,
  onClose,
  children,
  maxWidth = 'max-w-xl',
}: {
  open: boolean;
  title: string;
  subtitle?: string;
  onClose: () => void;
  children: ReactNode;
  maxWidth?: string;
}) {
  if (!open) return null;
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
      <div
        className="absolute inset-0 bg-dark/50 backdrop-blur-[2px]"
        onClick={onClose}
        aria-hidden="true"
      />
      <div
        className={`relative z-10 flex max-h-[90vh] w-full flex-col overflow-hidden rounded-2xl border border-stone bg-surface shadow-raised ${maxWidth}`}
        role="dialog"
        aria-modal="true"
        aria-label={title}
      >
        <div className="flex items-start justify-between gap-4 border-b border-stone px-6 py-4">
          <div>
            <h2 className="text-lg font-extrabold text-heading">{title}</h2>
            {subtitle ? <p className="mt-0.5 text-xs text-body">{subtitle}</p> : null}
          </div>
          <button
            type="button"
            onClick={onClose}
            className="rounded-lg p-1.5 text-caption transition hover:bg-sand hover:text-heading"
            aria-label="Close modal"
          >
            <X className="h-5 w-5" />
          </button>
        </div>
        <div className="overflow-y-auto px-6 py-5">{children}</div>
      </div>
    </div>
  );
}
