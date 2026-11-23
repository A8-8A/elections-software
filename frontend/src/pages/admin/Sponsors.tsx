import { useState, type FormEvent } from 'react'
import { AnimatePresence } from 'framer-motion'
import { HandCoins, Pencil, Plus, Trash2, UserPlus } from 'lucide-react'
import { toast } from 'sonner'
import { Badge, Button, Card, EmptyState, Field, Input, Select, Spinner, Textarea } from '../../components/ui'
import { Drawer } from '../../components/Drawer'
import { api, ApiError, errorMessage } from '../../lib/api'
import { fmtDate, fmtMoney, todayInput } from '../../lib/format'
import { useApi } from '../../lib/useApi'
import { CURRENCIES, type Currency, type EquipmentView, type SponsorView, type SponsorshipView } from '../../lib/types'
import { PageHeader } from './AdminLayout'

export default function Sponsors() {
  const { data: sponsors, reload: reloadSponsors } = useApi<SponsorView[]>('/api/admin/sponsors')
  const { data: gifts, reload: reloadGifts } = useApi<SponsorshipView[]>('/api/admin/sponsorships')
  const [editing, setEditing] = useState<SponsorView | 'new' | null>(null)
  const [recording, setRecording] = useState<number | 'any' | null>(null)

  const totals = CURRENCIES.map((c) => ({ c, sum: (gifts ?? []).filter((g) => g.currency === c).reduce((a, g) => a + Number(g.amount), 0) }))
  const reload = () => { void reloadSponsors(); void reloadGifts() }

  async function removeSponsor(s: SponsorView) {
    if (!confirm(`Delete sponsor ${s.firstName} ${s.lastName}?`)) return
    try {
      await api(`/api/admin/sponsors/${s.id}`, { method: 'DELETE' })
      toast.success('Sponsor deleted')
      reload()
    } catch (e) {
      toast.error(errorMessage(e))
    }
  }

  async function removeGift(g: SponsorshipView) {
    if (!confirm(`Delete the ${fmtMoney(g.amount, g.currency)} sponsorship from ${g.sponsorName}?`)) return
    try {
      await api(`/api/admin/sponsorships/${g.id}`, { method: 'DELETE' })
      toast.success('Sponsorship deleted')
      reload()
    } catch (e) {
      toast.error(errorMessage(e))
    }
  }

  return (
    <>
      <PageHeader
        title="Sponsors"
        subtitle="Individuals who finance the campaign's equipment. Money is recorded in USD or LBP and never converted."
        actions={<>
          <Button variant="secondary" size="sm" icon={<UserPlus className="size-4" />} onClick={() => setEditing('new')}>Add sponsor</Button>
          <Button size="sm" icon={<HandCoins className="size-4" />} disabled={!sponsors?.length} onClick={() => setRecording('any')}>Record sponsorship</Button>
        </>}
      />

      <div className="grid grid-cols-2 gap-3 sm:gap-4 mb-4">
        {totals.map(({ c, sum }) => (
          <Card key={c} className="p-4 sm:p-5">
            <p className="text-xs uppercase tracking-wide text-ink-3">Received in {c}</p>
            <p className="text-2xl sm:text-3xl font-semibold tabular-nums mt-1">{fmtMoney(sum, c)}</p>
          </Card>
        ))}
      </div>

      <Card className="overflow-hidden mb-6">
        {!sponsors ? (
          <div className="py-16 grid place-items-center"><Spinner /></div>
        ) : sponsors.length === 0 ? (
          <EmptyState icon={<HandCoins className="size-5" />} title="No sponsors yet" text="Add the people who support the campaign, then record what they give." />
        ) : (
          <div className="overflow-x-auto scrollbar-thin">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-[11px] uppercase tracking-wide text-ink-3 border-b border-line">
                  <th className="px-4 py-3 font-medium">Sponsor</th>
                  <th className="px-4 py-3 font-medium hidden md:table-cell">Contact</th>
                  <th className="px-4 py-3 font-medium text-right">USD</th>
                  <th className="px-4 py-3 font-medium text-right">LBP</th>
                  <th className="px-4 py-3 font-medium hidden sm:table-cell">Equipment lent</th>
                  <th className="px-4 py-3" />
                </tr>
              </thead>
              <tbody className="divide-y divide-line/70">
                {sponsors.map((s) => (
                  <tr key={s.id} className="hover:bg-surface-2/60">
                    <td className="px-4 py-3">
                      <p className="font-medium">{s.firstName} {s.lastName}</p>
                      <p className="text-xs text-ink-3">{s.sponsorships} sponsorship{s.sponsorships === 1 ? '' : 's'}</p>
                    </td>
                    <td className="px-4 py-3 text-ink-2 text-xs hidden md:table-cell">
                      {s.phone && <p>{s.phone}</p>}{s.email && <p>{s.email}</p>}
                    </td>
                    <td className="px-4 py-3 text-right tabular-nums">{fmtMoney(s.given.USD, 'USD')}</td>
                    <td className="px-4 py-3 text-right tabular-nums">{fmtMoney(s.given.LBP, 'LBP')}</td>
                    <td className="px-4 py-3 text-ink-2 hidden sm:table-cell">{s.itemsLent || '—'}</td>
                    <td className="px-4 py-3">
                      <div className="flex justify-end gap-1">
                        <Button size="sm" variant="ghost" icon={<Plus className="size-4" />} onClick={() => setRecording(s.id)}>Money</Button>
                        <Button size="sm" variant="ghost" aria-label="Edit" icon={<Pencil className="size-4" />} onClick={() => setEditing(s)} />
                        <Button size="sm" variant="ghost" aria-label="Delete" icon={<Trash2 className="size-4" />} onClick={() => void removeSponsor(s)} />
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      <h2 className="font-semibold mb-3">Sponsorships</h2>
      <Card className="overflow-hidden">
        {!gifts ? (
          <div className="py-16 grid place-items-center"><Spinner /></div>
        ) : gifts.length === 0 ? (
          <EmptyState icon={<HandCoins className="size-5" />} title="No money recorded yet" />
        ) : (
          <div className="overflow-x-auto scrollbar-thin">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-[11px] uppercase tracking-wide text-ink-3 border-b border-line">
                  <th className="px-4 py-3 font-medium">Received</th>
                  <th className="px-4 py-3 font-medium">Sponsor</th>
                  <th className="px-4 py-3 font-medium text-right">Amount</th>
                  <th className="px-4 py-3 font-medium hidden md:table-cell">Finances</th>
                  <th className="px-4 py-3 font-medium hidden lg:table-cell">Recorded by</th>
                  <th className="px-4 py-3" />
                </tr>
              </thead>
              <tbody className="divide-y divide-line/70">
                {gifts.map((g) => (
                  <tr key={g.id} className="hover:bg-surface-2/60">
                    <td className="px-4 py-3 text-ink-2 whitespace-nowrap">{fmtDate(g.receivedOn)}</td>
                    <td className="px-4 py-3">
                      <p className="font-medium">{g.sponsorName}</p>
                      {g.note && <p className="text-xs text-ink-3 truncate max-w-64">{g.note}</p>}
                    </td>
                    <td className="px-4 py-3 text-right tabular-nums font-medium whitespace-nowrap">{fmtMoney(g.amount, g.currency)}</td>
                    <td className="px-4 py-3 hidden md:table-cell">{g.equipmentName ? <Badge tone="accent">{g.equipmentName}</Badge> : <span className="text-ink-3 text-xs">Equipment in general</span>}</td>
                    <td className="px-4 py-3 text-ink-3 text-xs hidden lg:table-cell">{g.recordedBy}</td>
                    <td className="px-4 py-3 text-right">
                      <Button size="sm" variant="ghost" aria-label="Delete" icon={<Trash2 className="size-4" />} onClick={() => void removeGift(g)} />
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      <AnimatePresence>
        {editing && <SponsorForm sponsor={editing === 'new' ? null : editing} onClose={() => setEditing(null)} onSaved={() => { setEditing(null); reload() }} />}
        {recording && sponsors && (
          <SponsorshipForm sponsors={sponsors} sponsorId={recording === 'any' ? null : recording}
            onClose={() => setRecording(null)} onSaved={() => { setRecording(null); reload() }} />
        )}
      </AnimatePresence>
    </>
  )
}

function SponsorForm({ sponsor, onClose, onSaved }: { sponsor: SponsorView | null; onClose: () => void; onSaved: () => void }) {
  const [f, setF] = useState({
    firstName: sponsor?.firstName ?? '', lastName: sponsor?.lastName ?? '', phone: sponsor?.phone ?? '', email: sponsor?.email ?? '',
  })
  const [errors, setErrors] = useState<Record<string, string>>({})
  const [saving, setSaving] = useState(false)

  async function save(e: FormEvent) {
    e.preventDefault()
    const errs: Record<string, string> = {}
    if (!f.firstName.trim()) errs.firstName = 'First name is required'
    if (!f.lastName.trim()) errs.lastName = 'Last name is required'
    if (!f.phone.trim() && !f.email.trim()) errs.phone = 'Add a phone number or an email'
    setErrors(errs)
    if (Object.keys(errs).length) return
    setSaving(true)
    try {
      await api(sponsor ? `/api/admin/sponsors/${sponsor.id}` : '/api/admin/sponsors', {
        method: sponsor ? 'PUT' : 'POST',
        body: { ...f, phone: f.phone.trim() || null, email: f.email.trim() || null },
      })
      toast.success(sponsor ? 'Sponsor updated' : 'Sponsor added')
      onSaved()
    } catch (err) {
      if (err instanceof ApiError && err.fields) setErrors(err.fields)
      toast.error(errorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  return (
    <Drawer title={sponsor ? 'Edit sponsor' : 'New sponsor'} subtitle="Sponsors are individuals, not companies." onClose={onClose}>
      <form onSubmit={save} className="space-y-4" noValidate>
        <div className="grid grid-cols-2 gap-3">
          <Field label="First name" htmlFor="s-first" error={errors.firstName}>
            <Input id="s-first" value={f.firstName} maxLength={80} onChange={(e) => setF({ ...f, firstName: e.target.value })} />
          </Field>
          <Field label="Last name" htmlFor="s-last" error={errors.lastName}>
            <Input id="s-last" value={f.lastName} maxLength={80} onChange={(e) => setF({ ...f, lastName: e.target.value })} />
          </Field>
        </div>
        <Field label="Phone" htmlFor="s-phone" error={errors.phone} hint="A phone number, an email, or both.">
          <Input id="s-phone" type="tel" value={f.phone} maxLength={32} onChange={(e) => setF({ ...f, phone: e.target.value })} placeholder="+961 71 123 456" />
        </Field>
        <Field label="Email" htmlFor="s-email" error={errors.email}>
          <Input id="s-email" type="email" value={f.email} maxLength={255} onChange={(e) => setF({ ...f, email: e.target.value })} />
        </Field>
        <Button type="submit" loading={saving} className="w-full">{sponsor ? 'Save changes' : 'Add sponsor'}</Button>
      </form>
    </Drawer>
  )
}

function SponsorshipForm({ sponsors, sponsorId, onClose, onSaved }: { sponsors: SponsorView[]; sponsorId: number | null; onClose: () => void; onSaved: () => void }) {
  const { data: equipment } = useApi<EquipmentView[]>('/api/admin/equipment')
  const [f, setF] = useState({
    sponsorId: String(sponsorId ?? sponsors[0]?.id ?? ''), amount: '', currency: 'USD' as Currency,
    receivedOn: todayInput(), equipmentId: '', note: '',
  })
  const [errors, setErrors] = useState<Record<string, string>>({})
  const [saving, setSaving] = useState(false)

  async function save(e: FormEvent) {
    e.preventDefault()
    const amount = Number(f.amount)
    if (!(amount > 0)) {
      setErrors({ amount: 'Enter an amount greater than zero' })
      return
    }
    setSaving(true)
    try {
      await api('/api/admin/sponsorships', {
        method: 'POST',
        body: {
          sponsorId: Number(f.sponsorId), amount: f.amount, currency: f.currency, receivedOn: f.receivedOn || null,
          equipmentId: f.equipmentId ? Number(f.equipmentId) : null, note: f.note.trim() || null,
        },
      })
      toast.success('Sponsorship recorded')
      onSaved()
    } catch (err) {
      if (err instanceof ApiError && err.fields) setErrors(err.fields)
      toast.error(errorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  return (
    <Drawer title="Record sponsorship" subtitle="Money given to finance the campaign's equipment." onClose={onClose}>
      <form onSubmit={save} className="space-y-4" noValidate>
        <Field label="Sponsor" htmlFor="g-sponsor">
          <Select id="g-sponsor" value={f.sponsorId} onChange={(e) => setF({ ...f, sponsorId: e.target.value })}>
            {sponsors.map((s) => <option key={s.id} value={s.id}>{s.firstName} {s.lastName}</option>)}
          </Select>
        </Field>
        <div className="grid grid-cols-[1fr_110px] gap-3">
          <Field label="Amount" htmlFor="g-amount" error={errors.amount}>
            <Input id="g-amount" type="number" inputMode="decimal" min="0.01" step="0.01" value={f.amount}
              onChange={(e) => setF({ ...f, amount: e.target.value })} placeholder={f.currency === 'USD' ? '100' : '4500000'} />
          </Field>
          <Field label="Currency" htmlFor="g-currency">
            <Select id="g-currency" value={f.currency} onChange={(e) => setF({ ...f, currency: e.target.value as Currency })}>
              {CURRENCIES.map((c) => <option key={c} value={c}>{c}</option>)}
            </Select>
          </Field>
        </div>
        <Field label="Received on" htmlFor="g-date" error={errors.receivedOn}>
          <Input id="g-date" type="date" value={f.receivedOn} max={todayInput()} onChange={(e) => setF({ ...f, receivedOn: e.target.value })} />
        </Field>
        <Field label="For a specific item (optional)" htmlFor="g-eq" hint="Leave empty if it finances equipment in general.">
          <Select id="g-eq" value={f.equipmentId} onChange={(e) => setF({ ...f, equipmentId: e.target.value })}>
            <option value="">Equipment in general</option>
            {equipment?.map((e) => <option key={e.id} value={e.id}>{e.name}</option>)}
          </Select>
        </Field>
        <Field label="Note (optional)" htmlFor="g-note" error={errors.note}>
          <Textarea id="g-note" value={f.note} maxLength={500} className="min-h-20" onChange={(e) => setF({ ...f, note: e.target.value })} />
        </Field>
        <Button type="submit" loading={saving} className="w-full">Record sponsorship</Button>
      </form>
    </Drawer>
  )
}
