import { useCallback, useEffect, useState, type FormEvent } from 'react'
import { MessageCircle, Phone, Plus, Users } from 'lucide-react'
import { toast } from 'sonner'
import { Badge, Button, Field, Select, Spinner, Textarea } from './ui'
import { api, ApiError, errorMessage } from '../lib/api'
import { fmtDateTime } from '../lib/format'
import { METHODS, OUTCOMES, methodLabel, outcomeLabel, type ContactMethod, type FollowUp, type Outcome } from '../lib/types'

const TONE: Record<string, 'good' | 'warn' | 'bad' | 'neutral'> = {
  CONFIRMED: 'good', UNDECIDED: 'warn', DECLINED: 'bad', NO_ANSWER: 'neutral',
}

/** The voter's current status: the outcome of their latest follow-up. */
export function OutcomeBadge({ outcome }: { outcome: Outcome | null }) {
  if (!outcome) return <Badge>Not followed up</Badge>
  return <Badge tone={TONE[outcome]}>{outcomeLabel(outcome)}</Badge>
}

const METHOD_ICON = { CALL: Phone, MESSAGE: MessageCircle, IN_PERSON: Users }

/**
 * Timeline of a voter's follow-ups plus a form to add one.
 * {@code base} is "/api/promoter/voters/{id}" or "/api/admin/voters/{id}".
 */
export function FollowUpPanel({ base, onAdded }: { base: string; onAdded?: (f: FollowUp) => void }) {
  const [list, setList] = useState<FollowUp[] | null>(null)
  const [method, setMethod] = useState<ContactMethod>('CALL')
  const [outcome, setOutcome] = useState<Outcome>('CONFIRMED')
  const [note, setNote] = useState('')
  const [saving, setSaving] = useState(false)

  const load = useCallback(async () => {
    try {
      setList(await api<FollowUp[]>(`${base}/follow-ups`))
    } catch (e) {
      toast.error(errorMessage(e))
      setList([])
    }
  }, [base])
  useEffect(() => { void load() }, [load])

  async function add(e: FormEvent) {
    e.preventDefault()
    setSaving(true)
    try {
      const f = await api<FollowUp>(`${base}/follow-ups`, { method: 'POST', body: { contactMethod: method, outcome, note: note.trim() || null } })
      setList((prev) => [...(prev ?? []), f])
      setNote('')
      toast.success('Follow-up saved')
      onAdded?.(f)
    } catch (err) {
      toast.error(err instanceof ApiError ? err.message : errorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  return (
    <div className="space-y-5">
      <div>
        <p className="text-xs uppercase tracking-wide text-ink-3 mb-3">Follow-ups</p>
        {!list ? (
          <div className="py-6 grid place-items-center"><Spinner /></div>
        ) : list.length === 0 ? (
          <p className="text-sm text-ink-3">No follow-ups yet.</p>
        ) : (
          <ol className="relative border-l border-line ml-2 space-y-4">
            {list.map((f) => {
              const Icon = METHOD_ICON[f.contactMethod] ?? Phone
              return (
                <li key={f.id} className="ml-5">
                  <span className="absolute -left-3 size-6 rounded-full bg-surface border border-line grid place-items-center">
                    <Icon className="size-3 text-ink-3" />
                  </span>
                  <div className="flex flex-wrap items-center gap-2">
                    <OutcomeBadge outcome={f.outcome} />
                    <span className="text-xs text-ink-3">{methodLabel(f.contactMethod)} · {fmtDateTime(f.followUpDate)}</span>
                  </div>
                  {f.note && <p className="text-sm mt-1.5 whitespace-pre-wrap leading-relaxed">{f.note}</p>}
                  <p className="text-[11px] text-ink-3 mt-1">by {f.madeByName}</p>
                </li>
              )
            })}
          </ol>
        )}
      </div>

      <form onSubmit={add} className="rounded-xl border border-line bg-surface-2/60 p-4 space-y-3">
        <p className="text-sm font-medium">Add a follow-up</p>
        <div className="grid grid-cols-2 gap-3">
          <Field label="How" htmlFor="fu-method">
            <Select id="fu-method" value={method} onChange={(e) => setMethod(e.target.value as ContactMethod)}>
              {METHODS.map((m) => <option key={m.value} value={m.value}>{m.label}</option>)}
            </Select>
          </Field>
          <Field label="Outcome" htmlFor="fu-outcome">
            <Select id="fu-outcome" value={outcome} onChange={(e) => setOutcome(e.target.value as Outcome)}>
              {OUTCOMES.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
            </Select>
          </Field>
        </div>
        <Field label="Note (optional)" htmlFor="fu-note" hint={`${note.length}/2000`}>
          <Textarea id="fu-note" value={note} maxLength={2000} className="min-h-20" onChange={(e) => setNote(e.target.value)}
            placeholder="What did they say?" />
        </Field>
        <Button type="submit" loading={saving} icon={<Plus className="size-4" />} className="w-full">Save follow-up</Button>
      </form>
    </div>
  )
}
