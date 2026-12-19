import { useCallback, useEffect, useState } from 'react';
import { RefreshCw } from 'lucide-react';
import { api } from '../services/api';
import type { Booking, PaginatedResponse, TokenPaymentMode } from '../types/api';
import {
  formatCurrency,
  formatDateTime,
  getRefEmail,
  getRefName,
  humanizeLabel,
} from '../utils/format';
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorBanner,
  LoadingState,
  PageHeader,
  PaginationBar,
} from '../components/ui';

export function TokenPaymentsPage() {
  const [data, setData] = useState<PaginatedResponse<Booking> | null>(null);
  const [mode, setMode] = useState<'' | TokenPaymentMode>('');
  const [page, setPage] = useState(1);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.get<PaginatedResponse<Booking>>('/admin/token-payments', {
        page,
        limit: 20,
        mode: mode || undefined,
      });
      setData(res);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load token payments');
    } finally {
      setLoading(false);
    }
  }, [page, mode]);

  useEffect(() => {
    void load();
  }, [load]);

  return (
    <div>
      <PageHeader
        title="Token Payments"
        subtitle="Audit recorded property token receipts across Razorpay, manual, and simulated modes."
        actions={
          <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
            <RefreshCw className="h-3.5 w-3.5" />
            Refresh
          </Button>
        }
      />

      <Card className="mb-5 p-4">
        <div className="flex flex-wrap gap-1.5">
          {(['', 'RAZORPAY', 'MANUAL', 'SIMULATED'] as const).map((item) => (
            <button
              key={item || 'ALL'}
              type="button"
              onClick={() => {
                setPage(1);
                setMode(item);
              }}
              className={`cursor-pointer rounded-xl px-3.5 py-2 text-xs font-bold transition ${
                mode === item
                  ? 'bg-emerald-brand text-ivory'
                  : 'bg-sand text-body hover:bg-stone'
              }`}
            >
              {item ? humanizeLabel(item) : 'All modes'}
            </button>
          ))}
        </div>
      </Card>

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      <Card className="overflow-hidden">
        {loading && !data ? (
          <LoadingState label="Loading token payments…" />
        ) : !data || data.items.length === 0 ? (
          <EmptyState
            title="No token payments found"
            description="Verified property token receipts will appear here once recorded."
          />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[820px] text-left text-sm">
                <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                  <tr>
                    <th className="px-5 py-3.5">Customer</th>
                    <th className="px-4 py-3.5">Property Slot</th>
                    <th className="px-4 py-3.5">Amount</th>
                    <th className="px-4 py-3.5">Mode & Method</th>
                    <th className="px-4 py-3.5">Receipt / Ref</th>
                    <th className="px-5 py-3.5">Paid At (IST)</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-stone">
                  {data.items.map((item) => {
                    const slotObj =
                      item.slotId && typeof item.slotId === 'object' ? item.slotId : null;
                    const amount = item.tokenPaymentAmount ?? slotObj?.tokenAmount ?? null;
                    return (
                      <tr key={item._id} className="transition hover:bg-ivory/60">
                        <td className="px-5 py-3.5">
                          <p className="font-bold text-heading">
                            {getRefName(item.userId, 'Customer')}
                          </p>
                          <p className="text-xs text-body">{getRefEmail(item.userId)}</p>
                        </td>
                        <td className="px-4 py-3.5">
                          <p className="font-semibold text-heading">
                            {slotObj?.productName || item.productName}
                          </p>
                          <p className="text-xs text-caption">{slotObj?.city || '—'}</p>
                        </td>
                        <td className="px-4 py-3.5 font-extrabold text-emerald-brand">
                          {formatCurrency(amount)}
                        </td>
                        <td className="px-4 py-3.5">
                          <div className="flex flex-wrap items-center gap-1.5">
                            <Badge status={item.tokenPaymentMode}>
                              {humanizeLabel(item.tokenPaymentMode || 'MANUAL')}
                            </Badge>
                            {item.tokenPaymentMethod ? (
                              <span className="text-xs text-body">
                                {humanizeLabel(item.tokenPaymentMethod)}
                              </span>
                            ) : null}
                          </div>
                        </td>
                        <td className="px-4 py-3.5 font-mono text-xs text-heading">
                          <p>{item.tokenReceiptNumber || '—'}</p>
                          {item.tokenPaymentReference ? (
                            <p className="text-[11px] text-caption">
                              {item.tokenPaymentReference}
                            </p>
                          ) : null}
                        </td>
                        <td className="px-5 py-3.5 text-xs text-body">
                          {formatDateTime(item.tokenPaidAt)}
                        </td>
                      </tr>
                    );
                  })}
                </tbody>
              </table>
            </div>
            <PaginationBar pagination={data.pagination} onPageChange={setPage} />
          </>
        )}
      </Card>
    </div>
  );
}
