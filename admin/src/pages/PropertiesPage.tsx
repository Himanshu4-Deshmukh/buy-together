import { useCallback, useEffect, useState } from 'react';
import type { ChangeEvent, FormEvent } from 'react';
import {
  Building2,
  Edit3,
  ImagePlus,
  Plus,
  RefreshCw,
  Search,
  Star,
  Trash2,
} from 'lucide-react';
import { api } from '../services/api';
import type {
  PaginatedResponse,
  Property,
  PropertyStatus,
  PropertyType,
} from '../types/api';
import { formatNumber, humanizeLabel } from '../utils/format';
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

interface PropertyFormState {
  type: PropertyType;
  title: string;
  locality: string;
  city: string;
  areaSqFt: string;
  bedrooms: string;
  description: string;
  reraNumber: string;
  contactPhone: string;
  isFeatured: boolean;
  isSample: boolean;
  status: PropertyStatus;
}

const EMPTY_FORM: PropertyFormState = {
  type: 'FLAT',
  title: '',
  locality: '',
  city: '',
  areaSqFt: '',
  bedrooms: '2',
  description: '',
  reraNumber: '',
  contactPhone: '',
  isFeatured: false,
  isSample: false,
  status: 'DRAFT',
};

export function PropertiesPage() {
  const toast = useToast();
  const [data, setData] = useState<PaginatedResponse<Property> | null>(null);
  const [page, setPage] = useState(1);
  const [q, setQ] = useState('');
  const [searchTerm, setSearchTerm] = useState('');
  const [statusFilter, setStatusFilter] = useState<'' | PropertyStatus>('');
  const [typeFilter, setTypeFilter] = useState<'' | PropertyType>('');
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const [modalOpen, setModalOpen] = useState(false);
  const [editing, setEditing] = useState<Property | null>(null);
  const [form, setForm] = useState<PropertyFormState>(EMPTY_FORM);
  const [saving, setSaving] = useState(false);
  const [uploading, setUploading] = useState(false);
  const [deletingId, setDeletingId] = useState<string | null>(null);

  const load = useCallback(async () => {
    setLoading(true);
    setError(null);
    try {
      const res = await api.get<PaginatedResponse<Property>>('/admin/properties', {
        page,
        limit: 20,
        q: searchTerm || undefined,
        status: statusFilter || undefined,
        type: typeFilter || undefined,
      });
      setData(res);
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Failed to load properties');
    } finally {
      setLoading(false);
    }
  }, [page, searchTerm, statusFilter, typeFilter]);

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

  function openCreate() {
    setEditing(null);
    setForm(EMPTY_FORM);
    setModalOpen(true);
  }

  function openEdit(property: Property) {
    setEditing(property);
    setForm({
      type: property.type,
      title: property.title,
      locality: property.locality,
      city: property.city,
      areaSqFt: String(property.areaSqFt),
      bedrooms: property.bedrooms != null ? String(property.bedrooms) : '',
      description: property.description,
      reraNumber: property.reraNumber || '',
      contactPhone: property.contactPhone || '',
      isFeatured: property.isFeatured,
      isSample: property.isSample,
      status: property.status,
    });
    setModalOpen(true);
  }

  async function handleSave(event: FormEvent) {
    event.preventDefault();
    const payload: Record<string, unknown> = {
      type: form.type,
      title: form.title.trim(),
      locality: form.locality.trim(),
      city: form.city.trim(),
      areaSqFt: Number(form.areaSqFt),
      description: form.description.trim(),
      isFeatured: form.isFeatured,
      isSample: form.isSample,
      status: form.status,
    };
    if (form.type === 'FLAT' && form.bedrooms) {
      payload.bedrooms = Number(form.bedrooms);
    }
    if (form.reraNumber.trim()) payload.reraNumber = form.reraNumber.trim();
    if (form.contactPhone.trim()) payload.contactPhone = form.contactPhone.trim();

    setSaving(true);
    try {
      if (editing) {
        const updated = await api.patch<Property>(`/admin/properties/${editing._id}`, payload);
        setEditing(updated);
        toast.success('Property updated.');
      } else {
        const created = await api.post<Property>('/admin/properties', payload);
        setEditing(created);
        toast.success('Property created. You can now upload up to 5 images.');
      }
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to save property');
    } finally {
      setSaving(false);
    }
  }

  async function handleDelete(property: Property) {
    if (!window.confirm(`Delete "${property.title}" permanently?`)) return;
    setDeletingId(property._id);
    try {
      await api.delete(`/admin/properties/${property._id}`);
      toast.success('Property deleted.');
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to delete property');
    } finally {
      setDeletingId(null);
    }
  }

  async function handleImageUpload(event: ChangeEvent<HTMLInputElement>) {
    const file = event.target.files?.[0];
    event.target.value = '';
    if (!file || !editing) return;
    const formData = new FormData();
    formData.append('file', file);
    setUploading(true);
    try {
      const updated = await api.upload<Property>(`/admin/properties/${editing._id}/images`, formData);
      setEditing(updated);
      toast.success('Image uploaded.');
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to upload image');
    } finally {
      setUploading(false);
    }
  }

  async function handleRemoveImage(imageUrl: string, index: number) {
    if (!editing) return;
    const publicId = editing.publicIds?.[index] || imageUrl;
    try {
      const updated = await api.delete<Property>(`/admin/properties/${editing._id}/images`, {
        imageUrl,
        publicId,
      });
      setEditing(updated);
      toast.success('Image removed.');
      await load();
    } catch (err) {
      toast.error(err instanceof Error ? err.message : 'Failed to remove image');
    }
  }

  return (
    <div>
      <PageHeader
        title="Properties"
        subtitle="Manage flat and plot listings, publishing status, featured flags, and Cloudinary photos."
        actions={
          <>
            <Button variant="secondary" size="sm" onClick={() => void load()} loading={loading}>
              <RefreshCw className="h-3.5 w-3.5" />
              Refresh
            </Button>
            <Button size="sm" onClick={openCreate}>
              <Plus className="h-4 w-4" />
              Add property
            </Button>
          </>
        }
      />

      <Card className="mb-5 p-4">
        <div className="grid gap-3 md:grid-cols-[1fr_180px_180px]">
          <div className="relative">
            <Search className="pointer-events-none absolute top-1/2 left-3.5 h-4 w-4 -translate-y-1/2 text-caption" />
            <Input
              placeholder="Search title or locality…"
              value={q}
              onChange={(e) => setQ(e.target.value)}
              className="pl-10"
            />
          </div>
          <Select
            value={typeFilter}
            onChange={(e) => {
              setPage(1);
              setTypeFilter(e.target.value as '' | PropertyType);
            }}
          >
            <option value="">All types</option>
            <option value="FLAT">Flat</option>
            <option value="PLOT">Plot</option>
          </Select>
          <Select
            value={statusFilter}
            onChange={(e) => {
              setPage(1);
              setStatusFilter(e.target.value as '' | PropertyStatus);
            }}
          >
            <option value="">All statuses</option>
            <option value="DRAFT">Draft</option>
            <option value="PUBLISHED">Published</option>
            <option value="SOLD">Sold</option>
          </Select>
        </div>
      </Card>

      {error ? <ErrorBanner message={error} onRetry={() => void load()} /> : null}

      <Card className="overflow-hidden">
        {loading && !data ? (
          <LoadingState label="Loading properties…" />
        ) : !data || data.items.length === 0 ? (
          <EmptyState
            title="No properties listed"
            description="Create your first flat or plot listing to display it in the app."
            action={
              <Button size="sm" onClick={openCreate}>
                <Plus className="h-4 w-4" />
                Add property
              </Button>
            }
          />
        ) : (
          <>
            <div className="grid gap-4 p-5 md:grid-cols-2 xl:grid-cols-3">
              {data.items.map((property) => (
                <div
                  key={property._id}
                  className="flex flex-col overflow-hidden rounded-2xl border border-stone bg-surface transition hover:shadow-soft"
                >
                  <div className="relative h-44 bg-sand">
                    {property.images?.[0] ? (
                      <img
                        src={property.images[0]}
                        alt={property.title}
                        className="h-full w-full object-cover"
                      />
                    ) : (
                      <div className="flex h-full w-full items-center justify-center text-caption">
                        <Building2 className="h-10 w-10" />
                      </div>
                    )}
                    <div className="absolute top-3 left-3 flex gap-1.5">
                      <Badge status={property.status}>{humanizeLabel(property.status)}</Badge>
                      <Badge tone="neutral">{humanizeLabel(property.type)}</Badge>
                    </div>
                    {property.isFeatured ? (
                      <span className="absolute top-3 right-3 inline-flex items-center gap-1 rounded-full bg-gold px-2.5 py-0.5 text-[11px] font-bold text-dark">
                        <Star className="h-3 w-3" />
                        Featured
                      </span>
                    ) : null}
                  </div>
                  <div className="flex flex-1 flex-col p-4">
                    <h3 className="text-base font-extrabold text-heading">{property.title}</h3>
                    <p className="text-xs text-body">
                      {property.locality}, {property.city}
                    </p>
                    <p className="mt-2 text-xs font-semibold text-emerald-brand">
                      {formatNumber(property.areaSqFt)} sq.ft
                      {property.type === 'FLAT' && property.bedrooms
                        ? ` · ${property.bedrooms} BHK`
                        : ''}
                      {property.reraNumber ? ` · RERA: ${property.reraNumber}` : ''}
                    </p>
                    <p className="mt-2 line-clamp-2 text-xs text-caption">{property.description}</p>
                    <div className="mt-auto flex items-center justify-end gap-2 pt-4">
                      <Button size="sm" variant="secondary" onClick={() => openEdit(property)}>
                        <Edit3 className="h-3.5 w-3.5" />
                        Edit
                      </Button>
                      <Button
                        size="sm"
                        variant="danger"
                        loading={deletingId === property._id}
                        onClick={() => void handleDelete(property)}
                      >
                        <Trash2 className="h-3.5 w-3.5" />
                      </Button>
                    </div>
                  </div>
                </div>
              ))}
            </div>
            <PaginationBar pagination={data.pagination} onPageChange={setPage} />
          </>
        )}
      </Card>

      <Modal
        open={modalOpen}
        title={editing ? 'Edit property' : 'Create property'}
        subtitle="Flats support bedroom count; plots exclude bedrooms."
        onClose={() => setModalOpen(false)}
        maxWidth="max-w-2xl"
      >
        <form onSubmit={(e) => void handleSave(e)} className="space-y-4">
          <div className="grid gap-4 sm:grid-cols-2">
            <Field label="Title" required>
              <Input
                required
                minLength={3}
                maxLength={80}
                value={form.title}
                onChange={(e) => setForm({ ...form, title: e.target.value })}
              />
            </Field>
            <Field label="Property Type" required>
              <Select
                value={form.type}
                onChange={(e) => setForm({ ...form, type: e.target.value as PropertyType })}
              >
                <option value="FLAT">Flat</option>
                <option value="PLOT">Plot</option>
              </Select>
            </Field>
            <Field label="Locality" required>
              <Input
                required
                minLength={2}
                maxLength={80}
                value={form.locality}
                onChange={(e) => setForm({ ...form, locality: e.target.value })}
              />
            </Field>
            <Field label="City" required>
              <Input
                required
                minLength={2}
                maxLength={60}
                value={form.city}
                onChange={(e) => setForm({ ...form, city: e.target.value })}
              />
            </Field>
            <Field label="Area (sq.ft)" required>
              <Input
                type="number"
                required
                min={1}
                value={form.areaSqFt}
                onChange={(e) => setForm({ ...form, areaSqFt: e.target.value })}
              />
            </Field>
            {form.type === 'FLAT' ? (
              <Field label="Bedrooms (BHK)">
                <Input
                  type="number"
                  min={1}
                  max={20}
                  value={form.bedrooms}
                  onChange={(e) => setForm({ ...form, bedrooms: e.target.value })}
                />
              </Field>
            ) : (
              <Field label="Status">
                <Select
                  value={form.status}
                  onChange={(e) => setForm({ ...form, status: e.target.value as PropertyStatus })}
                >
                  <option value="DRAFT">Draft</option>
                  <option value="PUBLISHED">Published</option>
                  <option value="SOLD">Sold</option>
                </Select>
              </Field>
            )}
            {form.type === 'FLAT' ? (
              <Field label="Status">
                <Select
                  value={form.status}
                  onChange={(e) => setForm({ ...form, status: e.target.value as PropertyStatus })}
                >
                  <option value="DRAFT">Draft</option>
                  <option value="PUBLISHED">Published</option>
                  <option value="SOLD">Sold</option>
                </Select>
              </Field>
            ) : null}
            <Field label="RERA Number">
              <Input
                maxLength={40}
                value={form.reraNumber}
                onChange={(e) => setForm({ ...form, reraNumber: e.target.value })}
              />
            </Field>
            <Field label="Contact Phone" hint="10–15 digits, optional leading +">
              <Input
                value={form.contactPhone}
                onChange={(e) => setForm({ ...form, contactPhone: e.target.value })}
                placeholder="+919876543210"
              />
            </Field>
          </div>

          <Field label="Description" required hint="10 to 1500 characters">
            <Textarea
              rows={3}
              required
              minLength={10}
              maxLength={1500}
              value={form.description}
              onChange={(e) => setForm({ ...form, description: e.target.value })}
            />
          </Field>

          <div className="flex flex-wrap gap-5">
            <label className="flex cursor-pointer items-center gap-2 text-sm font-semibold text-heading">
              <input
                type="checkbox"
                checked={form.isFeatured}
                onChange={(e) => setForm({ ...form, isFeatured: e.target.checked })}
                className="h-4 w-4 accent-emerald-brand"
              />
              Featured listing
            </label>
            <label className="flex cursor-pointer items-center gap-2 text-sm font-semibold text-heading">
              <input
                type="checkbox"
                checked={form.isSample}
                onChange={(e) => setForm({ ...form, isSample: e.target.checked })}
                className="h-4 w-4 accent-emerald-brand"
              />
              Sample listing
            </label>
          </div>

          {editing ? (
            <div className="rounded-xl border border-stone bg-ivory p-4">
              <div className="mb-3 flex items-center justify-between gap-2">
                <p className="text-xs font-bold tracking-wide text-body uppercase">
                  Images ({editing.images.length} / 5)
                </p>
                {editing.images.length < 5 ? (
                  <label className="inline-flex cursor-pointer items-center gap-1.5 rounded-lg border border-gold-hairline bg-surface px-3 py-1.5 text-xs font-bold text-emerald-brand transition hover:bg-gold-soft">
                    <ImagePlus className="h-3.5 w-3.5" />
                    {uploading ? 'Uploading…' : 'Upload photo'}
                    <input
                      type="file"
                      accept="image/*"
                      className="hidden"
                      disabled={uploading}
                      onChange={(e) => void handleImageUpload(e)}
                    />
                  </label>
                ) : null}
              </div>
              {editing.images.length === 0 ? (
                <p className="text-xs text-caption">No photos uploaded yet.</p>
              ) : (
                <div className="grid grid-cols-3 gap-2 sm:grid-cols-5">
                  {editing.images.map((url, idx) => (
                    <div key={url} className="group relative aspect-square overflow-hidden rounded-lg border border-stone">
                      <img src={url} alt="" className="h-full w-full object-cover" />
                      <button
                        type="button"
                        onClick={() => void handleRemoveImage(url, idx)}
                        className="absolute top-1 right-1 rounded-md bg-dark/70 p-1 text-white opacity-0 transition group-hover:opacity-100"
                        aria-label="Remove image"
                      >
                        <Trash2 className="h-3 w-3" />
                      </button>
                    </div>
                  ))}
                </div>
              )}
            </div>
          ) : null}

          <div className="flex justify-end gap-2 pt-2">
            <Button variant="secondary" onClick={() => setModalOpen(false)}>
              Close
            </Button>
            <Button type="submit" loading={saving}>
              {editing ? 'Save changes' : 'Create property'}
            </Button>
          </div>
        </form>
      </Modal>
    </div>
  );
}
