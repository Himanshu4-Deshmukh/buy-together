import { useCallback, useEffect, useState } from 'react';
import { Check, RefreshCw, X } from 'lucide-react';
import { api } from '../services/api';
import type { SellerApplication, SellerVerificationStatus } from '../types/api';
import { formatDate, getRefEmail, getRefName, humanizeLabel } from '../utils/format';
import { useToast } from '../context/ToastContext';
import {
  Badge,
  Button,
  Card,
  EmptyState,
  ErrorBanner,
  LoadingState,
  PageHeader,
} from '../components/ui';

export function SellersPage() {
  const toast = useToast();
  const [applications, setApplications] = useState<SellerApplication[]>([]);
  const [status, setStatus] = useState<'' | SellerVerificationStatus>('');
  const [loading, setLoading] = useState(true);
  const [decidingId, setDecidingId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.get<SellerApplication[]>('/sellers/admin/applications', {
        status: status || undefined,
      });
      setApplications(Array.isArray(res) ? res : []);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load seller applications');
    } finally {
      setLoading(false);
    }
  }, [status]);

  useEffect(() => {
    void load();
  }, [load]);

  async function decide(app: SellerApplication, approve: boolean) {
    const label = approve ? 'approve' : 'reject';
    if (!window.confirm(`Are you sure you want to ${label} "${app.businessName}"?`)) return;
    setDecidingId(app._id);
    try {
      await api.patch(`/sellers/admin/${app._id}/${approve ? 'approve' : 'reject'}`);
      toast.success(`${app.businessName} ${approve ? 'approved' : 'rejected'}.`);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : `Failed to ${label} seller`);
    } finally {
      setDecidingId(null);
    }
  }

  return (
    <div>
      <PageHeader
        title="Seller Applications"
        subtitle="Review business profiles, GST details, and approve or reject seller onboarding requests."
        actions={
          <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
            <RefreshCw className="h-3.5 w-3.5" />
            Refresh
          </Button>
        }
      />

      <Card className="mb-5 p-4">
        <div className="flex flex-wrap gap-1.5">
          {(['', 'PENDING', 'APPROVED', 'REJECTED'] as const).map((item) => (
            <button
              key={item || 'ALL'}
              type="button"
              onClick={() => setStatus(item)}
              className={`cursor-pointer rounded-xl px-3.5 py-2 text-xs font-bold transition ${
                status === item
                  ? 'bg-emerald-brand text-ivory'
                  : 'bg-sand text-body hover:bg-stone'
              }`}
            >
              {item ? humanizeLabel(item) : 'All applications'}
            </button>
          ))}
        </div>
      </Card>

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      <Card className="overflow-hidden">
        {loading && applications.length === 0 ? (
          <LoadingState label="Loading seller applications…" />
        ) : applications.length === 0 ? (
          <EmptyState
            title="No seller applications found"
            description="Seller onboarding requests submitted by users will appear here."
          />
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full min-w-[820px] text-left text-sm">
              <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                <tr>
                  <th className="px-5 py-3.5">Business</th>
                  <th className="px-4 py-3.5">Applicant</th>
                  <th className="px-4 py-3.5">Location</th>
                  <th className="px-4 py-3.5">GST</th>
                  <th className="px-4 py-3.5">Status</th>
                  <th className="px-4 py-3.5">Applied</th>
                  <th className="px-5 py-3.5 text-right">Action</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-stone">
                {applications.map((app) => (
                  <tr key={app._id} className="hover:bg-ivory/60">
                    <td className="px-5 py-3.5">
                      <p className="font-bold text-heading">{app.businessName}</p>
                      <p className="text-xs text-caption">{app.businessType}</p>
                    </td>
                    <td className="px-4 py-3.5">
                      <p className="font-semibold text-heading">{getRefName(app.userId)}</p>
                      <p className="text-xs text-body">{getRefEmail(app.userId)}</p>
                    </td>
                    <td className="px-4 py-3.5 text-xs text-body">
                      {app.city}, {app.state} — {app.pincode}
                    </td>
                    <td className="px-4 py-3.5 font-mono text-xs text-body">
                      {app.gstNumber || '—'}
                    </td>
                    <td className="px-4 py-3.5">
                      <Badge status={app.verificationStatus}>
                        {humanizeLabel(app.verificationStatus)}
                      </Badge>
                    </td>
                    <td className="px-4 py-3.5 text-xs text-body">{formatDate(app.createdAt)}</td>
                    <td className="px-5 py-3.5">
                      <div className="flex justify-end gap-1.5">
                        {app.verificationStatus !== 'APPROVED' ? (
                          <Button
                            size="sm"
                            loading={decidingId === app._id}
                            onClick={() => void decide(app, true)}
                          >
                            <Check className="h-3.5 w-3.5" />
                            Approve
                          </Button>
                        ) : null}
                        {app.verificationStatus !== 'REJECTED' ? (
                          <Button
                            size="sm"
                            variant="danger"
                            loading={decidingId === app._id}
                            onClick={() => void decide(app, false)}
                          >
                            <X className="h-3.5 w-3.5" />
                            Reject
                          </Button>
                        ) : null}
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>
    </div>
  );
}
