import { useCallback, useEffect, useState } from 'react';
import type { FormEvent } from 'react';
import { Percent, RefreshCw, Truck } from 'lucide-react';
import { api } from '../services/api';
import type { ConstructionOrderGroup } from '../types/api';
import { formatCurrency, formatDateTime, humanizeLabel } from '../utils/format';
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
} from '../components/ui';

export function ConstructionOrdersPage() {
  const toast = useToast();
  const [groups, setGroups] = useState<ConstructionOrderGroup[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [dispatchingId, setDispatchingId] = useState<string | null>(null);

  const [discountGroup, setDiscountGroup] = useState<ConstructionOrderGroup | null>(null);
  const [discountPercent, setDiscountPercent] = useState('');
  const [unitPrice, setUnitPrice] = useState('');
  const [savingDiscount, setSavingDiscount] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.get<ConstructionOrderGroup[]>('/admin/construction-orders');
      setGroups(Array.isArray(res) ? res : []);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load construction orders');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load();
  }, [load]);

  function openDiscountModal(group: ConstructionOrderGroup) {
    setDiscountGroup(group);
    setDiscountPercent(group.finalDiscountPercent != null ? String(group.finalDiscountPercent) : '');
    setUnitPrice(group.unitPrice != null ? String(group.unitPrice) : '');
  }

  async function handleSetDiscount(event: FormEvent) {
    event.preventDefault();
    if (!discountGroup) return;
    const pct = Number(discountPercent);
    if (!Number.isFinite(pct) || pct <= 0 || pct > 100) {
      toast.error('Enter a discount percentage between 0.01 and 100.');
      return;
    }
    const payload: Record<string, unknown> = { discountPercent: pct };
    if (unitPrice.trim()) {
      const price = Number(unitPrice);
      if (!Number.isFinite(price) || price <= 0) {
        toast.error('Unit price must be a positive number.');
        return;
      }
      payload.unitPrice = price;
    }
    setSavingDiscount(true);
    try {
      const updated = await api.patch<ConstructionOrderGroup[]>(
        `/admin/construction-orders/groups/${encodeURIComponent(discountGroup.groupKey)}/discount`,
        payload,
      );
      setGroups(Array.isArray(updated) ? updated : []);
      setDiscountGroup(null);
      toast.success(`Group discount applied to ${discountGroup.brand}.`);
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to apply group discount');
    } finally {
      setSavingDiscount(false);
    }
  }

  async function handleDispatch(orderId: string) {
    if (!window.confirm('Mark this order as out for delivery?')) return;
    setDispatchingId(orderId);
    try {
      const updated = await api.patch<ConstructionOrderGroup[]>(
        `/admin/construction-orders/${orderId}/send-delivery`,
      );
      setGroups(Array.isArray(updated) ? updated : []);
      toast.success('Order dispatched for delivery.');
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to dispatch order');
    } finally {
      setDispatchingId(null);
    }
  }

  return (
    <div>
      <PageHeader
        title="Construction Material Orders"
        subtitle="Manage grouped cement, steel, sand, aggregate, and brick orders — apply final discounts and dispatch deliveries."
        actions={
          <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
            <RefreshCw className="h-3.5 w-3.5" />
            Refresh
          </Button>
        }
      />

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      {loading && groups.length === 0 ? (
        <LoadingState label="Loading construction order groups…" />
      ) : groups.length === 0 ? (
        <Card>
          <EmptyState
            title="No construction orders yet"
            description="Orders placed for cement, steel, sand, aggregate, or bricks will be grouped here."
          />
        </Card>
      ) : (
        <div className="space-y-5">
          {groups.map((group) => {
            const waitingCount = group.orders.filter((o) => o.status === 'GROUP_BUILDING').length;
            return (
              <Card key={group.groupKey} className="overflow-hidden">
                <div className="flex flex-wrap items-center justify-between gap-4 border-b border-stone bg-ivory px-5 py-4">
                  <div>
                    <div className="flex flex-wrap items-center gap-2">
                      <h2 className="text-base font-extrabold text-heading">{group.brand}</h2>
                      <Badge tone="emerald">{humanizeLabel(group.materialKey)}</Badge>
                      <span className="font-mono text-xs text-caption">{group.groupKey}</span>
                    </div>
                    <p className="mt-0.5 text-xs text-body">
                      {group.orders.length} order{group.orders.length === 1 ? '' : 's'} · Unit
                      price: {formatCurrency(group.unitPrice)} / {group.priceUnit} · Final discount:{' '}
                      {group.finalDiscountPercent != null ? `${group.finalDiscountPercent}%` : 'Pending'}
                    </p>
                  </div>
                  {waitingCount > 0 ? (
                    <Button size="sm" variant="gold" onClick={() => openDiscountModal(group)}>
                      <Percent className="h-3.5 w-3.5" />
                      Set discount ({waitingCount} waiting)
                    </Button>
                  ) : null}
                </div>
                <div className="overflow-x-auto">
                  <table className="w-full min-w-[780px] text-left text-sm">
                    <thead className="border-b border-stone text-[11px] font-bold tracking-wider text-caption uppercase">
                      <tr>
                        <th className="px-5 py-3">Customer</th>
                        <th className="px-4 py-3">Qty</th>
                        <th className="px-4 py-3">Total</th>
                        <th className="px-4 py-3">Payment</th>
                        <th className="px-4 py-3">Status</th>
                        <th className="px-4 py-3">Placed</th>
                        <th className="px-5 py-3 text-right">Action</th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-stone">
                      {group.orders.map((order) => (
                        <tr key={order._id} className="hover:bg-ivory/60">
                          <td className="px-5 py-3">
                            <p className="font-bold text-heading">{order.fullName}</p>
                            <p className="text-xs text-body">{order.mobile}</p>
                          </td>
                          <td className="px-4 py-3 text-body">
                            {order.quantity} {order.unit}
                            {order.sizeMm ? ` (${order.sizeMm}mm)` : ''}
                          </td>
                          <td className="px-4 py-3 font-semibold text-heading">
                            {formatCurrency(order.finalPrice ?? order.bookingTotal)}
                          </td>
                          <td className="px-4 py-3">
                            <Badge status={order.paymentStatus}>
                              {humanizeLabel(order.paymentStatus || 'unpaid')}
                            </Badge>
                          </td>
                          <td className="px-4 py-3">
                            <Badge status={order.status}>{humanizeLabel(order.status)}</Badge>
                          </td>
                          <td className="px-4 py-3 text-xs text-body">
                            {formatDateTime(order.createdAt)}
                          </td>
                          <td className="px-5 py-3 text-right">
                            {order.status === 'DELIVERY_DETAILS_GIVEN' ? (
                              <Button
                                size="sm"
                                loading={dispatchingId === order._id}
                                onClick={() => void handleDispatch(order._id)}
                              >
                                <Truck className="h-3.5 w-3.5" />
                                Dispatch
                              </Button>
                            ) : (
                              <span className="text-xs text-caption">—</span>
                            )}
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </Card>
            );
          })}
        </div>
      )}

      <Modal
        open={Boolean(discountGroup)}
        title={`Set group discount — ${discountGroup?.brand ?? ''}`}
        subtitle="Applies to all orders in GROUP_BUILDING status and notifies customers."
        onClose={() => setDiscountGroup(null)}
        maxWidth="max-w-md"
      >
        <form onSubmit={(e) => void handleSetDiscount(e)} className="space-y-4">
          <Field label="Final Discount (%)" required>
            <Input
              type="number"
              required
              min="0.01"
              max="100"
              step="0.01"
              value={discountPercent}
              onChange={(e) => setDiscountPercent(e.target.value)}
              placeholder="e.g. 8.5"
            />
          </Field>
          <Field
            label={`Base Price per ${discountGroup?.priceUnit ?? 'unit'} (INR)`}
            hint="Leave blank to use the group's existing unit price."
          >
            <Input
              type="number"
              min="0.01"
              step="0.01"
              value={unitPrice}
              onChange={(e) => setUnitPrice(e.target.value)}
              placeholder="e.g. 380"
            />
          </Field>
          <div className="flex justify-end gap-2">
            <Button variant="secondary" onClick={() => setDiscountGroup(null)}>
              Cancel
            </Button>
            <Button type="submit" loading={savingDiscount}>
              Apply discount
            </Button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
