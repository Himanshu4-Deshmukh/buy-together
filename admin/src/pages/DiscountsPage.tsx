import { useCallback, useEffect, useState } from 'react';
import type { FormEvent } from 'react';
import { Edit3, History, Plus, Power, RefreshCw, Save, Trash2 } from 'lucide-react';
import { api } from '../services/api';
import type {
  CementBrandPrice,
  ConstructionDiscount,
  ConstructionDiscountHistory,
  SteelBrandConfig,
  SteelConfig,
} from '../types/api';
import { formatCurrency, formatDate, formatDateTime, humanizeLabel } from '../utils/format';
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
  Select,
} from '../components/ui';

type TabKey = 'discounts' | 'history' | 'cement' | 'steel';

const MATERIAL_OPTIONS = ['cement', 'steel', 'sand', 'aggregate', 'bricks'] as const;

export function DiscountsPage() {
  const toast = useToast();
  const [tab, setTab] = useState<TabKey>('discounts');
  const [discounts, setDiscounts] = useState<ConstructionDiscount[]>([]);
  const [history, setHistory] = useState<ConstructionDiscountHistory[]>([]);
  const [cementPrices, setCementPrices] = useState<CementBrandPrice[]>([]);
  const [cementDraft, setCementDraft] = useState<Record<string, string>>({});
  const [steelBrands, setSteelBrands] = useState<SteelBrandConfig[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [savingBrand, setSavingBrand] = useState<string | null>(null);

  const [modalOpen, setModalOpen] = useState(false);
  const [editing, setEditing] = useState<ConstructionDiscount | null>(null);
  const [periodType, setPeriodType] = useState('DAILY');
  const [scopeType, setScopeType] = useState('ALL');
  const [categoryId, setCategoryId] = useState('cement');
  const [brandId, setBrandId] = useState('');
  const [discountType, setDiscountType] = useState('PERCENT');
  const [value, setValue] = useState('');
  const [isActive, setIsActive] = useState(true);
  const [savingDiscount, setSavingDiscount] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const [discountRows, historyRows, cementRows, steelCfg] = await Promise.all([
        api.get<ConstructionDiscount[]>('/admin/construction-orders/discounts'),
        api.get<ConstructionDiscountHistory[]>('/admin/construction-orders/discounts/history'),
        api.get<CementBrandPrice[]>('/construction-orders/cement-brand-prices'),
        api.get<SteelConfig>('/construction-orders/steel-config'),
      ]);
      setDiscounts(Array.isArray(discountRows) ? discountRows : []);
      setHistory(Array.isArray(historyRows) ? historyRows : []);
      const cList = Array.isArray(cementRows) ? cementRows : [];
      setCementPrices(cList);
      setCementDraft(
        Object.fromEntries(
          cList.map((row) => [row.brand, row.pricePerBag != null ? String(row.pricePerBag) : '']),
        ),
      );
      setSteelBrands(steelCfg?.brands ?? []);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load pricing & discounts');
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    void load();
  }, [load]);

  function openCreate() {
    setEditing(null);
    setPeriodType('DAILY');
    setScopeType('ALL');
    setCategoryId('cement');
    setBrandId('');
    setDiscountType('PERCENT');
    setValue('');
    setIsActive(true);
    setModalOpen(true);
  }

  function openEdit(row: ConstructionDiscount) {
    setEditing(row);
    setPeriodType(row.period.toUpperCase());
    setScopeType(row.scope.toUpperCase());
    setCategoryId(row.category_id || 'cement');
    setBrandId(row.brand_id || '');
    setDiscountType(row.type.toUpperCase());
    setValue(String(row.value));
    setIsActive(row.active);
    setModalOpen(true);
  }

  async function handleSaveDiscount(event: FormEvent) {
    event.preventDefault();
    const numeric = Number(value);
    if (!Number.isFinite(numeric) || numeric < 0.01) {
      toast.error('Enter a valid positive discount value.');
      return;
    }
    const payload: Record<string, unknown> = {
      periodType,
      scopeType,
      discountType,
      value: numeric,
      isActive,
    };
    if (scopeType === 'CATEGORY' || scopeType === 'BRAND') payload.categoryId = categoryId;
    if (scopeType === 'BRAND') payload.brandId = brandId.trim();

    setSavingDiscount(true);
    try {
      if (editing) {
        await api.patch(`/admin/construction-orders/discounts/${editing._id}`, payload);
        toast.success('Discount updated.');
      } else {
        await api.post('/admin/construction-orders/discounts', payload);
        toast.success('Discount created.');
      }
      setModalOpen(false);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to save discount');
    } finally {
      setSavingDiscount(false);
    }
  }

  async function handleToggle(row: ConstructionDiscount) {
    try {
      await api.patch(`/admin/construction-orders/discounts/${row._id}`, {
        isActive: !row.active,
      });
      toast.success(`Discount ${!row.active ? 'enabled' : 'disabled'}.`);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to toggle discount');
    }
  }

  async function handleDelete(row: ConstructionDiscount) {
    if (!window.confirm('Delete this discount rule?')) return;
    try {
      await api.delete(`/admin/construction-orders/discounts/${row._id}`);
      toast.success('Discount deleted.');
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to delete discount');
    }
  }

  async function saveCementBrand(brand: string) {
    const raw = (cementDraft[brand] || '').trim();
    const payload: Record<string, unknown> = { brand };
    if (raw) {
      const price = Number(raw);
      if (!Number.isFinite(price) || price <= 0) {
        toast.error('Enter a valid price per bag.');
        return;
      }
      payload.pricePerBag = price;
    }
    setSavingBrand(brand);
    try {
      await api.patch(
        `/admin/construction-orders/cement-brands/${encodeURIComponent(brand)}/price`,
        payload,
      );
      toast.success(`${brand} price updated.`);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to update cement price');
    } finally {
      setSavingBrand(null);
    }
  }

  async function saveSteelBrand(brand: SteelBrandConfig) {
    setSavingBrand(brand.name);
    try {
      await api.patch(
        `/admin/construction-orders/steel-brands/${encodeURIComponent(brand.name)}/config`,
        {
          minOrderTon: Number(brand.minOrderTon) || 1,
          sizes: brand.sizes.map((s) => ({
            mm: s.mm,
            ...(s.pricePerTon != null && s.pricePerTon > 0
              ? { pricePerTon: Number(s.pricePerTon) }
              : {}),
          })),
        },
      );
      toast.success(`${brand.name} configuration updated.`);
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to update steel config');
    } finally {
      setSavingBrand(null);
    }
  }

  function updateSteelMinOrder(brandName: string, minOrderTon: number) {
    setSteelBrands((prev) =>
      prev.map((b) => (b.name === brandName ? { ...b, minOrderTon } : b)),
    );
  }

  function updateSteelSizePrice(brandName: string, mm: number, valueStr: string) {
    setSteelBrands((prev) =>
      prev.map((b) =>
        b.name === brandName
          ? {
              ...b,
              sizes: b.sizes.map((s) =>
                s.mm === mm ? { ...s, pricePerTon: valueStr ? Number(valueStr) : null } : s,
              ),
            }
          : b,
      ),
    );
  }

  return (
    <div>
      <PageHeader
        title="Discounts & Material Pricing"
        subtitle="Configure promotional discount rules, cement bag prices, and steel TMT size rates."
        actions={
          <>
            <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
              <RefreshCw className="h-3.5 w-3.5" />
              Refresh
            </Button>
            {tab === 'discounts' ? (
              <Button size="sm" onClick={openCreate}>
                <Plus className="h-4 w-4" />
                New discount
              </Button>
            ) : null}
          </>
        }
      />

      <div className="mb-5 flex flex-wrap gap-1.5">
        {(
          [
            ['discounts', 'Promotional Discounts'],
            ['cement', 'Cement Prices'],
            ['steel', 'Steel Config'],
            ['history', 'Discount History'],
          ] as const
        ).map(([key, label]) => (
          <button
            key={key}
            type="button"
            onClick={() => setTab(key)}
            className={`cursor-pointer rounded-xl px-4 py-2 text-xs font-bold transition ${
              tab === key
                ? 'bg-emerald-brand text-ivory'
                : 'border border-stone bg-surface text-body hover:bg-sand'
            }`}
          >
            {label}
          </button>
        ))}
      </div>

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      {loading && discounts.length === 0 && cementPrices.length === 0 ? (
        <LoadingState label="Loading pricing & discounts…" />
      ) : tab === 'discounts' ? (
        <Card className="overflow-hidden">
          {discounts.length === 0 ? (
            <EmptyState
              title="No promotional discounts configured"
              description="Add daily, weekly, or monthly rules across all materials, categories, or specific brands."
              action={
                <Button size="sm" onClick={openCreate}>
                  <Plus className="h-4 w-4" />
                  Create discount
                </Button>
              }
            />
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full min-w-[780px] text-left text-sm">
                <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                  <tr>
                    <th className="px-5 py-3.5">Period</th>
                    <th className="px-4 py-3.5">Scope</th>
                    <th className="px-4 py-3.5">Value</th>
                    <th className="px-4 py-3.5">Window</th>
                    <th className="px-4 py-3.5">Status</th>
                    <th className="px-5 py-3.5 text-right">Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-stone">
                  {discounts.map((row) => (
                    <tr key={row._id} className="hover:bg-ivory/60">
                      <td className="px-5 py-3.5">
                        <Badge tone="gold">{humanizeLabel(row.period)}</Badge>
                      </td>
                      <td className="px-4 py-3.5">
                        <p className="font-semibold text-heading">{humanizeLabel(row.scope)}</p>
                        <p className="text-xs text-caption">
                          {[row.category_id && humanizeLabel(row.category_id), row.brand_id]
                            .filter(Boolean)
                            .join(' · ') || 'All materials'}
                        </p>
                      </td>
                      <td className="px-4 py-3.5 font-extrabold text-emerald-brand">
                        {row.type === 'percent' ? `${row.value}%` : formatCurrency(row.value)}
                      </td>
                      <td className="px-4 py-3.5 text-xs text-body">
                        {formatDate(row.start_at)} – {formatDate(row.end_at)}
                      </td>
                      <td className="px-4 py-3.5">
                        <Badge status={row.active ? 'ACTIVE' : 'SUSPENDED'}>
                          {row.active ? 'Active' : 'Off'}
                        </Badge>
                      </td>
                      <td className="px-5 py-3.5">
                        <div className="flex justify-end gap-1.5">
                          <Button size="sm" variant="secondary" onClick={() => openEdit(row)}>
                            <Edit3 className="h-3.5 w-3.5" />
                          </Button>
                          <Button
                            size="sm"
                            variant="secondary"
                            onClick={() => void handleToggle(row)}
                            title={row.active ? 'Turn off' : 'Turn on'}
                          >
                            <Power className="h-3.5 w-3.5" />
                          </Button>
                          <Button
                            size="sm"
                            variant="danger"
                            onClick={() => void handleDelete(row)}
                            title="Delete"
                          >
                            <Trash2 className="h-3.5 w-3.5" />
                          </Button>
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </Card>
      ) : tab === 'cement' ? (
        <Card className="p-5">
          <h2 className="mb-4 text-base font-extrabold text-heading">
            Cement Brand Prices (per bag)
          </h2>
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
            {cementPrices.map((row) => (
              <div key={row.brand} className="rounded-xl border border-stone bg-ivory p-4">
                <p className="text-sm font-extrabold text-heading">{row.brand}</p>
                <p className="mb-3 text-xs text-caption">
                  Current: {row.pricePerBag != null ? formatCurrency(row.pricePerBag) : 'Not set'}
                </p>
                <div className="flex gap-2">
                  <Input
                    type="number"
                    min="0.01"
                    step="0.01"
                    placeholder="Price / bag"
                    value={cementDraft[row.brand] ?? ''}
                    onChange={(e) =>
                      setCementDraft((prev) => ({ ...prev, [row.brand]: e.target.value }))
                    }
                  />
                  <Button
                    size="sm"
                    loading={savingBrand === row.brand}
                    onClick={() => void saveCementBrand(row.brand)}
                  >
                    <Save className="h-3.5 w-3.5" />
                  </Button>
                </div>
              </div>
            ))}
          </div>
        </Card>
      ) : tab === 'steel' ? (
        <div className="grid gap-4 lg:grid-cols-2">
          {steelBrands.map((brand) => (
            <Card key={brand.name} className="p-5">
              <div className="mb-4 flex items-center justify-between gap-3">
                <div>
                  <h3 className="text-base font-extrabold text-heading">{brand.name}</h3>
                  <p className="text-xs text-caption">Configure minimum order & price per ton</p>
                </div>
                <Button
                  size="sm"
                  loading={savingBrand === brand.name}
                  onClick={() => void saveSteelBrand(brand)}
                >
                  <Save className="h-3.5 w-3.5" />
                  Save
                </Button>
              </div>
              <div className="mb-4 max-w-[180px]">
                <Field label="Min Order (Ton)">
                  <Input
                    type="number"
                    min="0.5"
                    step="0.5"
                    value={brand.minOrderTon}
                    onChange={(e) => updateSteelMinOrder(brand.name, Number(e.target.value))}
                  />
                </Field>
              </div>
              <div className="grid grid-cols-2 gap-3 sm:grid-cols-4">
                {brand.sizes.map((size) => (
                  <Field key={size.mm} label={`${size.mm}mm (₹/t)`}>
                    <Input
                      type="number"
                      min="1"
                      step="1"
                      placeholder="—"
                      value={size.pricePerTon ?? ''}
                      onChange={(e) => updateSteelSizePrice(brand.name, size.mm, e.target.value)}
                    />
                  </Field>
                ))}
              </div>
            </Card>
          ))}
        </div>
      ) : (
        <Card className="overflow-hidden">
          <div className="flex items-center gap-2 border-b border-stone px-5 py-4">
            <History className="h-4 w-4 text-emerald-brand" />
            <h2 className="text-base font-extrabold text-heading">Discount Audit History</h2>
          </div>
          {history.length === 0 ? (
            <EmptyState title="No discount changes recorded yet" />
          ) : (
            <div className="overflow-x-auto">
              <table className="w-full min-w-[680px] text-left text-sm">
                <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                  <tr>
                    <th className="px-5 py-3">Action</th>
                    <th className="px-4 py-3">Discount ID</th>
                    <th className="px-4 py-3">Actor</th>
                    <th className="px-5 py-3">Timestamp (IST)</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-stone">
                  {history.map((item) => (
                    <tr key={item._id} className="hover:bg-ivory/60">
                      <td className="px-5 py-3">
                        <Badge status={item.action}>{humanizeLabel(item.action)}</Badge>
                      </td>
                      <td className="px-4 py-3 font-mono text-xs text-body">
                        {item.discount_id}
                      </td>
                      <td className="px-4 py-3 font-mono text-xs text-body">{item.actor}</td>
                      <td className="px-5 py-3 text-xs text-body">{formatDateTime(item.at)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </Card>
      )}

      <Modal
        open={modalOpen}
        title={editing ? 'Edit discount rule' : 'Create discount rule'}
        onClose={() => setModalOpen(false)}
        maxWidth="max-w-lg"
      >
        <form onSubmit={(e) => void handleSaveDiscount(e)} className="space-y-4">
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="Period">
              <Select value={periodType} onChange={(e) => setPeriodType(e.target.value)}>
                <option value="DAILY">Daily</option>
                <option value="WEEKLY">Weekly</option>
                <option value="MONTHLY">Monthly</option>
              </Select>
            </Field>
            <Field label="Scope">
              <Select value={scopeType} onChange={(e) => setScopeType(e.target.value)}>
                <option value="ALL">All materials</option>
                <option value="CATEGORY">Category</option>
                <option value="BRAND">Brand</option>
              </Select>
            </Field>
            {scopeType !== 'ALL' ? (
              <Field label="Material Category">
                <Select value={categoryId} onChange={(e) => setCategoryId(e.target.value)}>
                  {MATERIAL_OPTIONS.map((m) => (
                    <option key={m} value={m}>
                      {humanizeLabel(m)}
                    </option>
                  ))}
                </Select>
              </Field>
            ) : null}
            {scopeType === 'BRAND' ? (
              <Field label="Brand Name" required>
                <Input
                  required
                  value={brandId}
                  onChange={(e) => setBrandId(e.target.value)}
                  placeholder="e.g. UltraTech"
                />
              </Field>
            ) : null}
            <Field label="Discount Type">
              <Select value={discountType} onChange={(e) => setDiscountType(e.target.value)}>
                <option value="PERCENT">Percentage (%)</option>
                <option value="FLAT">Flat (INR)</option>
              </Select>
            </Field>
            <Field label={discountType === 'PERCENT' ? 'Value (%)' : 'Value (INR)'} required>
              <Input
                type="number"
                required
                min="0.01"
                step="0.01"
                value={value}
                onChange={(e) => setValue(e.target.value)}
              />
            </Field>
          </div>
          <label className="flex cursor-pointer items-center gap-2 text-sm font-semibold text-heading">
            <input
              type="checkbox"
              checked={isActive}
              onChange={(e) => setIsActive(e.target.checked)}
              className="h-4 w-4 accent-emerald-brand"
            />
            Active immediately
          </label>
          <div className="flex justify-end gap-2 pt-2">
            <Button variant="secondary" onClick={() => setModalOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" loading={savingDiscount}>
              {editing ? 'Save changes' : 'Create discount'}
            </Button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
