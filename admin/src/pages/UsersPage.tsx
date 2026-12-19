import { useCallback, useEffect, useState } from 'react';
import { RefreshCw, Search, ShieldAlert, UserCheck } from 'lucide-react';
import { api } from '../services/api';
import type { AdminUser, PaginatedResponse, Role, UserStatus } from '../types/api';
import { formatDate, humanizeLabel } from '../utils/format';
import { useToast } from '../context/ToastContext';
import { useAuth } from '../context/AuthContext';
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
  Select,
} from '../components/ui';

export function UsersPage() {
  const { user: currentAdmin } = useAuth();
  const toast = useToast();
  const [data, setData] = useState<PaginatedResponse<AdminUser> | null>(null);
  const [page, setPage] = useState(1);
  const [q, setQ] = useState('');
  const [searchTerm, setSearchTerm] = useState('');
  const [role, setRole] = useState<'' | Role>('');
  const [status, setStatus] = useState<'' | UserStatus>('');
  const [loading, setLoading] = useState(true);
  const [updatingId, setUpdatingId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.get<PaginatedResponse<AdminUser>>('/admin/users', {
        page,
        limit: 20,
        q: searchTerm || undefined,
        role: role || undefined,
        status: status || undefined,
      });
      setData(res);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load users');
    } finally {
      setLoading(false);
    }
  }, [page, searchTerm, role, status]);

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

  async function toggleStatus(target: AdminUser) {
    const nextStatus: UserStatus = target.status === 'ACTIVE' ? 'SUSPENDED' : 'ACTIVE';
    const actionLabel = nextStatus === 'SUSPENDED' ? 'suspend' : 'reactivate';
    if (!window.confirm(`Are you sure you want to ${actionLabel} ${target.fullName}?`)) return;
    setUpdatingId(target._id);
    try {
      await api.patch(`/admin/users/${target._id}/status`, { status: nextStatus });
      toast.success(`${target.fullName} is now ${nextStatus.toLowerCase()}.`);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to update user status');
    } finally {
      setUpdatingId(null);
    }
  }

  return (
    <div>
      <PageHeader
        title="Users"
        subtitle="Search accounts, filter by role or status, and moderate customer access."
        actions={
          <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
            <RefreshCw className="h-3.5 w-3.5" />
            Refresh
          </Button>
        }
      />

      <Card className="mb-5 p-4">
        <div className="grid gap-3 md:grid-cols-[1fr_180px_180px]">
          <div className="relative">
            <Search className="pointer-events-none absolute top-1/2 left-3.5 h-4 w-4 -translate-y-1/2 text-caption" />
            <Input
              placeholder="Search by name or email…"
              value={q}
              onChange={(e) => setQ(e.target.value)}
              className="pl-10"
            />
          </div>
          <Select
            value={role}
            onChange={(e) => {
              setPage(1);
              setRole(e.target.value as '' | Role);
            }}
          >
            <option value="">All roles</option>
            <option value="CUSTOMER">Customer</option>
            <option value="ADMIN">Admin</option>
            <option value="SUPER_ADMIN">Super Admin</option>
          </Select>
          <Select
            value={status}
            onChange={(e) => {
              setPage(1);
              setStatus(e.target.value as '' | UserStatus);
            }}
          >
            <option value="">All statuses</option>
            <option value="ACTIVE">Active</option>
            <option value="SUSPENDED">Suspended</option>
          </Select>
        </div>
      </Card>

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      <Card className="overflow-hidden">
        {loading && !data ? (
          <LoadingState label="Loading users…" />
        ) : !data || data.items.length === 0 ? (
          <EmptyState
            title="No users match your filters"
            description="Try clearing the search query or adjusting the role/status filter."
          />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[740px] text-left text-sm">
                <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                  <tr>
                    <th className="px-5 py-3.5">User</th>
                    <th className="px-4 py-3.5">Phone</th>
                    <th className="px-4 py-3.5">Roles</th>
                    <th className="px-4 py-3.5">Status</th>
                    <th className="px-4 py-3.5">Joined</th>
                    <th className="px-5 py-3.5 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-stone">
                  {data.items.map((item) => {
                    const isAdminTarget = item.roles.some((r) => r === 'ADMIN' || r === 'SUPER_ADMIN');
                    const isSelf = currentAdmin?.id === item._id;
                    return (
                      <tr key={item._id} className="transition hover:bg-ivory/60">
                        <td className="px-5 py-3.5">
                          <p className="font-bold text-heading">{item.fullName}</p>
                          <p className="text-xs text-body">{item.email}</p>
                        </td>
                        <td className="px-4 py-3.5 text-body">{item.phone || '—'}</td>
                        <td className="px-4 py-3.5">
                          <div className="flex flex-wrap gap-1">
                            {item.roles.map((r) => (
                              <Badge key={r} status={r}>
                                {humanizeLabel(r)}
                              </Badge>
                            ))}
                          </div>
                        </td>
                        <td className="px-4 py-3.5">
                          <Badge status={item.status}>{humanizeLabel(item.status)}</Badge>
                        </td>
                        <td className="px-4 py-3.5 text-xs text-body">
                          {formatDate(item.createdAt)}
                        </td>
                        <td className="px-5 py-3.5 text-right">
                          {isAdminTarget || isSelf ? (
                            <span className="text-xs font-medium text-caption">
                              {isSelf ? 'Current account' : 'Protected'}
                            </span>
                          ) : (
                            <Button
                              size="sm"
                              variant={item.status === 'ACTIVE' ? 'danger' : 'secondary'}
                              loading={updatingId === item._id}
                              onClick={() => void toggleStatus(item)}
                            >
                              {item.status === 'ACTIVE' ? (
                                <>
                                  <ShieldAlert className="h-3.5 w-3.5" />
                                  Suspend
                                </>
                              ) : (
                                <>
                                  <UserCheck className="h-3.5 w-3.5" />
                                  Activate
                                </>
                              )}
                            </Button>
                          )}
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
