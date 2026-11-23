import { useState, type FormEvent } from 'react'
import { AnimatePresence } from 'framer-motion'
import { Plus, Receipt, Trash2 } from 'lucide-react'
import { toast } from 'sonner'
import { Badge, Button, Card, EmptyState, Field, Input, Select, Spinner } from '../../components/ui'
import { Drawer } from '../../components/Drawer'
import { api, ApiError, errorMessage } from '../../lib/api'
import { fmtDate, fmtMoney, todayInput } from '../../lib/format'
import { useApi } from '../../lib/useApi'
import {
  CURRENCIES, EXPENSE_CATEGORIES, categoryLabel, type Currency, type EquipmentView, type ExpenseCategory, type ExpenseView,
  type FinanceSummary,
} from '../../lib/types'
import { PageHeader } from './AdminLayout'

export default function Expenses() {
  const { data: summary, reload: reloadSummary } = useApi<FinanceSummary>('/api/admin/finance/summary')
  const { data, reload } = useApi<ExpenseView[]>('/api/admin/expenses')
  const [adding, setAdding] = useState(false)
  const refresh = () => { void reload(); void reloadSummary() }

  async function remove(x: ExpenseView) {
    if (!confirm(`Delete the ${fmtMoney(x.amount, x.currency)} expense "${x.description}"?`)) return
    try {
      await api(`/api/admin/expenses/${x.id}`, { method: 'DELETE' })
      toast.success('Expense deleted')
      refresh()
    } catch (e) {
      toast.error(errorMessage(e))
    }
  }

  return (
    <>
      <PageHeader
        title="Expenses"
        subtitle="Money the campaign spent, kept apart from what sponsors gave. Each currency has its own balance."
        actions={<Button size="sm" icon={<Plus className="size-4" />} onClick={() => setAdding(true)}>Record expense</Button>}
      />

      <div className="grid sm:grid-cols-2 gap-3 sm:gap-4 mb-6">
        {!summary ? (
          <Card className="sm:col-span-2 py-10 grid place-items-center"><Spinner /></Card>
        ) : summary.currencies.map((c) => (
          <Card key={c.currency} className="p-5">
            <p className="text-xs uppercase tracking-wide text-ink-3">{c.currency} balance</p>
            <p className={`text-3xl font-semibold tabular-nums mt-1 ${Number(c.balance) < 0 ? 'text-red-700' : 'text-accent'}`}>{fmtMoney(c.balance, c.currency)}</p>
            <dl className="grid grid-cols-2 gap-x-4 gap-y-1.5 text-xs mt-4">
              <dt className="text-ink-3">Sponsorships received</dt><dd className="text-right tabular-nums">{fmtMoney(c.received, c.currency)}</dd>
              <dt className="text-ink-3">…for a specific item</dt><dd className="text-right tabular-nums">{fmtMoney(c.earmarked, c.currency)}</dd>
              <dt className="text-ink-3">Expenses</dt><dd className="text-right tabular-nums">{fmtMoney(c.spent, c.currency)}</dd>
              <dt className="text-ink-3">…on equipment</dt><dd className="text-right tabular-nums">{fmtMoney(c.spentOnEquipment, c.currency)}</dd>
            </dl>
          </Card>
        ))}
      </div>

      <Card className="overflow-hidden">
        {!data ? (
          <div className="py-16 grid place-items-center"><Spinner /></div>
        ) : data.length === 0 ? (
          <EmptyState icon={<Receipt className="size-5" />} title="No expenses yet" text="Record printing, supplies, transport, equipment rentals and repairs here." />
        ) : (
          <div className="overflow-x-auto scrollbar-thin">
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-[11px] uppercase tracking-wide text-ink-3 border-b border-line">
                  <th className="px-4 py-3 font-medium">Date</th>
                  <th className="px-4 py-3 font-medium">Description</th>
                  <th className="px-4 py-3 font-medium hidden sm:table-cell">Category</th>
                  <th className="px-4 py-3 font-medium text-right">Amount</th>
                  <th className="px-4 py-3 font-medium hidden lg:table-cell">Recorded by</th>
                  <th className="px-4 py-3" />
                </tr>
              </thead>
              <tbody className="divide-y divide-line/70">
                {data.map((x) => (
                  <tr key={x.id} className="hover:bg-surface-2/60">
                    <td className="px-4 py-3 text-ink-2 whitespace-nowrap">{fmtDate(x.spentOn)}</td>
                    <td className="px-4 py-3">
                      <p className="font-medium">{x.description}</p>
                      {x.equipmentName && <p className="text-xs text-ink-3">for {x.equipmentName}</p>}
                    </td>
                    <td className="px-4 py-3 hidden sm:table-cell"><Badge>{categoryLabel(x.category)}</Badge></td>
                    <td className="px-4 py-3 text-right tabular-nums font-medium whitespace-nowrap">{fmtMoney(x.amount, x.currency)}</td>
                    <td className="px-4 py-3 text-ink-3 text-xs hidden lg:table-cell">{x.recordedBy}</td>
                    <td className="px-4 py-3 text-right">
                      <Button size="sm" variant="ghost" aria-label="Delete" icon={<Trash2 className="size-4" />} onClick={() => void remove(x)} />
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Card>

      <AnimatePresence>
        {adding && <ExpenseForm onClose={() => setAdding(false)} onSaved={() => { setAdding(false); refresh() }} />}
      </AnimatePresence>
    </>
  )
}

function ExpenseForm({ onClose, onSaved }: { onClose: () => void; onSaved: () => void }) {
  const { data: equipment } = useApi<EquipmentView[]>('/api/admin/equipment')
  const [f, setF] = useState({
    description: '', amount: '', currency: 'USD' as Currency, category: 'PRINTING' as ExpenseCategory,
    spentOn: todayInput(), equipmentId: '',
  })
  const [errors, setErrors] = useState<Record<string, string>>({})
  const [saving, setSaving] = useState(false)

  async function save(e: FormEvent) {
    e.preventDefault()
    const errs: Record<string, string> = {}
    if (!f.description.trim()) errs.description = 'Description is required'
    if (!(Number(f.amount) > 0)) errs.amount = 'Enter an amount greater than zero'
    setErrors(errs)
    if (Object.keys(errs).length) return
    setSaving(true)
    try {
      await api('/api/admin/expenses', {
        method: 'POST',
        body: { ...f, spentOn: f.spentOn || null, equipmentId: f.equipmentId ? Number(f.equipmentId) : null },
      })
      toast.success('Expense recorded')
      onSaved()
    } catch (err) {
      if (err instanceof ApiError && err.fields) setErrors(err.fields)
      toast.error(errorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  return (
    <Drawer title="Record expense" onClose={onClose}>
      <form onSubmit={save} className="space-y-4" noValidate>
        <Field label="Description" htmlFor="x-desc" error={errors.description}>
          <Input id="x-desc" value={f.description} maxLength={300} onChange={(e) => setF({ ...f, description: e.target.value })} placeholder="e.g. 500 flyers" />
        </Field>
        <div className="grid grid-cols-[1fr_110px] gap-3">
          <Field label="Amount" htmlFor="x-amount" error={errors.amount}>
            <Input id="x-amount" type="number" inputMode="decimal" min="0.01" step="0.01" value={f.amount} onChange={(e) => setF({ ...f, amount: e.target.value })} />
          </Field>
          <Field label="Currency" htmlFor="x-cur">
            <Select id="x-cur" value={f.currency} onChange={(e) => setF({ ...f, currency: e.target.value as Currency })}>
              {CURRENCIES.map((c) => <option key={c} value={c}>{c}</option>)}
            </Select>
          </Field>
        </div>
        <div className="grid grid-cols-2 gap-3">
          <Field label="Category" htmlFor="x-cat">
            <Select id="x-cat" value={f.category} onChange={(e) => setF({ ...f, category: e.target.value as ExpenseCategory })}>
              {EXPENSE_CATEGORIES.map((c) => <option key={c.value} value={c.value}>{c.label}</option>)}
            </Select>
          </Field>
          <Field label="Spent on" htmlFor="x-date" error={errors.spentOn}>
            <Input id="x-date" type="date" value={f.spentOn} max={todayInput()} onChange={(e) => setF({ ...f, spentOn: e.target.value })} />
          </Field>
        </div>
        <Field label="For an item (optional)" htmlFor="x-eq" hint="A rental, repair or purchase of one piece of equipment.">
          <Select id="x-eq" value={f.equipmentId} onChange={(e) => setF({ ...f, equipmentId: e.target.value })}>
            <option value="">None</option>
            {equipment?.map((e) => <option key={e.id} value={e.id}>{e.name}</option>)}
          </Select>
        </Field>
        <Button type="submit" loading={saving} className="w-full">Record expense</Button>
      </form>
    </Drawer>
  )
}
