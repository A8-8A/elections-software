import { useState, type FormEvent } from 'react'
import { AnimatePresence } from 'framer-motion'
import { AlertTriangle, CalendarClock, History, Package, PackageCheck, Pencil, Plus, Trash2, Undo2 } from 'lucide-react'
import { toast } from 'sonner'
import { Badge, Button, Card, EmptyState, Field, Input, Select, Spinner } from '../../components/ui'
import { Drawer } from '../../components/Drawer'
import { api, ApiError, errorMessage } from '../../lib/api'
import { fmtDateTime, fmtMoney, toLocalInput } from '../../lib/format'
import { useApi } from '../../lib/useApi'
import {
  CONDITIONS, OWNERSHIP, labelOf, type AllocationView, type Condition, type EquipmentView, type OwnershipType,
  type PromoterView, type SponsorView, type Totals,
} from '../../lib/types'
import { PageHeader } from './AdminLayout'

const money = (t: Totals) => [t.USD > 0 && fmtMoney(t.USD, 'USD'), t.LBP > 0 && fmtMoney(t.LBP, 'LBP')].filter(Boolean).join(' + ') || '—'

export default function Equipment() {
  const { data, reload } = useApi<EquipmentView[]>('/api/admin/equipment')
  const [editing, setEditing] = useState<EquipmentView | 'new' | null>(null)
  const [booking, setBooking] = useState<EquipmentView | null>(null)
  const [history, setHistory] = useState<EquipmentView | null>(null)

  async function remove(e: EquipmentView) {
    if (!confirm(`Delete ${e.name}?`)) return
    try {
      await api(`/api/admin/equipment/${e.id}`, { method: 'DELETE' })
      toast.success('Item deleted')
      void reload()
    } catch (err) {
      toast.error(errorMessage(err))
    }
  }

  const out = data?.filter((e) => e.status !== 'AVAILABLE').length ?? 0
  const overdue = data?.filter((e) => e.status === 'OVERDUE').length ?? 0

  return (
    <>
      <PageHeader
        title="Equipment"
        subtitle="What the campaign owns, borrows or rents, and which promoter is responsible for it when. Bookings of the same item can't overlap."
        actions={<Button size="sm" icon={<Plus className="size-4" />} onClick={() => setEditing('new')}>Add item</Button>}
      />

      {data && data.length > 0 && (
        <div className="flex flex-wrap gap-2 mb-4 text-sm">
          <Badge>{data.length} item{data.length === 1 ? '' : 's'}</Badge>
          <Badge tone="info">{out} checked out</Badge>
          {overdue > 0 && <Badge tone="bad"><AlertTriangle className="size-3" />{overdue} overdue</Badge>}
        </div>
      )}

      {!data ? (
        <Card className="py-16 grid place-items-center"><Spinner /></Card>
      ) : data.length === 0 ? (
        <Card><EmptyState icon={<Package className="size-5" />} title="No equipment yet" text="Add speakers, tents, banners… then check them out to the promoter responsible." /></Card>
      ) : (
        <div className="grid md:grid-cols-2 2xl:grid-cols-3 gap-4">
          {data.map((e) => (
            <Card key={e.id} className="p-5 flex flex-col">
              <div className="flex items-start justify-between gap-3">
                <div className="min-w-0">
                  <p className="font-semibold truncate">{e.name}</p>
                  <p className="text-xs text-ink-3">{e.category} · {labelOf(OWNERSHIP, e.ownershipType)}{e.lentByName ? ` by ${e.lentByName}` : ''}</p>
                </div>
                {e.status === 'AVAILABLE' ? <Badge tone="good">Available</Badge>
                  : e.status === 'OVERDUE' ? <Badge tone="bad">Overdue</Badge> : <Badge tone="info">Checked out</Badge>}
              </div>

              <div className="mt-4 space-y-2 text-sm flex-1">
                {e.current && (
                  <p className="flex gap-2"><PackageCheck className="size-4 text-ink-3 shrink-0 mt-0.5" />
                    <span>With <b>{e.current.promoterName}</b>, return by {fmtDateTime(e.current.expectedReturnAt)}</span></p>
                )}
                {e.next && (
                  <p className="flex gap-2 text-ink-2"><CalendarClock className="size-4 text-ink-3 shrink-0 mt-0.5" />
                    <span>Next: {e.next.promoterName} from {fmtDateTime(e.next.checkoutAt)}</span></p>
                )}
                <dl className="grid grid-cols-2 gap-2 text-xs pt-1">
                  <div><dt className="text-ink-3">Condition</dt><dd className={e.condition === 'DAMAGED' ? 'text-red-700' : ''}>{labelOf(CONDITIONS, e.condition)}</dd></div>
                  <div><dt className="text-ink-3">Bookings</dt><dd>{e.bookings}</dd></div>
                  <div><dt className="text-ink-3">Sponsored</dt><dd>{money(e.funded)}</dd></div>
                  <div><dt className="text-ink-3">Spent on it</dt><dd>{money(e.spent)}</dd></div>
                </dl>
              </div>

              <div className="flex flex-wrap gap-1 mt-4 pt-4 border-t border-line">
                <Button size="sm" disabled={e.condition === 'DAMAGED'} icon={<CalendarClock className="size-4" />} onClick={() => setBooking(e)}>Check out</Button>
                <Button size="sm" variant="ghost" icon={<History className="size-4" />} onClick={() => setHistory(e)}>History</Button>
                <span className="flex-1" />
                <Button size="sm" variant="ghost" aria-label="Edit" icon={<Pencil className="size-4" />} onClick={() => setEditing(e)} />
                <Button size="sm" variant="ghost" aria-label="Delete" icon={<Trash2 className="size-4" />} onClick={() => void remove(e)} />
              </div>
            </Card>
          ))}
        </div>
      )}

      <AnimatePresence>
        {editing && <ItemForm item={editing === 'new' ? null : editing} onClose={() => setEditing(null)} onSaved={() => { setEditing(null); void reload() }} />}
        {booking && <BookingForm item={booking} onClose={() => setBooking(null)} onSaved={() => { setBooking(null); void reload() }} />}
        {history && <HistoryDrawer item={history} onClose={() => setHistory(null)} onChanged={() => void reload()} />}
      </AnimatePresence>
    </>
  )
}

function ItemForm({ item, onClose, onSaved }: { item: EquipmentView | null; onClose: () => void; onSaved: () => void }) {
  const { data: sponsors } = useApi<SponsorView[]>('/api/admin/sponsors')
  const [f, setF] = useState({
    name: item?.name ?? '', category: item?.category ?? '', condition: (item?.condition ?? 'GOOD') as Condition,
    ownershipType: (item?.ownershipType ?? 'OWNED') as OwnershipType, lentBySponsorId: String(item?.lentBySponsorId ?? ''),
  })
  const [errors, setErrors] = useState<Record<string, string>>({})
  const [saving, setSaving] = useState(false)

  async function save(e: FormEvent) {
    e.preventDefault()
    const errs: Record<string, string> = {}
    if (!f.name.trim()) errs.name = 'Name is required'
    if (!f.category.trim()) errs.category = 'Category is required'
    setErrors(errs)
    if (Object.keys(errs).length) return
    setSaving(true)
    try {
      await api(item ? `/api/admin/equipment/${item.id}` : '/api/admin/equipment', {
        method: item ? 'PUT' : 'POST',
        body: { ...f, lentBySponsorId: f.ownershipType === 'BORROWED' && f.lentBySponsorId ? Number(f.lentBySponsorId) : null },
      })
      toast.success(item ? 'Item updated' : 'Item added')
      onSaved()
    } catch (err) {
      if (err instanceof ApiError && err.fields) setErrors(err.fields)
      toast.error(errorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  return (
    <Drawer title={item ? `Edit ${item.name}` : 'New item'} onClose={onClose}>
      <form onSubmit={save} className="space-y-4" noValidate>
        <Field label="Name" htmlFor="e-name" error={errors.name}>
          <Input id="e-name" value={f.name} maxLength={120} onChange={(e) => setF({ ...f, name: e.target.value })} placeholder="e.g. Portable speaker" />
        </Field>
        <Field label="Category" htmlFor="e-cat" error={errors.category}>
          <Input id="e-cat" value={f.category} maxLength={60} onChange={(e) => setF({ ...f, category: e.target.value })} placeholder="e.g. Audio, Booth, Banner" />
        </Field>
        <div className="grid grid-cols-2 gap-3">
          <Field label="Condition" htmlFor="e-cond">
            <Select id="e-cond" value={f.condition} onChange={(e) => setF({ ...f, condition: e.target.value as Condition })}>
              {CONDITIONS.map((c) => <option key={c.value} value={c.value}>{c.label}</option>)}
            </Select>
          </Field>
          <Field label="Ownership" htmlFor="e-own">
            <Select id="e-own" value={f.ownershipType} onChange={(e) => setF({ ...f, ownershipType: e.target.value as OwnershipType })}>
              {OWNERSHIP.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
            </Select>
          </Field>
        </div>
        {f.ownershipType === 'BORROWED' && (
          <Field label="Lent by sponsor (optional)" htmlFor="e-lender">
            <Select id="e-lender" value={f.lentBySponsorId} onChange={(e) => setF({ ...f, lentBySponsorId: e.target.value })}>
              <option value="">Not a sponsor</option>
              {sponsors?.map((s) => <option key={s.id} value={s.id}>{s.firstName} {s.lastName}</option>)}
            </Select>
          </Field>
        )}
        <Button type="submit" loading={saving} className="w-full">{item ? 'Save changes' : 'Add item'}</Button>
      </form>
    </Drawer>
  )
}

function BookingForm({ item, onClose, onSaved }: { item: EquipmentView; onClose: () => void; onSaved: () => void }) {
  const { data: promoters } = useApi<PromoterView[]>('/api/admin/promoters?status=APPROVED')
  const now = new Date()
  const [f, setF] = useState({
    promoterId: '', checkoutAt: toLocalInput(now), expectedReturnAt: toLocalInput(new Date(now.getTime() + 24 * 3600 * 1000)),
  })
  const [error, setError] = useState<string | null>(null)
  const [saving, setSaving] = useState(false)

  async function save(e: FormEvent) {
    e.preventDefault()
    if (!f.promoterId) return setError('Choose the responsible promoter')
    if (new Date(f.expectedReturnAt) <= new Date(f.checkoutAt)) return setError('The expected return must be after the checkout')
    setError(null)
    setSaving(true)
    try {
      await api('/api/admin/allocations', {
        method: 'POST',
        body: {
          equipmentId: item.id, promoterId: Number(f.promoterId),
          checkoutAt: new Date(f.checkoutAt).toISOString(), expectedReturnAt: new Date(f.expectedReturnAt).toISOString(),
        },
      })
      toast.success(`${item.name} checked out`)
      onSaved()
    } catch (err) {
      setError(errorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  return (
    <Drawer title={`Check out ${item.name}`} subtitle="The promoter is responsible for the item until it is returned." onClose={onClose}>
      <form onSubmit={save} className="space-y-4" noValidate>
        <Field label="Responsible promoter" htmlFor="b-promoter">
          <Select id="b-promoter" value={f.promoterId} onChange={(e) => setF({ ...f, promoterId: e.target.value })}>
            <option value="">Choose…</option>
            {promoters?.map((p) => <option key={p.id} value={p.id}>{p.firstName} {p.lastName}</option>)}
          </Select>
        </Field>
        <Field label="Checkout" htmlFor="b-from">
          <Input id="b-from" type="datetime-local" value={f.checkoutAt} onChange={(e) => setF({ ...f, checkoutAt: e.target.value })} />
        </Field>
        <Field label="Expected return" htmlFor="b-to">
          <Input id="b-to" type="datetime-local" value={f.expectedReturnAt} onChange={(e) => setF({ ...f, expectedReturnAt: e.target.value })} />
        </Field>
        {error && <p className="text-sm text-red-700 rounded-xl border border-bad/25 bg-bad/10 p-3">{error}</p>}
        <Button type="submit" loading={saving} className="w-full">Check out</Button>
      </form>
    </Drawer>
  )
}

function HistoryDrawer({ item, onClose, onChanged }: { item: EquipmentView; onClose: () => void; onChanged: () => void }) {
  const { data, reload } = useApi<AllocationView[]>(`/api/admin/allocations?equipmentId=${item.id}`)
  const [busy, setBusy] = useState<number | null>(null)

  async function act(a: AllocationView, kind: 'return' | 'cancel') {
    if (kind === 'cancel' && !confirm('Cancel this booking?')) return
    setBusy(a.id)
    try {
      if (kind === 'return') await api(`/api/admin/allocations/${a.id}/return`, { method: 'POST' })
      else await api(`/api/admin/allocations/${a.id}`, { method: 'DELETE' })
      toast.success(kind === 'return' ? 'Marked as returned' : 'Booking cancelled')
      void reload()
      onChanged()
    } catch (e) {
      toast.error(errorMessage(e))
    } finally {
      setBusy(null)
    }
  }

  const now = new Date()
  return (
    <Drawer title={item.name} subtitle="Who was responsible for it, and when" onClose={onClose}>
      {!data ? (
        <div className="py-10 grid place-items-center"><Spinner /></div>
      ) : data.length === 0 ? (
        <p className="text-sm text-ink-3">Never checked out.</p>
      ) : (
        <ul className="space-y-3">
          {data.map((a) => {
            const future = new Date(a.checkoutAt) > now
            return (
              <li key={a.id} className="rounded-xl border border-line p-3 text-sm">
                <div className="flex items-center justify-between gap-2">
                  <p className="font-medium">{a.promoterName}</p>
                  {a.returnedAt ? <Badge>Returned</Badge> : a.overdue ? <Badge tone="bad">Overdue</Badge> : future ? <Badge tone="info">Booked</Badge> : <Badge tone="good">Out now</Badge>}
                </div>
                <p className="text-xs text-ink-3 mt-1">{a.promoterPhone}</p>
                <p className="text-xs text-ink-2 mt-1">
                  {fmtDateTime(a.checkoutAt)} → {a.returnedAt ? `returned ${fmtDateTime(a.returnedAt)}` : `due ${fmtDateTime(a.expectedReturnAt)}`}
                </p>
                {!a.returnedAt && (
                  <div className="mt-2">
                    {future
                      ? <Button size="sm" variant="danger" loading={busy === a.id} icon={<Trash2 className="size-4" />} onClick={() => void act(a, 'cancel')}>Cancel booking</Button>
                      : <Button size="sm" variant="success" loading={busy === a.id} icon={<Undo2 className="size-4" />} onClick={() => void act(a, 'return')}>Mark returned</Button>}
                  </div>
                )}
              </li>
            )
          })}
        </ul>
      )}
    </Drawer>
  )
}
