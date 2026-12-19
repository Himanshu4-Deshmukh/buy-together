import { useCallback, useEffect, useState } from 'react';
import { Check, RefreshCw, Search, X } from 'lucide-react';
import { api } from '../services/api';
import type { PaginatedResponse, Product } from '../types/api';
import { formatCurrency, formatDate, getRefName, humanizeLabel } from '../utils/format';
import { useToast } from '../context/ToastContext';
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorBanner,
  Input,
  LoadingState,
  PageHeader,
  PaginationBar,
} from '../components/ui';

type TabKey = 'pending' | 'active';

export function ProductsPage() {
  const toast = useToast();
  const [tab, setTab] = useState<TabKey>('pending');

  const [pendingData, setPendingData] = useState<PaginatedResponse<Product> | null>(null);
  const [pendingPage, setPendingPage] = useState(1);
  const [pendingLoading, setPendingLoading] = useState(true);
  const [pendingError, setPendingError] = useState<string | null>(null);

  const [activeData, setActiveData] = useState<PaginatedResponse<Product> | null>(null);
  const [activePage, setActivePage] = useState(1);
  const [activeLoading, setActiveLoading] = useState(true);
  const [activeError, setActiveError] = useState<string | null>(null);

  const [search, setSearch] = useState('');
  const [searchTerm, setSearchTerm] = useState('');
  const [reviewingId, setReviewingId] = useState<string | null>(null);

  const loadPending = useCallback(async () => {
    setPendingLoading(true);
    setPendingError(null);
    try {
      const res = await api.get<PaginatedResponse<Product>>('/products/admin', {
        page: pendingPage,
        limit: 20,
        search: searchTerm || undefined,
      });
      setPendingData(res);
    } catch (err) {
      setPendingError(err instanceof Error ? err.message : 'Failed to load pending products');
    } finally {
      setPendingLoading(false);
    }
  }, [pendingPage, searchTerm]);

  const loadActive = useCallback(async () => {
    setActiveLoading(true);
    setActiveError(null);
    try {
      const res = await api.get<PaginatedResponse<Product>>('/products', {
        page: activePage,
        limit: 20,
        search: searchTerm || undefined,
      });
      setActiveData(res);
    } catch (err) {
      setActiveError(err instanceof Error ? err.message : 'Failed to load active products');
    } finally {
      setActiveLoading(false);
    }
  }, [activePage, searchTerm]);

  useEffect(() => {
    void loadPending();
  }, [loadPending]);

  useEffect(() => {
    void loadActive();
  }, [loadActive]);

  useEffect(() => {
    const timer = window.setTimeout(() => {
      setPendingPage(1);
      setActivePage(1);
      setSearchTerm(search.trim());
    }, 300);
    return () => window.clearTimeout(timer);
  }, [search]);

  async function refreshAll() {
    await Promise.all([loadPending(), loadActive()]);
  }

  async function reviewProduct(product: Product, approve: boolean) {
    const action = approve ? 'approve' : 'reject';
    if (!approve && !window.confirm(`Reject "${product.name}"?`)) return;
    setReviewingId(product._id);
    try {
      await api.patch(`/products/admin/${encodeURIComponent(product._id)}/${action}`);
      toast.success(`"${product.name}" ${approve ? 'approved and published' : 'rejected'}.`);
      const wasLastOnPage = (pendingData?.items.length ?? 0) <= 1 && pendingPage > 1;
      if (wasLastOnPage) {
        setPendingPage((prev) => Math.max(1, prev - 1));
        await loadActive();
      } else {
        await refreshAll();
      }
    } catch (err) {
      toast.error(err instanceof Error ? err.message : `Failed to ${action} product`);
    } finally {
      setReviewingId(null);
    }
  }

  const isPendingTab = tab === 'pending';
  const currentData = isPendingTab ? pendingData : activeData;
  const currentLoading = isPendingTab ? pendingLoading : activeLoading;
  const currentError = isPendingTab ? pendingError : activeError;
  const pendingCount = pendingData?.pagination.total ?? 0;

  return (
    <div>
      <PageHeader
        title="Products & Moderation"
        subtitle="Review pending seller submissions and browse active marketplace products."
        actions={
          <Button
            variant="secondary"
            size="sm"
            onClick={() => void refreshAll()}
            loading={pendingLoading || activeLoading}
          >
            <RefreshCw className="h-3.5 w-3.5" />
            Refresh
          </Button>
        }
      />

      <div className="mb-5 flex flex-wrap items-center justify-between gap-3">
        <div className="flex flex-wrap gap-1.5">
          <button
            type="button"
            onClick={() => setTab('pending')}
            className={`inline-flex cursor-pointer items-center gap-2 rounded-xl px-4 py-2 text-xs font-bold transition ${
              isPendingTab
                ? 'bg-emerald-brand text-ivory'
                : 'border border-stone bg-surface text-body hover:bg-sand'
            }`}
          >
            Pending Approval
            <span
              className={`rounded-full px-2 py-0.5 text-[10px] font-extrabold ${
                isPendingTab ? 'bg-gold text-dark' : 'bg-warning-soft text-warning'
              }`}
            >
              {pendingCount}
            </span>
          </button>
          <button
            type="button"
            onClick={() => setTab('active')}
            className={`inline-flex cursor-pointer items-center gap-2 rounded-xl px-4 py-2 text-xs font-bold transition ${
              !isPendingTab
                ? 'bg-emerald-brand text-ivory'
                : 'border border-stone bg-surface text-body hover:bg-sand'
            }`}
          >
            Active Products
            <span
              className={`rounded-full px-2 py-0.5 text-[10px] font-extrabold ${
                !isPendingTab ? 'bg-gold text-dark' : 'bg-emerald-soft text-emerald-brand'
              }`}
            >
              {activeData?.pagination.total ?? 0}
            </span>
          </button>
        </div>

        <div className="relative w-full max-w-sm">
          <Search className="pointer-events-none absolute top-1/2 left-3.5 h-4 w-4 -translate-y-1/2 text-caption" />
          <Input
            placeholder={
              isPendingTab ? 'Search pending products, brands, city…' : 'Search active products…'
            }
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="pl-10"
          />
        </div>
      </div>

      {currentError ? (
        <ErrorBanner
          message={currentError}
          onRetry={() => void (isPendingTab ? loadPending() : loadActive())}
        />
      ) : null}

      <Card className="overflow-hidden">
        {currentLoading && !currentData ? (
          <LoadingState
            label={isPendingTab ? 'Loading pending products…' : 'Loading active products…'}
          />
        ) : !currentData || currentData.items.length === 0 ? (
          <EmptyState
            title={
              isPendingTab ? 'No products awaiting approval' : 'No active products found'
            }
            description={
              isPendingTab
                ? searchTerm
                  ? 'No pending submissions match your search.'
                  : 'All submitted seller products have been reviewed.'
                : 'Approved seller products will appear here.'
            }
          />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[820px] text-left text-sm">
                <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                  <tr>
                    <th className="px-5 py-3.5">Product</th>
                    <th className="px-4 py-3.5">Seller</th>
                    <th className="px-4 py-3.5">Category</th>
                    <th className="px-4 py-3.5">City</th>
                    <th className="px-4 py-3.5">Price</th>
                    <th className="px-4 py-3.5">Stock</th>
                    {isPendingTab ? (
                      <>
                        <th className="px-4 py-3.5">Submitted</th>
                        <th className="px-5 py-3.5 text-right">Action</th>
                      </>
                    ) : (
                      <th className="px-5 py-3.5">Status</th>
                    )}
                  </tr>
                </thead>
                <tbody className="divide-y divide-stone">
                  {currentData.items.map((product) => (
                    <tr key={product._id} className="hover:bg-ivory/60">
                      <td className="px-5 py-3.5">
                        <p className="font-bold text-heading">{product.name}</p>
                        <p className="text-xs text-caption">
                          {product.brand || product.slug}
                          {product.maxDiscountPercent != null
                            ? ` · Max ${product.maxDiscountPercent}% off`
                            : ''}
                        </p>
                      </td>
                      <td className="px-4 py-3.5 text-body">{getRefName(product.sellerId)}</td>
                      <td className="px-4 py-3.5 text-body">{getRefName(product.categoryId)}</td>
                      <td className="px-4 py-3.5 text-body">{product.city}</td>
                      <td className="px-4 py-3.5 font-semibold text-heading">
                        {formatCurrency(product.regularPrice)}
                      </td>
                      <td className="px-4 py-3.5 text-body">{product.stockQuantity}</td>
                      {isPendingTab ? (
                        <>
                          <td className="px-4 py-3.5 text-xs text-body">
                            {formatDate(product.createdAt)}
                          </td>
                          <td className="px-5 py-3.5">
                            <div className="flex justify-end gap-1.5">
                              <Button
                                size="sm"
                                loading={reviewingId === product._id}
                                onClick={() => void reviewProduct(product, true)}
                              >
                                <Check className="h-3.5 w-3.5" />
                                Approve
                              </Button>
                              <Button
                                size="sm"
                                variant="danger"
                                loading={reviewingId === product._id}
                                onClick={() => void reviewProduct(product, false)}
                              >
                                <X className="h-3.5 w-3.5" />
                                Reject
                              </Button>
                            </div>
                          </td>
                        </>
                      ) : (
                        <td className="px-5 py-3.5">
                          <Badge status={product.status}>{humanizeLabel(product.status)}</Badge>
                        </td>
                      )}
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <PaginationBar
              pagination={currentData.pagination}
              onPageChange={isPendingTab ? setPendingPage : setActivePage}
            />
          </>
        )}
      </Card>
    </div>
  );
}
