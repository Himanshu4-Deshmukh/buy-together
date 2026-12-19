import { useCallback, useEffect, useState } from 'react';
import type { FormEvent } from 'react';
import { Link, useParams } from 'react-router-dom';
import {
  ArrowLeft,
  Ban,
  Eye,
  Percent,
  RefreshCw,
  Save,
  Users,
} from 'lucide-react';
import { api } from '../services/api';
import type { SiteVisitStatus, SlotDetailResponse } from '../types/api';
import {
  formatCurrency,
  formatDateTime,
  getRefName,
  humanizeLabel,
  toDateTimeLocalInput,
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
  Select,
  Textarea,
} from '../components/ui';

export function SlotDetailPage() {
  const { id } = useParams<{ id: string }>();
  const toast = useToast();
  const [detail, setDetail] = useState<SlotDetailResponse | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const [discountPercent, setDiscountPercent] = useState('');
  const [savingDiscount, setSavingDiscount] = useState(false);
  const [revealing, setRevealing] = useState(false);

  const [cancelOpen, setCancelOpen] = useState(false);
  const [cancelReason, setCancelReason] = useState('');
  const [cancelling, setCancelling] = useState(false);

  const [siteVisitStatus, setSiteVisitStatus] = useState<SiteVisitStatus>('REQUESTED');
  const [siteVisitAt, setSiteVisitAt] = useState('');
  const [tokenAmount, setTokenAmount] = useState('');
  const [sellerName, setSellerName] = useState('');
  const [sellerPhone, setSellerPhone] = useState('');
  const [sellerPaymentDetails, setSellerPaymentDetails] = useState('');
  const [savingWorkflow, setSavingWorkflow] = useState(false);

  const load = useCallback(async () => {
    if (!id) return;
    setLoading(true);
    setError(null);
    try {
      const res = await api.get<SlotDetailResponse>(`/admin/slots/${id}`);
      setDetail(res);
      setDiscountPercent(
        res.slot.lockedDiscountPercent != null ? String(res.slot.lockedDiscountPercent) : '',
      );
      setSiteVisitStatus(
        res.slot.siteVisitStatus && res.slot.siteVisitStatus !== 'NOT_REQUESTED'
          ? res.slot.siteVisitStatus
          : 'REQUESTED',
      );
      setSiteVisitAt(toDateTimeLocalInput(res.slot.siteVisitAt));
      setTokenAmount(res.slot.tokenAmount != null ? String(res.slot.tokenAmount) : '');
      setSellerName(res.slot.sellerName || '');
      setSellerPhone(res.slot.sellerPhone || '');
      setSellerPaymentDetails(res.slot.sellerPaymentDetails || '');
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load slot details');
    } finally {
      setLoading(false);
    }
  }, [id]);

  useEffect(() => {
    void load();
  }, [load]);

  const slot = detail?.slot;
  const categoryObj = slot?.categoryId && typeof slot.categoryId === 'object' ? slot.categoryId : null;
  const isProperty = categoryObj?.slug === 'property-buying';
  const anyRevealed = detail?.bookings.some((b) => b.discountStatus === 'READY') ?? false;

  async function handleSaveDiscount(event: FormEvent) {
    event.preventDefault();
    if (!id) return;
    const value = Number(discountPercent);
    if (!Number.isFinite(value) || value < 0 || value > 100) {
      toast.error('Enter a discount percentage between 0 and 100.');
      return;
    }
    setSavingDiscount(true);
    try {
      await api.post(`/admin/slots/${id}/final-discount`, { percent: value });
      toast.success(`Final discount set to ${value}%.`);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to save final discount');
    } finally {
      setSavingDiscount(false);
    }
  }

  async function handleReveal() {
    if (!id) return;
    if (!window.confirm('Reveal the final discount to all booking members now?')) return;
    setRevealing(true);
    try {
      await api.post(`/admin/slots/${id}/reveal`);
      toast.success('Final discount revealed and notifications dispatched.');
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to reveal discount');
    } finally {
      setRevealing(false);
    }
  }

  async function handleCancel(event: FormEvent) {
    event.preventDefault();
    if (!id) return;
    if (cancelReason.trim().length < 5) {
      toast.error('Cancellation reason must be at least 5 characters.');
      return;
    }
    setCancelling(true);
    try {
      await api.post(`/admin/slots/${id}/cancel`, { reason: cancelReason.trim() });
      toast.success('Slot cancelled and members notified.');
      setCancelOpen(false);
      setCancelReason('');
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to cancel slot');
    } finally {
      setCancelling(false);
    }
  }

  async function handleSaveWorkflow(event: FormEvent) {
    event.preventDefault();
    if (!id) return;
    const payload: Record<string, unknown> = {};
    if (tokenAmount.trim()) {
      const amount = Number(tokenAmount);
      if (!Number.isFinite(amount) || amount < 1) {
        toast.error('Token amount must be at least ₹1.');
        return;
      }
      payload.tokenAmount = amount;
    }
    if (isProperty) {
      payload.siteVisitStatus = siteVisitStatus;
      if (siteVisitAt) payload.siteVisitAt = new Date(siteVisitAt).toISOString();
      if (sellerName.trim()) payload.sellerName = sellerName.trim();
      if (sellerPhone.trim()) payload.sellerPhone = sellerPhone.trim();
      if (sellerPaymentDetails.trim()) {
        payload.sellerPaymentDetails = sellerPaymentDetails.trim();
      }
    }
    if (Object.keys(payload).length === 0) {
      toast.info('Provide at least one workflow detail to update.');
      return;
    }
    setSavingWorkflow(true);
    try {
      await api.patch(`/admin/slots/${id}/property-workflow`, payload);
      toast.success('Slot workflow details saved.');
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to update workflow details');
    } finally {
      setSavingWorkflow(false);
    }
  }

  return (
    <div>
      <div className="mb-4">
        <Link
          to="/slots"
          className="inline-flex items-center gap-1.5 text-xs font-bold text-emerald-brand hover:underline"
        >
          <ArrowLeft className="h-3.5 w-3.5" />
          Back to slots
        </Link>
      </div>

      <PageHeader
        title={slot?.productName || 'Slot Details'}
        subtitle={
          slot
            ? `${slot.categoryName || getRefName(slot.categoryId)} · ${slot.city} · Created by ${getRefName(slot.creatorId)}`
            : 'Inspect participants, bookings, discounts, and workflow actions.'
        }
        actions={
          <>
            {slot?.status === 'OPEN' ? (
              <Button variant="danger" size="sm" onClick={() => setCancelOpen(true)}>
                <Ban className="h-3.5 w-3.5" />
                Cancel slot
              </Button>
            ) : null}
            <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
              <RefreshCw className="h-3.5 w-3.5" />
              Refresh
            </Button>
          </>
        }
      />

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      {loading && !detail ? (
        <LoadingState label="Loading slot details…" />
      ) : slot ? (
        <div className="space-y-6">
          <div className="grid gap-4 md:grid-cols-4">
            <Card className="p-4">
              <p className="text-[11px] font-bold tracking-wider text-caption uppercase">Status</p>
              <div className="mt-2">
                <Badge status={slot.status}>{humanizeLabel(slot.status)}</Badge>
              </div>
              {slot.cancelReason ? (
                <p className="mt-2 text-xs text-danger">{slot.cancelReason}</p>
              ) : null}
            </Card>
            <Card className="p-4">
              <p className="text-[11px] font-bold tracking-wider text-caption uppercase">Members</p>
              <p className="mt-1.5 text-2xl font-extrabold text-heading">
                {slot.participantCount}
              </p>
              <p className="text-xs text-body">Qty per member: {slot.quantityPerUser}</p>
            </Card>
            <Card className="p-4">
              <p className="text-[11px] font-bold tracking-wider text-caption uppercase">
                Deadline (IST)
              </p>
              <p className="mt-1.5 text-sm font-bold text-heading">
                {formatDateTime(slot.deadline)}
              </p>
              {slot.discountRevealAt ? (
                <p className="mt-1 text-xs text-body">
                  Reveal: {formatDateTime(slot.discountRevealAt)}
                </p>
              ) : null}
            </Card>
            <Card className="p-4">
              <p className="text-[11px] font-bold tracking-wider text-caption uppercase">
                Locked Discount
              </p>
              <p className="mt-1.5 text-2xl font-extrabold text-emerald-brand">
                {slot.lockedDiscountPercent != null ? `${slot.lockedDiscountPercent}%` : '—'}
              </p>
              <p className="text-xs text-body">
                Token: {slot.tokenAmount != null ? formatCurrency(slot.tokenAmount) : 'Not set'}
              </p>
            </Card>
          </div>

          <div className="grid gap-6 lg:grid-cols-2">
            <Card className="p-5">
              <div className="mb-4 flex items-center gap-2">
                <Percent className="h-4 w-4 text-emerald-brand" />
                <h2 className="text-base font-extrabold text-heading">
                  Final Discount & Reveal
                </h2>
              </div>
              {slot.status !== 'CLOSED' ? (
                <p className="text-sm text-body">
                  Final discount controls become available once the slot status is{' '}
                  <strong>CLOSED</strong>.
                </p>
              ) : (
                <div className="space-y-4">
                  <form onSubmit={(e) => void handleSaveDiscount(e)} className="flex flex-wrap items-end gap-3">
                    <div className="min-w-[180px] flex-1">
                      <Field label="Final Discount (%)" required>
                        <Input
                          type="number"
                          step="0.01"
                          min="0"
                          max="100"
                          value={discountPercent}
                          onChange={(e) => setDiscountPercent(e.target.value)}
                          disabled={anyRevealed}
                          placeholder="e.g. 6.5"
                        />
                      </Field>
                    </div>
                    <Button type="submit" loading={savingDiscount} disabled={anyRevealed}>
                      <Save className="h-4 w-4" />
                      Save discount
                    </Button>
                  </form>

                  <div className="flex flex-wrap items-center justify-between gap-3 rounded-xl border border-gold-hairline bg-gold-soft/60 p-4">
                    <div>
                      <p className="text-sm font-bold text-emerald-brand">
                        {anyRevealed
                          ? 'Discount already revealed'
                          : 'Ready to reveal final offer?'}
                      </p>
                      <p className="text-xs text-body">
                        {anyRevealed
                          ? 'Members can now view their final discount in My Bookings.'
                          : isProperty && slot.siteVisitStatus !== 'COMPLETED'
                            ? 'Complete the site visit first before revealing the offer.'
                            : 'Immediately reveals the discount and sends live notifications.'}
                      </p>
                    </div>
                    {!anyRevealed ? (
                      <Button
                        variant="gold"
                        size="sm"
                        loading={revealing}
                        onClick={() => void handleReveal()}
                      >
                        <Eye className="h-3.5 w-3.5" />
                        Reveal now
                      </Button>
                    ) : null}
                  </div>
                </div>
              )}
            </Card>

            <Card className="p-5">
              <h2 className="mb-4 text-base font-extrabold text-heading">
                {isProperty ? 'Property Workflow & Seller Details' : 'Slot Token Configuration'}
              </h2>
              <form onSubmit={(e) => void handleSaveWorkflow(e)} className="space-y-3.5">
                <div className="grid gap-3 sm:grid-cols-2">
                  <Field label="Token Amount (INR)">
                    <Input
                      type="number"
                      min="1"
                      step="1"
                      value={tokenAmount}
                      onChange={(e) => setTokenAmount(e.target.value)}
                      placeholder="e.g. 50000"
                    />
                  </Field>
                  {isProperty ? (
                    <Field label="Site Visit Status">
                      <Select
                        value={siteVisitStatus}
                        onChange={(e) => setSiteVisitStatus(e.target.value as SiteVisitStatus)}
                      >
                        <option value="REQUESTED">Requested</option>
                        <option value="SCHEDULED">Scheduled</option>
                        <option value="COMPLETED">Completed</option>
                      </Select>
                    </Field>
                  ) : null}
                </div>

                {isProperty ? (
                  <>
                    <Field label="Site Visit Date & Time">
                      <Input
                        type="datetime-local"
                        value={siteVisitAt}
                        onChange={(e) => setSiteVisitAt(e.target.value)}
                      />
                    </Field>
                    <div className="grid gap-3 sm:grid-cols-2">
                      <Field label="Seller Name (Admin only)">
                        <Input
                          value={sellerName}
                          onChange={(e) => setSellerName(e.target.value)}
                          placeholder="Builder / Seller name"
                        />
                      </Field>
                      <Field label="Seller Phone (Admin only)">
                        <Input
                          value={sellerPhone}
                          onChange={(e) => setSellerPhone(e.target.value)}
                          placeholder="+91..."
                        />
                      </Field>
                    </div>
                    <Field label="Seller Payment Details (Admin only)">
                      <Textarea
                        rows={2}
                        value={sellerPaymentDetails}
                        onChange={(e) => setSellerPaymentDetails(e.target.value)}
                        placeholder="Account / UPI / settlement instructions"
                      />
                    </Field>
                  </>
                ) : null}

                <div className="flex justify-end pt-1">
                  <Button type="submit" loading={savingWorkflow}>
                    <Save className="h-4 w-4" />
                    Save workflow
                  </Button>
                </div>
              </form>
            </Card>
          </div>

          <Card className="overflow-hidden">
            <div className="flex items-center gap-2 border-b border-stone px-5 py-4">
              <Users className="h-4 w-4 text-emerald-brand" />
              <h2 className="text-base font-extrabold text-heading">
                Participants ({detail.participants.length})
              </h2>
            </div>
            {detail.participants.length === 0 ? (
              <EmptyState title="No participants in this slot" />
            ) : (
              <div className="overflow-x-auto">
                <table className="w-full min-w-[680px] text-left text-sm">
                  <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                    <tr>
                      <th className="px-5 py-3">Member</th>
                      <th className="px-4 py-3">Phone</th>
                      <th className="px-4 py-3">Joined</th>
                      <th className="px-4 py-3">Status</th>
                      <th className="px-5 py-3 text-right">Booking</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-stone">
                    {detail.participants.map((member, idx) => (
                      <tr key={`${member.email}-${idx}`} className="hover:bg-ivory/60">
                        <td className="px-5 py-3">
                          <p className="font-bold text-heading">{member.name}</p>
                          <p className="text-xs text-body">{member.email}</p>
                        </td>
                        <td className="px-4 py-3 text-body">{member.phone || '—'}</td>
                        <td className="px-4 py-3 text-xs text-body">
                          {formatDateTime(member.joinedAt)}
                        </td>
                        <td className="px-4 py-3">
                          <Badge status={member.status}>{humanizeLabel(member.status)}</Badge>
                        </td>
                        <td className="px-5 py-3 text-right">
                          {member.bookingId ? (
                            <Link
                              to={`/bookings?q=${encodeURIComponent(member.email)}`}
                              className="text-xs font-bold text-emerald-brand hover:underline"
                            >
                              View booking
                            </Link>
                          ) : (
                            <span className="text-xs text-caption">—</span>
                          )}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            )}
          </Card>

          {slot.status === 'CLOSED' && detail.bookings.length > 0 ? (
            <Card className="overflow-hidden">
              <div className="border-b border-stone px-5 py-4">
                <h2 className="text-base font-extrabold text-heading">
                  Slot Bookings ({detail.bookings.length})
                </h2>
              </div>
              <div className="overflow-x-auto">
                <table className="w-full min-w-[680px] text-left text-sm">
                  <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                    <tr>
                      <th className="px-5 py-3">Customer</th>
                      <th className="px-4 py-3">Qty</th>
                      <th className="px-4 py-3">Discount</th>
                      <th className="px-4 py-3">Final Price</th>
                      <th className="px-4 py-3">Reveal State</th>
                      <th className="px-5 py-3">Fulfillment</th>
                    </tr>
                  </thead>
                  <tbody className="divide-y divide-stone">
                    {detail.bookings.map((b) => (
                      <tr key={b.bookingId} className="hover:bg-ivory/60">
                        <td className="px-5 py-3">
                          <p className="font-bold text-heading">{b.name}</p>
                          <p className="text-xs text-body">{b.email}</p>
                        </td>
                        <td className="px-4 py-3 text-body">{b.quantityPerUser}</td>
                        <td className="px-4 py-3 font-bold text-emerald-brand">
                          {b.lockedDiscountPercent != null ? `${b.lockedDiscountPercent}%` : '—'}
                        </td>
                        <td className="px-4 py-3 text-body">{formatCurrency(b.finalPrice)}</td>
                        <td className="px-4 py-3">
                          <Badge status={b.discountStatus}>{humanizeLabel(b.discountStatus)}</Badge>
                        </td>
                        <td className="px-5 py-3">
                          <Badge status={b.fulfillmentStatus}>
                            {humanizeLabel(b.fulfillmentStatus)}
                          </Badge>
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            </Card>
          ) : null}
        </div>
      ) : null}

      <Modal
        open={cancelOpen}
        title="Cancel open slot"
        subtitle="Members who joined this slot will receive a cancellation notification."
        onClose={() => setCancelOpen(false)}
        maxWidth="max-w-md"
      >
        <form onSubmit={(e) => void handleCancel(e)} className="space-y-4">
          <Field label="Cancellation reason" hint="5 to 200 characters" required>
            <Textarea
              rows={3}
              minLength={5}
              maxLength={200}
              required
              value={cancelReason}
              onChange={(e) => setCancelReason(e.target.value)}
              placeholder="Explain why this buying slot is being cancelled…"
            />
          </Field>
          <div className="flex justify-end gap-2">
            <Button variant="secondary" onClick={() => setCancelOpen(false)}>
              Keep slot
            </Button>
            <Button type="submit" variant="danger" loading={cancelling}>
              Confirm cancellation
            </Button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
