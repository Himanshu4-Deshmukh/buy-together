import { useState } from 'react';
import type { FormEvent } from 'react';
import { Eye, EyeOff, ShieldCheck } from 'lucide-react';
import { useAuth } from '../context/AuthContext';
import { Button, Field, Input } from '../components/ui';

export function LoginPage() {
  const { login } = useAuth();
  const [email, setEmail] = useState('');
  const [password, setPassword] = useState('');
  const [showPassword, setShowPassword] = useState(false);
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function handleSubmit(event: FormEvent) {
    event.preventDefault();
    setError(null);
    setSubmitting(true);
    try {
      await login(email.trim(), password);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Unable to sign in');
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <div className="grid min-h-screen lg:grid-cols-2">
      <div className="hidden flex-col justify-between bg-emerald-brand p-12 text-on-dark lg:flex">
        <div className="flex items-center gap-3">
          <div className="flex h-11 w-11 items-center justify-center rounded-xl bg-gold text-dark shadow-soft">
            <ShieldCheck className="h-6 w-6" />
          </div>
          <div>
            <p className="text-xl font-extrabold tracking-tight text-ivory">BuyTogether</p>
            <p className="text-xs font-semibold tracking-widest text-gold-pale uppercase">
              Admin Console
            </p>
          </div>
        </div>

        <div className="max-w-md space-y-5">
          <h1 className="text-4xl leading-tight font-extrabold text-ivory">
            Operate group deals, bookings, and pricing in one calm workspace.
          </h1>
          <p className="text-base leading-relaxed text-on-dark/75">
            Monitor open slots, finalize property site visits and discounts, verify token
            receipts, manage construction material pricing, and review seller approvals with
            full auditability.
          </p>
          <div className="grid grid-cols-3 gap-3 pt-2">
            {[
              ['Slots', 'Live lifecycle'],
              ['Bookings', 'Fulfillment & reveal'],
              ['Audit Log', 'Tracked actions'],
            ].map(([title, sub]) => (
              <div key={title} className="rounded-xl border border-white/10 bg-emerald-dark/50 p-3.5">
                <p className="text-sm font-bold text-gold">{title}</p>
                <p className="mt-0.5 text-xs text-on-dark/70">{sub}</p>
              </div>
            ))}
          </div>
        </div>

        <p className="text-xs text-gold-pale/60">
          Restricted to ADMIN and SUPER_ADMIN accounts.
        </p>
      </div>

      <div className="flex items-center justify-center bg-ivory p-6 sm:p-10">
        <div className="w-full max-w-md rounded-2xl border border-stone bg-surface p-8 shadow-raised">
          <div className="mb-6 flex items-center gap-3 lg:hidden">
            <div className="flex h-10 w-10 items-center justify-center rounded-xl bg-emerald-brand text-gold">
              <ShieldCheck className="h-5 w-5" />
            </div>
            <div>
              <p className="text-lg font-extrabold text-emerald-brand">BuyTogether Admin</p>
              <p className="text-xs text-caption">Sign in to continue</p>
            </div>
          </div>

          <h2 className="text-2xl font-extrabold text-heading">Sign in</h2>
          <p className="mt-1 text-sm text-body">
            Use your administrator credentials to access the console.
          </p>

          {error ? (
            <div className="mt-5 rounded-xl border border-danger/25 bg-danger-soft px-3.5 py-2.5 text-sm font-medium text-danger">
              {error}
            </div>
          ) : null}

          <form onSubmit={(e) => void handleSubmit(e)} className="mt-6 space-y-4">
            <Field label="Email address" required>
              <Input
                type="email"
                autoComplete="email"
                required
                placeholder="admin@buytogether.com"
                value={email}
                onChange={(e) => setEmail(e.target.value)}
              />
            </Field>

            <Field label="Password" required>
              <div className="relative">
                <Input
                  type={showPassword ? 'text' : 'password'}
                  autoComplete="current-password"
                  required
                  placeholder="Enter your password"
                  value={password}
                  onChange={(e) => setPassword(e.target.value)}
                  className="pr-10"
                />
                <button
                  type="button"
                  onClick={() => setShowPassword((prev) => !prev)}
                  className="absolute top-1/2 right-3 -translate-y-1/2 text-caption hover:text-heading"
                  aria-label={showPassword ? 'Hide password' : 'Show password'}
                >
                  {showPassword ? <EyeOff className="h-4 w-4" /> : <Eye className="h-4 w-4" />}
                </button>
              </div>
            </Field>

            <Button type="submit" loading={submitting} className="mt-2 w-full">
              Sign in to Admin Console
            </Button>
          </form>
        </div>
      </div>
    </div>
  );
}
