import { useState } from 'react';
import { NavLink, Outlet, useLocation } from 'react-router-dom';
import {
  Building2,
  CreditCard,
  FolderKanban,
  HardHat,
  Layers,
  LayoutDashboard,
  LogOut,
  Menu,
  PackageCheck,
  ReceiptText,
  ScrollText,
  ShieldCheck,
  Store,
  Tag,
  Users,
  X,
} from 'lucide-react';
import type { LucideIcon } from 'lucide-react';
import { useAuth } from '../context/AuthContext';

interface NavGroup {
  label: string;
  items: Array<{ to: string; label: string; icon: LucideIcon; end?: boolean }>;
}

const NAV_GROUPS: NavGroup[] = [
  {
    label: 'Overview',
    items: [{ to: '/', label: 'Dashboard', icon: LayoutDashboard, end: true }],
  },
  {
    label: 'Operations',
    items: [
      { to: '/slots', label: 'Slots', icon: Layers },
      { to: '/bookings', label: 'Bookings', icon: ReceiptText },
      { to: '/token-payments', label: 'Token Payments', icon: CreditCard },
      { to: '/users', label: 'Users', icon: Users },
    ],
  },
  {
    label: 'Catalog & Listings',
    items: [
      { to: '/categories', label: 'Categories', icon: FolderKanban },
      { to: '/properties', label: 'Properties', icon: Building2 },
    ],
  },
  {
    label: 'Construction',
    items: [
      { to: '/construction-orders', label: 'Material Orders', icon: HardHat },
      { to: '/discounts', label: 'Discounts & Pricing', icon: Tag },
    ],
  },
  {
    label: 'Marketplace & Audit',
    items: [
      { to: '/sellers', label: 'Sellers', icon: Store },
      { to: '/products', label: 'Products', icon: PackageCheck },
      { to: '/audit-logs', label: 'Audit Logs', icon: ScrollText },
    ],
  },
];

function SidebarContent({ onNavigate }: { onNavigate?: () => void }) {
  const { user, logout } = useAuth();
  return (
    <div className="flex h-full flex-col bg-emerald-brand text-on-dark">
      <div className="flex items-center gap-3 border-b border-white/10 px-5 py-5">
        <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-gold text-dark shadow-soft">
          <ShieldCheck className="h-5 w-5" />
        </div>
        <div className="min-w-0">
          <p className="truncate text-base font-extrabold tracking-tight text-ivory">
            BuyTogether
          </p>
          <p className="text-[11px] font-semibold tracking-wider text-gold-pale uppercase">
            Admin Console
          </p>
        </div>
      </div>

      <nav className="flex-1 overflow-y-auto px-3 py-4">
        {NAV_GROUPS.map((group) => (
          <div key={group.label} className="mb-5 last:mb-0">
            <p className="mb-1.5 px-3 text-[10px] font-bold tracking-widest text-gold-pale/60 uppercase">
              {group.label}
            </p>
            <div className="space-y-0.5">
              {group.items.map((item) => {
                const Icon = item.icon;
                return (
                  <NavLink
                    key={item.to}
                    to={item.to}
                    end={item.end}
                    onClick={onNavigate}
                    className={({ isActive }) =>
                      `flex items-center gap-3 rounded-xl px-3 py-2.5 text-sm font-semibold transition ${
                        isActive
                          ? 'bg-gold text-dark shadow-soft'
                          : 'text-on-dark/80 hover:bg-emerald-light/70 hover:text-ivory'
                      }`
                    }
                  >
                    <Icon className="h-4 w-4 shrink-0" />
                    <span className="truncate">{item.label}</span>
                  </NavLink>
                );
              })}
            </div>
          </div>
        ))}
      </nav>

      <div className="border-t border-white/10 p-4">
        <div className="mb-3 rounded-xl bg-emerald-dark/60 px-3 py-2.5">
          <p className="truncate text-sm font-bold text-ivory">{user?.fullName}</p>
          <p className="truncate text-xs text-gold-pale/75">{user?.email}</p>
          <div className="mt-1.5 flex flex-wrap gap-1">
            {user?.roles.map((role) => (
              <span
                key={role}
                className="rounded-md bg-gold/20 px-1.5 py-0.5 text-[10px] font-bold text-gold"
              >
                {role}
              </span>
            ))}
          </div>
        </div>
        <button
          type="button"
          onClick={() => void logout()}
          className="flex w-full cursor-pointer items-center justify-center gap-2 rounded-xl border border-white/15 bg-white/5 px-3 py-2 text-xs font-bold text-ivory transition hover:bg-white/15"
        >
          <LogOut className="h-3.5 w-3.5" />
          Sign out
        </button>
      </div>
    </div>
  );
}

export function Layout() {
  const [mobileOpen, setMobileOpen] = useState(false);
  const location = useLocation();

  const currentTitle =
    NAV_GROUPS.flatMap((g) => g.items).find((item) =>
      item.end ? location.pathname === item.to : location.pathname.startsWith(item.to),
    )?.label ?? 'Admin';

  return (
    <div className="flex min-h-screen bg-ivory">
      <aside className="sticky top-0 hidden h-screen w-64 shrink-0 lg:block">
        <SidebarContent />
      </aside>

      {mobileOpen ? (
        <div className="fixed inset-0 z-50 flex lg:hidden">
          <div
            className="fixed inset-0 bg-dark/55"
            onClick={() => setMobileOpen(false)}
            aria-hidden="true"
          />
          <aside className="relative z-10 h-full w-68 max-w-[85vw]">
            <button
              type="button"
              onClick={() => setMobileOpen(false)}
              className="absolute top-4 right-3 rounded-lg p-1.5 text-ivory/80 hover:bg-white/10"
              aria-label="Close navigation"
            >
              <X className="h-5 w-5" />
            </button>
            <SidebarContent onNavigate={() => setMobileOpen(false)} />
          </aside>
        </div>
      ) : null}

      <div className="flex min-w-0 flex-1 flex-col">
        <header className="sticky top-0 z-30 flex h-14 items-center justify-between border-b border-stone bg-surface/90 px-4 backdrop-blur lg:px-8">
          <div className="flex items-center gap-3">
            <button
              type="button"
              onClick={() => setMobileOpen(true)}
              className="rounded-lg p-2 text-heading hover:bg-sand lg:hidden"
              aria-label="Open navigation"
            >
              <Menu className="h-5 w-5" />
            </button>
            <span className="text-sm font-bold text-emerald-brand">{currentTitle}</span>
          </div>
          <span className="hidden rounded-full border border-gold-hairline bg-gold-soft px-3 py-1 text-[11px] font-bold text-emerald-brand sm:inline-flex">
            IST Timezone · BuyTogether API
          </span>
        </header>

        <main className="mx-auto w-full max-w-[1380px] flex-1 px-4 py-6 lg:px-8">
          <Outlet />
        </main>
      </div>
    </div>
  );
}
