import { useCallback, useEffect, useState } from 'react';
import type { FormEvent } from 'react';
import { Plus, Power, RefreshCw } from 'lucide-react';
import { api } from '../services/api';
import type { Category, CategoryKind, PaginatedResponse } from '../types/api';
import { humanizeLabel } from '../utils/format';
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
  PaginationBar,
  Select,
  Textarea,
} from '../components/ui';

export function CategoriesPage() {
  const toast = useToast();
  const [data, setData] = useState<PaginatedResponse<Category> | null>(null);
  const [page, setPage] = useState(1);
  const [loading, setLoading] = useState(true);
  const [togglingId, setTogglingId] = useState<string | null>(null);
  const [error, setError] = useState<string | null>(null);

  const [createOpen, setCreateOpen] = useState(false);
  const [name, setName] = useState('');
  const [description, setDescription] = useState('');
  const [kind, setKind] = useState<CategoryKind>('SLOT');
  const [sortOrder, setSortOrder] = useState('0');
  const [creating, setCreating] = useState(false);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.get<PaginatedResponse<Category>>('/admin/categories', {
        page,
        limit: 20,
      });
      setData(res);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load categories');
    } finally {
      setLoading(false);
    }
  }, [page]);

  useEffect(() => {
    void load();
  }, [load]);

  async function handleCreate(event: FormEvent) {
    event.preventDefault();
    setCreating(true);
    try {
      await api.post('/admin/categories', {
        name: name.trim(),
        description: description.trim() || undefined,
        kind,
        sortOrder: Number(sortOrder) || 0,
      });
      toast.success(`Category "${name.trim()}" created.`);
      setCreateOpen(false);
      setName('');
      setDescription('');
      setKind('SLOT');
      setSortOrder('0');
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to create category');
    } finally {
      setCreating(false);
    }
  }

  async function toggleActive(category: Category) {
    setTogglingId(category._id);
    try {
      await api.patch(`/categories/${category._id}`, { isActive: !category.isActive });
      toast.success(
        `${category.name} is now ${!category.isActive ? 'active' : 'inactive'}.`,
      );
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to update category');
    } finally {
      setTogglingId(null);
    }
  }

  return (
    <div>
      <PageHeader
        title="Categories"
        subtitle="Create marketplace categories and control which ones are visible to customers."
        actions={
          <>
            <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
              <RefreshCw className="h-3.5 w-3.5" />
              Refresh
            </Button>
            <Button size="sm" onClick={() => setCreateOpen(true)}>
              <Plus className="h-4 w-4" />
              New category
            </Button>
          </>
        }
      />

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      <Card className="overflow-hidden">
        {loading && !data ? (
          <LoadingState label="Loading categories…" />
        ) : !data || data.items.length === 0 ? (
          <EmptyState
            title="No categories yet"
            description="Add a category so customers can start buying slots."
            action={
              <Button size="sm" onClick={() => setCreateOpen(true)}>
                <Plus className="h-4 w-4" />
                Create category
              </Button>
            }
          />
        ) : (
          <>
            <div className="overflow-x-auto">
              <table className="w-full min-w-[700px] text-left text-sm">
                <thead className="border-b border-stone bg-ivory text-[11px] font-bold tracking-wider text-caption uppercase">
                  <tr>
                    <th className="px-5 py-3.5">Category</th>
                    <th className="px-4 py-3.5">Slug</th>
                    <th className="px-4 py-3.5">Kind</th>
                    <th className="px-4 py-3.5">Order</th>
                    <th className="px-4 py-3.5">Status</th>
                    <th className="px-5 py-3.5 text-right">Action</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-stone">
                  {data.items.map((cat) => (
                    <tr key={cat._id} className="transition hover:bg-ivory/60">
                      <td className="px-5 py-3.5">
                        <p className="font-bold text-heading">{cat.name}</p>
                        {cat.description ? (
                          <p className="max-w-md truncate text-xs text-body">{cat.description}</p>
                        ) : null}
                      </td>
                      <td className="px-4 py-3.5 font-mono text-xs text-body">{cat.slug}</td>
                      <td className="px-4 py-3.5">
                        <Badge tone={cat.kind === 'SLOT' ? 'emerald' : 'gold'}>
                          {humanizeLabel(cat.kind)}
                        </Badge>
                      </td>
                      <td className="px-4 py-3.5 text-body">{cat.sortOrder}</td>
                      <td className="px-4 py-3.5">
                        <Badge status={cat.isActive ? 'ACTIVE' : 'SUSPENDED'}>
                          {cat.isActive ? 'Active' : 'Inactive'}
                        </Badge>
                      </td>
                      <td className="px-5 py-3.5 text-right">
                        <Button
                          size="sm"
                          variant={cat.isActive ? 'secondary' : 'primary'}
                          loading={togglingId === cat._id}
                          onClick={() => void toggleActive(cat)}
                        >
                          <Power className="h-3.5 w-3.5" />
                          {cat.isActive ? 'Disable' : 'Enable'}
                        </Button>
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

      <Modal
        open={createOpen}
        title="New category"
        subtitle="Slugs are generated automatically from the category name."
        onClose={() => setCreateOpen(false)}
        maxWidth="max-w-lg"
      >
        <form onSubmit={(e) => void handleCreate(e)} className="space-y-4">
          <Field label="Name" required>
            <Input
              required
              minLength={2}
              maxLength={60}
              value={name}
              onChange={(e) => setName(e.target.value)}
              placeholder="e.g. Solar Panels"
            />
          </Field>
          <Field label="Description">
            <Textarea
              rows={2}
              maxLength={200}
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              placeholder="Short summary shown to customers…"
            />
          </Field>
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="Kind">
              <Select value={kind} onChange={(e) => setKind(e.target.value as CategoryKind)}>
                <option value="SLOT">Slot (Group Buying)</option>
                <option value="LISTING">Listing</option>
              </Select>
            </Field>
            <Field label="Sort Order">
              <Input
                type="number"
                min={0}
                max={100000}
                value={sortOrder}
                onChange={(e) => setSortOrder(e.target.value)}
              />
            </Field>
          </div>
          <div className="flex justify-end gap-2 pt-2">
            <Button variant="secondary" onClick={() => setCreateOpen(false)}>
              Cancel
            </Button>
            <Button type="submit" loading={creating}>
              Create category
            </Button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
