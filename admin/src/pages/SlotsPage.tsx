import { useCallback, useEffect, useState } from 'react';
import { Link, useSearchParams } from 'react-router-dom';
import { ArrowRight, RefreshCw } from 'lucide-react';
import { api } from '../services/api';
import type { Category, PaginatedResponse, Slot, SlotStatus } from '../types/api';
import { formatDate, getRefName, humanizeLabel } from '../utils/format';
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorBanner,
  LoadingState,
  PageHeader,
  PaginationBar,
  Select,
} from '../components/ui';

export function SlotsPage() {
  const [searchParams, setSearchParams] = useSearchParams();
  const initialStatus = (searchParams.get('status') || '') as '' | SlotStatus;
  const [status, setStatus] = useState<'' | SlotStatus>(initialStatus);
  const [categoryId, setCategoryId] = useState('');
  const [categories, setCategories] = useState<Category[]>([]);
  const [data, setData] = useState<PaginatedResponse<Slot> | null>(null);
  const [page, setPage] = useState(1);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    api
      .get<PaginatedResponse<Category>>('/admin/categories', { page: 1, limit: 50 })
      .then((res) => setCategories(res.items.filter((c) => c.kind !== 'LISTING')))
      .catch(() => setCategories([]));
  }, []);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.get<PaginatedResponse<Slot>>('/admin/slots', {
        page,
        limit: 20,
        status: status || undefined,
        categoryId: categoryId || undefined,
      });
      setData(res);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load slots');
    } finally {
      setLoading(false);
    }
  }, [page, status, categoryId]);

  useEffect(() => {
    void load();
  }, [load]);

  function handleStatusChange(next: '' | SlotStatus) {
    setPage(1);
    setStatus(next);
    const params = new URLSearchParams(searchParams);
    if (next) params.set('status', next);
    else params.delete('status');
    setSearchParams(params, { replace: true });
  }

  return (
    <div>
      <PageHeader
        title="Slots"
        subtitle="Manage group buying periods, property site visits, final discounts, and early reveals."
        actions={
          <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
            <RefreshCw className="h-3.5 w-3.5" />
            Refresh
          </Button>
        }
      />

      <Card className="mb-5 p-4">
        <div className="flex flex-wrap items-center gap-3">
          <div className="flex flex-wrap gap-1.5">
            {(['', 'OPEN', 'CLOSED', 'CANCELLED'] as const).map((item) => (
              <button
                key={item || 'ALL'}
                type="button"
                onClick={() => handleStatusChange(item)}
                className={`cursor-pointer rounded-xl px-3.5 py-2 text-xs font-bold transition ${
                  status === item
                    ? 'bg-emerald-brand text-ivory'
                    : 'bg-sand text-body hover:bg-stone'
                }`}
              >
                {item ? humanizeLabel(item) : 'All statuses'}
              </button>
            ))}
          </div>
          <div className="ml-auto w-full sm:w-60">
            <Select
              value={categoryId}
              onChange={(e) => {
                setPage(1);
                setCategoryId(e.target.value);
              }}
            >
              <option value="">All slot categories</option>
              {categories.map((cat) => (
                <option key={cat._id} value={cat._id}>
                  {cat.name}
                </option>
              ))}
            </Select>
          </div>
        </div>
      </Card>

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      <Card className="overflow-hidden">
        {loading && !data ? (
          <LoadingState label="Loading slots…" />
        ) : !data || data.items.length === 0 ? (
          <EmptyState
            title="No slots found"
            description="No group-buying slots match the selected status or category filter."
          />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[820px] text-left text-sm">
                <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                  <tr>
                    <th className="px-5 py-3.5">Slot / Product</th>
                    <th className="px-4 py-3.5">Category</th>
                    <th className="px-4 py-3.5">City</th>
                    <th className="px-4 py-3.5">Creator</th>
                    <th className="px-4 py-3.5">Members</th>
                    <th className="px-4 py-3.5">Ends</th>
                    <th className="px-4 py-3.5">Status</th>
                    <th className="px-5 py-3.5 text-right">Manage</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-stone">
                  {data.items.map((slot) => (
                    <tr key={slot._id} className="transition hover:bg-ivory/60">
                      <td className="px-5 py-3.5">
                        <p className="font-bold text-heading">{slot.productName}</p>
                        <p className="text-xs text-caption">Qty/user: {slot.quantityPerUser}</p>
                      </td>
                      <td className="px-4 py-3.5 text-body">
                        {getRefName(slot.categoryId, slot.categoryName || '—')}
                      </td>
                      <td className="px-4 py-3.5 text-body">{slot.city}</td>
                      <td className="px-4 py-3.5 text-xs text-body">
                        {getRefName(slot.creatorId, '—')}
                      </td>
                      <td className="px-4 py-3.5 font-bold text-heading">
                        {slot.participantCount}
                      </td>
                      <td className="px-4 py-3.5 text-xs text-body">
                        {slot.lastJoinDate || formatDate(slot.deadline)}
                      </td>
                      <td className="px-4 py-3.5">
                        <Badge status={slot.status}>{humanizeLabel(slot.status)}</Badge>
                      </td>
                      <td className="px-5 py-3.5 text-right">
                        <Link
                          to={`/slots/${slot._id}`}
                          className="inline-flex items-center gap-1 rounded-lg border border-gold-hairline bg-surface px-3 py-1.5 text-xs font-bold text-emerald-brand transition hover:bg-gold-soft"
                        >
                          Open
                          <ArrowRight className="h-3.5 w-3.5" />
                        </Link>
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
    </div>
  );
}
