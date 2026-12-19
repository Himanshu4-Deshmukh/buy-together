import { useCallback, useEffect, useState } from 'react';
import { RefreshCw } from 'lucide-react';
import { api } from '../services/api';
import type { AuditLog, PaginatedResponse } from '../types/api';
import { formatDateTime, getRefEmail, getRefName, humanizeLabel } from '../utils/format';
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

export function AuditLogsPage() {
  const [data, setData] = useState<PaginatedResponse<AuditLog> | null>(null);
  const [page, setPage] = useState(1);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.get<PaginatedResponse<AuditLog>>('/admin/audit-logs', {
        page,
        limit: 25,
      });
      setData(res);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load audit logs');
    } finally {
      setLoading(false);
    }
  }, [page]);

  useEffect(() => {
    void load();
  }, [load]);

  return (
    <div>
      <PageHeader
        title="Audit Logs"
        subtitle="Chronological trail of privileged administrative actions across the platform."
        actions={
          <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
            <RefreshCw className="h-3.5 w-3.5" />
            Refresh
          </Button>
        }
      />

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      <Card className="overflow-hidden">
        {loading && !data ? (
          <LoadingState label="Loading audit logs…" />
        ) : !data || data.items.length === 0 ? (
          <EmptyState
            title="No audit events yet"
            description="Administrative actions such as suspending users, revealing discounts, or deleting properties are logged automatically."
          />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[780px] text-left text-sm">
                <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                  <tr>
                    <th className="px-5 py-3.5">Action</th>
                    <th className="px-4 py-3.5">Admin</th>
                    <th className="px-4 py-3.5">Target</th>
                    <th className="px-4 py-3.5">Reason / Details</th>
                    <th className="px-5 py-3.5">Timestamp (IST)</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-stone">
                  {data.items.map((log) => (
                    <tr key={log._id} className="hover:bg-ivory/60">
                      <td className="px-5 py-3.5">
                        <Badge tone="emerald">{humanizeLabel(log.action)}</Badge>
                      </td>
                      <td className="px-4 py-3.5">
                        <p className="font-semibold text-heading">{getRefName(log.adminId)}</p>
                        <p className="text-xs text-caption">{getRefEmail(log.adminId)}</p>
                      </td>
                      <td className="px-4 py-3.5">
                        <p className="text-xs font-bold text-heading">{log.targetType}</p>
                        <p className="font-mono text-[11px] text-caption">{log.targetId}</p>
                      </td>
                      <td className="px-4 py-3.5 text-xs text-body">{log.reason || '—'}</td>
                      <td className="px-5 py-3.5 text-xs text-body">
                        {formatDateTime(log.createdAt)}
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
