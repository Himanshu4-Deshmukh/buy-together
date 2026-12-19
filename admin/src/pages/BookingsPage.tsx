import { useCallback, useEffect, useState } from 'react';
import type { FormEvent } from 'react';
import { useSearchParams } from 'react-router-dom';
import { Edit3, RefreshCw, Search, Wrench } from 'lucide-react';
import { api } from '../services/api';
import type { Booking, FulfillmentStatus, PaginatedResponse } from '../types/api';
import {
  formatCurrency,
  formatDateTime,
  getRefEmail,
  getRefName,
  humanizeLabel,
} from '../utils/format';
import { useToast } from '../context/ToastContext';
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorBanner,
  Field,
  Input,
  LoadingState,
  Modal,
  PageHeader,
  PaginationBar,
  Select,
  Textarea,
} from '../components/ui';

const FULFILLMENT_STATUSES: FulfillmentStatus[] = [
  'PENDING',
  'CONFIRMED',
  'PAID_TO_SELLER',
  'DISPATCHED',
  'OUT_FOR_DELIVERY',
  'DELIVERED',
  'CANCELLED',
];

export function BookingsPage() {
  const toast = useToast();
  const [searchParams] = useSearchParams();
  const [data, setData] = useState<PaginatedResponse<Booking> | null>(null);
  const [page, setPage] = useState(1);
  const [q, setQ] = useState(searchParams.get('q') || '');
  const [searchTerm, setSearchTerm] = useState(searchParams.get('q') || '');
  const [status, setStatus] = useState<'' | FulfillmentStatus>('');
  const [discountStatus, setDiscountStatus] = useState<'' | 'READY' | 'BEING_FINALISED'>('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const [selected, setSelected] = useState<Booking | null>(null);
  const [fulfillmentStatus, setFulfillmentStatus] = useState<FulfillmentStatus>('PENDING');
  const [adminNote, setAdminNote] = useState('');
  const [vehicleStep, setVehicleStep] = useState('0');
  const [tokenPaymentRef, setTokenPaymentRef] = useState('');
  const [tokenAmountInput, setTokenAmountInput] = useState('');
  const [saving, setSaving] = useState(false);
  const [savingToken, setSavingToken] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.get<PaginatedResponse<Booking>>('/admin/bookings', {
        page,
        limit: 20,
        q: searchTerm || undefined,
        status: status || undefined,
        discountStatus: discountStatus || undefined,
      });
      setData(res);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load bookings');
    } finally {
      setLoading(false);
    }
  }, [page, searchTerm, status, discountStatus]);

  useEffect(() => {
    void load();
  }, [load]);

  useEffect(() => {
    const timer = window.setTimeout(() => {
      setPage(1);
      setSearchTerm(q.trim());
    }, 300);
    return () => window.clearTimeout(timer);
  }, [q]);

  async function openBookingModal(booking: Booking) {
    try {
      const fresh = await api.get<Booking>(`/admin/bookings/${booking._id}`);
      setSelected(fresh);
      setFulfillmentStatus(fresh.fulfillmentStatus || 'PENDING');
      setAdminNote(fresh.adminNote || '');
      setVehicleStep(String(fresh.vehicleBookingStep ?? 0));
      setTokenPaymentRef(fresh.tokenPaymentReference || '');
      setTokenAmountInput(fresh.tokenAmount != null ? String(fresh.tokenAmount) : '');
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to load booking details');
    }
  }

  const selectedCategorySlug =
    selected?.categoryId && typeof selected.categoryId === 'object'
      ? selected.categoryId.slug
      : undefined;
  const isAutomobile = selectedCategorySlug === 'automobile';
  const isProperty = selectedCategorySlug === 'property-buying';

  async function handleSaveBooking(event: FormEvent) {
    event.preventDefault();
    if (!selected) return;
    if (fulfillmentStatus === 'CANCELLED' && !adminNote.trim()) {
      toast.error('An admin note is required when cancelling a booking.');
      return;
    }
    const payload: Record<string, unknown> = {
      fulfillmentStatus,
      adminNote: adminNote.trim(),
    };
    if (isAutomobile) {
      payload.vehicleBookingStep = Number(vehicleStep);
    }
    if (isProperty && tokenPaymentRef.trim()) {
      payload.tokenPaymentReference = tokenPaymentRef.trim();
    }
    setSaving(true);
    try {
      const updated = await api.patch<Booking>(`/admin/bookings/${selected._id}`, payload);
      setSelected(updated);
      toast.success('Booking updated.');
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to update booking');
    } finally {
      setSaving(false);
    }
  }

  async function handleSetTokenAmount() {
    if (!selected) return;
    const amount = Number(tokenAmountInput);
    if (!Number.isFinite(amount) || amount <= 0) {
      toast.error('Enter a valid positive token amount.');
      return;
    }
    setSavingToken(true);
    try {
      const updated = await api.patch<Booking>(`/admin/bookings/${selected._id}/token-amount`, {
        tokenAmount: amount,
      });
      setSelected(updated);
      toast.success(`Token amount saved (${formatCurrency(amount)}).`);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to set token amount');
    } finally {
      setSavingToken(false);
    }
  }

  async function handleRecoverTokenAmount() {
    if (!selected) return;
    setSavingToken(true);
    try {
      const updated = await api.post<Booking>(
        `/admin/bookings/${selected._id}/token-amount/recover`,
      );
      setSelected(updated);
      setTokenAmountInput(updated.tokenAmount != null ? String(updated.tokenAmount) : '');
      toast.success('Token amount recovered from payment order.');
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to recover token amount');
    } finally {
      setSavingToken(false);
    }
  }

  return (
    <div>
      <PageHeader
        title="Bookings"
        subtitle="Track fulfillment status, notes, vehicle progress steps, and property token receipts."
        actions={
          <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
            <RefreshCw className="h-3.5 w-3.5" />
            Refresh
          </Button>
        }
      />

      <Card className="mb-5 p-4">
        <div className="grid gap-3 md:grid-cols-[1fr_200px_190px]">
          <div className="relative">
            <Search className="pointer-events-none absolute top-1/2 left-3.5 h-4 w-4 -translate-y-1/2 text-caption" />
            <Input
              placeholder="Search customer name, email, or product…"
              value={q}
              onChange={(e) => setQ(e.target.value)}
              className="pl-10"
            />
          </div>
          <Select
            value={status}
            onChange={(e) => {
              setPage(1);
              setStatus(e.target.value as '' | FulfillmentStatus);
            }}
          >
            <option value="">All fulfillment statuses</option>
            {FULFILLMENT_STATUSES.map((s) => (
              <option key={s} value={s}>
                {humanizeLabel(s)}
              </option>
            ))}
          </Select>
          <Select
            value={discountStatus}
            onChange={(e) => {
              setPage(1);
              setDiscountStatus(e.target.value as '' | 'READY' | 'BEING_FINALISED');
            }}
          >
            <option value="">All discount states</option>
            <option value="READY">Ready (Revealed)</option>
            <option value="BEING_FINALISED">Being finalised</option>
          </Select>
        </div>
      </Card>

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      <Card className="overflow-hidden">
        {loading && !data ? (
          <LoadingState label="Loading bookings…" />
        ) : !data || data.items.length === 0 ? (
          <EmptyState
            title="No bookings found"
            description="Bookings are created automatically when slots close."
          />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[860px] text-left text-sm">
                <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                  <tr>
                    <th className="px-5 py-3.5">Customer</th>
                    <th className="px-4 py-3.5">Product & Category</th>
                    <th className="px-4 py-3.5">Discount</th>
                    <th className="px-4 py-3.5">Final Price</th>
                    <th className="px-4 py-3.5">Reveal</th>
                    <th className="px-4 py-3.5">Fulfillment</th>
                    <th className="px-5 py-3.5 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-stone">
                  {data.items.map((booking) => (
                    <tr key={booking._id} className="transition hover:bg-ivory/60">
                      <td className="px-5 py-3.5">
                        <p className="font-bold text-heading">
                          {getRefName(booking.userId, 'Customer')}
                        </p>
                        <p className="text-xs text-body">{getRefEmail(booking.userId)}</p>
                      </td>
                      <td className="px-4 py-3.5">
                        <p className="font-semibold text-heading">{booking.productName}</p>
                        <p className="text-xs text-caption">
                          {getRefName(booking.categoryId)} · Qty {booking.quantityPerUser}
                        </p>
                      </td>
                      <td className="px-4 py-3.5 font-bold text-emerald-brand">
                        {booking.lockedDiscountPercent != null
                          ? `${booking.lockedDiscountPercent}%`
                          : '—'}
                      </td>
                      <td className="px-4 py-3.5 text-body">
                        {formatCurrency(booking.finalPrice)}
                      </td>
                      <td className="px-4 py-3.5">
                        <Badge status={booking.discountStatus}>
                          {humanizeLabel(booking.discountStatus)}
                        </Badge>
                      </td>
                      <td className="px-4 py-3.5">
                        <Badge status={booking.fulfillmentStatus}>
                          {humanizeLabel(booking.fulfillmentStatus)}
                        </Badge>
                      </td>
                      <td className="px-5 py-3.5 text-right">
                        <Button
                          size="sm"
                          variant="secondary"
                          onClick={() => void openBookingModal(booking)}
                        >
                          <Edit3 className="h-3.5 w-3.5" />
                          Manage
                        </Button>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <PaginationBar pagination={data.pagination} onPageChange={setPage} />
          </>
        )}
      </Card>

      <Modal
        open={Boolean(selected)}
        title={selected?.productName || 'Manage booking'}
        subtitle={
          selected
            ? `${getRefName(selected.userId)} (${getRefEmail(selected.userId)}) · Created ${formatDateTime(selected.createdAt)}`
            : undefined
        }
        onClose={() => setSelected(null)}
        maxWidth="max-w-2xl"
      >
        {selected ? (
          <div className="space-y-5">
            <div className="grid gap-3 rounded-xl border border-stone bg-ivory p-4 text-xs sm:grid-cols-3">
              <div>
                <p className="font-bold text-caption uppercase">Offer Response</p>
                <div className="mt-1">
                  <Badge status={selected.offerResponse}>
                    {humanizeLabel(selected.offerResponse || 'PENDING')}
                  </Badge>
                </div>
              </div>
              <div>
                <p className="font-bold text-caption uppercase">Token Paid</p>
                <p className="mt-1 font-bold text-heading">
                  {selected.tokenPaidAt ? formatDateTime(selected.tokenPaidAt) : 'Not paid'}
                </p>
              </div>
              <div>
                <p className="font-bold text-caption uppercase">Receipt #</p>
                <p className="mt-1 font-bold text-heading">
                  {selected.tokenReceiptNumber || '—'}
                </p>
              </div>
            </div>

            <form onSubmit={(e) => void handleSaveBooking(e)} className="space-y-4">
              <div className="grid gap-4 sm:grid-cols-2">
                <Field label="Fulfillment Status">
                  <Select
                    value={fulfillmentStatus}
                    onChange={(e) => setFulfillmentStatus(e.target.value as FulfillmentStatus)}
                  >
                    {FULFILLMENT_STATUSES.map((s) => (
                      <option key={s} value={s}>
                        {humanizeLabel(s)}
                      </option>
                    ))}
                  </Select>
                </Field>

                {isAutomobile ? (
                  <Field label="Vehicle Progress Step (0–7)">
                    <Select
                      value={vehicleStep}
                      onChange={(e) => setVehicleStep(e.target.value)}
                    >
                      {[0, 1, 2, 3, 4, 5, 6, 7].map((step) => (
                        <option key={step} value={step}>
                          Step {step} of 7
                        </option>
                      ))}
                    </Select>
                  </Field>
                ) : null}
              </div>

              {isProperty ? (
                <Field
                  label="Manual Token Payment Reference"
                  hint="Customer must accept the offer and slot token amount must be set before confirming."
                >
                  <Input
                    value={tokenPaymentRef}
                    onChange={(e) => setTokenPaymentRef(e.target.value)}
                    placeholder="UTR / bank reference / receipt ref"
                  />
                </Field>
              ) : null}

              <Field
                label="Admin Note"
                hint="Required when changing status to Cancelled (max 300 chars)."
              >
                <Textarea
                  rows={3}
                  maxLength={300}
                  value={adminNote}
                  onChange={(e) => setAdminNote(e.target.value)}
                  placeholder="Internal update or cancellation reason…"
                />
              </Field>

              <div className="flex justify-end gap-2">
                <Button variant="secondary" onClick={() => setSelected(null)}>
                  Close
                </Button>
                <Button type="submit" loading={saving}>
                  Save changes
                </Button>
              </div>
            </form>

            {isAutomobile ? (
              <div className="rounded-xl border border-gold-hairline bg-gold-soft/50 p-4">
                <div className="mb-3 flex items-center gap-2">
                  <Wrench className="h-4 w-4 text-emerald-brand" />
                  <h3 className="text-sm font-extrabold text-emerald-brand">
                    Automobile Token Amount
                  </h3>
                </div>
                <div className="flex flex-wrap items-end gap-2.5">
                  <div className="min-w-[180px] flex-1">
                    <Field label="Token Amount (INR)">
                      <Input
                        type="number"
                        min="1"
                        step="1"
                        value={tokenAmountInput}
                        onChange={(e) => setTokenAmountInput(e.target.value)}
                        placeholder="e.g. 25000"
                      />
                    </Field>
                  </div>
                  <Button
                    size="sm"
                    loading={savingToken}
                    onClick={() => void handleSetTokenAmount()}
                  >
                    Set amount
                  </Button>
                  <Button
                    size="sm"
                    variant="secondary"
                    loading={savingToken}
                    onClick={() => void handleRecoverTokenAmount()}
                  >
                    Recover from order
                  </Button>
                </div>
              </div>
            ) : null}
          </div>
        ) : null}
      </Modal>
    </div>
  );
}
