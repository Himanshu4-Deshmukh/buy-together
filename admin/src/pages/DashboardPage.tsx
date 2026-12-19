import { useCallback, useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import {
  ArrowRight,
  Building2,
  Clock3,
  Layers,
  ReceiptText,
  RefreshCw,
  ScrollText,
  Users,
} from 'lucide-react';
import { api } from '../services/api';
import type { AuditLog, DashboardStats, PaginatedResponse, Slot } from '../types/api';
import { formatDateTime, formatNumber, getRefName, humanizeLabel } from '../utils/format';
import {
  Badge,
  Button,
  Card,
  ErrorBanner,
  LoadingState,
  PageHeader,
  StatCard,
} from '../components/ui';

export function DashboardPage() {
  const [stats, setStats] = useState<DashboardStats | null>(null);
  const [recentSlots, setRecentSlots] = useState<Slot[]>([]);
  const [recentLogs, setRecentLogs] = useState<AuditLog[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [dashboard, slotsRes, logsRes] = await Promise.all([
        api.get<DashboardStats>('/admin/dashboard'),
        api.get<PaginatedResponse<Slot>>('/admin/slots', { page: 1, limit: 6 }),
        api.get<PaginatedResponse<AuditLog>>('/admin/audit-logs', { page: 1, limit: 6 }),
      ]);
      setStats(dashboard);
      setRecentSlots(slotsRes.items);
      setRecentLogs(logsRes.items);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load dashboard');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load();
  }, [load]);

  const fulfillment = stats?.bookingsByFulfillmentStatus;
  const totalFulfillment = fulfillment
    ? fulfillment.PENDING + fulfillment.CONFIRMED + fulfillment.DELIVERED + fulfillment.CANCELLED
    : 0;

  return (
    <div>
      <PageHeader
        title="Dashboard"
        subtitle="Live snapshot of BuyTogether users, slots, bookings, and recent admin activity."
        actions={
          <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
            <RefreshCw className="h-3.5 w-3.5" />
            Refresh
          </Button>
        }
      />

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      {loading && !stats ? (
        <LoadingState label="Loading dashboard metrics…" />
      ) : stats ? (
        <div className="space-y-6">
          <div className="grid gap-4 sm:grid-cols-2 xl:grid-cols-3">
            <StatCard
              label="Total Users"
              value={formatNumber(stats.users)}
              hint="Registered customer & admin accounts"
              icon={<Users className="h-5 w-5" />}
              tone="emerald"
            />
            <StatCard
              label="Open Slots"
              value={formatNumber(stats.openSlots)}
              hint={`${formatNumber(stats.slots)} total slots created`}
              icon={<Layers className="h-5 w-5" />}
              tone="gold"
            />
            <StatCard
              label="Awaiting Reveal"
              value={formatNumber(stats.closedSlotsAwaitingReveal)}
              hint="Closed slots pending discount reveal"
              icon={<Clock3 className="h-5 w-5" />}
              tone="warning"
            />
            <StatCard
              label="Total Bookings"
              value={formatNumber(stats.bookings)}
              hint="Generated across closed slots"
              icon={<ReceiptText className="h-5 w-5" />}
              tone="success"
            />
            <StatCard
              label="Properties"
              value={formatNumber(stats.properties)}
              hint="Flats and plots listed in catalog"
              icon={<Building2 className="h-5 w-5" />}
              tone="emerald"
            />
            <Card className="flex flex-col justify-between bg-emerald-brand p-5 text-on-dark">
              <div>
                <p className="text-xs font-semibold tracking-wide text-gold uppercase">
                  Quick actions
                </p>
                <p className="mt-1.5 text-sm text-on-dark/80">
                  Jump straight into pending workflows.
                </p>
              </div>
              <div className="mt-4 flex flex-wrap gap-2">
                <Link
                  to="/slots?status=CLOSED"
                  className="inline-flex items-center gap-1 rounded-lg bg-gold px-3 py-1.5 text-xs font-bold text-dark transition hover:bg-gold-deep"
                >
                  Review closed slots
                  <ArrowRight className="h-3 w-3" />
                </Link>
                <Link
                  to="/sellers"
                  className="inline-flex items-center gap-1 rounded-lg border border-white/20 px-3 py-1.5 text-xs font-bold text-ivory transition hover:bg-white/10"
                >
                  Seller approvals
                </Link>
              </div>
            </Card>
          </div>

          <Card className="p-6">
            <div className="mb-4 flex items-center justify-between gap-2">
              <div>
                <h2 className="text-base font-extrabold text-heading">
                  Bookings by Fulfillment Status
                </h2>
                <p className="text-xs text-body">
                  Distribution across core fulfillment stages
                </p>
              </div>
              <Link
                to="/bookings"
                className="inline-flex items-center gap-1 text-xs font-bold text-emerald-brand hover:underline"
              >
                View all bookings
                <ArrowRight className="h-3.5 w-3.5" />
              </Link>
            </div>
            <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
              {(
                [
                  ['PENDING', fulfillment?.PENDING ?? 0, 'bg-warning'],
                  ['CONFIRMED', fulfillment?.CONFIRMED ?? 0, 'bg-emerald-brand'],
                  ['DELIVERED', fulfillment?.DELIVERED ?? 0, 'bg-success'],
                  ['CANCELLED', fulfillment?.CANCELLED ?? 0, 'bg-danger'],
                ] as const
              ).map(([status, count, barColor]) => {
                const pct = totalFulfillment > 0 ? Math.round((count / totalFulfillment) * 100) : 0;
                return (
                  <div key={status} className="rounded-xl border border-stone bg-ivory p-4">
                    <div className="flex items-center justify-between">
                      <Badge status={status}>{humanizeLabel(status)}</Badge>
                      <span className="text-xs font-bold text-caption">{pct}%</span>
                    </div>
                    <p className="mt-3 text-2xl font-extrabold text-heading">
                      {formatNumber(count)}
                    </p>
                    <div className="mt-2.5 h-2 w-full overflow-hidden rounded-full bg-stone">
                      <div
                        className={`h-full rounded-full transition-all ${barColor}`}
                        style={{ width: `${pct}%` }}
                      />
                    </div>
                  </div>
                );
              })}
            </div>
          </Card>

          <div className="grid gap-6 xl:grid-cols-2">
            <Card className="overflow-hidden">
              <div className="flex items-center justify-between border-b border-stone px-5 py-4">
                <h2 className="text-base font-extrabold text-heading">Recent Slots</h2>
                <Link
                  to="/slots"
                  className="inline-flex items-center gap-1 text-xs font-bold text-emerald-brand hover:underline"
                >
                  All slots <ArrowRight className="h-3.5 w-3.5" />
                </Link>
              </div>
              {recentSlots.length === 0 ? (
                <p className="px-5 py-10 text-center text-sm text-caption">No slots yet.</p>
              ) : (
                <div className="divide-y divide-stone">
                  {recentSlots.map((slot) => (
                    <Link
                      key={slot._id}
                      to={`/slots/${slot._id}`}
                      className="flex items-center justify-between gap-4 px-5 py-3.5 transition hover:bg-ivory"
                    >
                      <div className="min-w-0">
                        <p className="truncate text-sm font-bold text-heading">
                          {slot.productName}
                        </p>
                        <p className="truncate text-xs text-body">
                          {getRefName(slot.categoryId, slot.categoryName || 'Slot')} · {slot.city} ·{' '}
                          {slot.participantCount} joined
                        </p>
                      </div>
                      <Badge status={slot.status}>{humanizeLabel(slot.status)}</Badge>
                    </Link>
                  ))}
                </div>
              )}
            </Card>

            <Card className="overflow-hidden">
              <div className="flex items-center justify-between border-b border-stone px-5 py-4">
                <div className="flex items-center gap-2">
                  <ScrollText className="h-4 w-4 text-emerald-brand" />
                  <h2 className="text-base font-extrabold text-heading">Recent Audit Logs</h2>
                </div>
                <Link
                  to="/audit-logs"
                  className="inline-flex items-center gap-1 text-xs font-bold text-emerald-brand hover:underline"
                >
                  Full log <ArrowRight className="h-3.5 w-3.5" />
                </Link>
              </div>
              {recentLogs.length === 0 ? (
                <p className="px-5 py-10 text-center text-sm text-caption">
                  No audit events recorded yet.
                </p>
              ) : (
                <div className="divide-y divide-stone">
                  {recentLogs.map((log) => (
                    <div key={log._id} className="px-5 py-3.5">
                      <div className="flex items-center justify-between gap-2">
                        <span className="text-xs font-extrabold text-emerald-brand">
                          {humanizeLabel(log.action)}
                        </span>
                        <span className="text-[11px] text-caption">
                          {formatDateTime(log.createdAt)}
                        </span>
                      </div>
                      <p className="mt-0.5 text-xs text-body">
                        {getRefName(log.adminId, 'Admin')} · {log.targetType}
                        {log.reason ? ` — ${log.reason}` : ''}
                      </p>
                    </div>
                  ))}
                </div>
              )}
            </Card>
          </div>
        </div>
      ) : null}
    </div>
  );
}
