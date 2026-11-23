import { useCallback, useEffect, useRef, useState, type FormEvent } from 'react'
import { AnimatePresence, motion } from 'framer-motion'
import { AlertTriangle, LogOut, MessageSquarePlus, Package, Phone, Send, Sparkles, UserPlus, Users } from 'lucide-react'
import { toast } from 'sonner'
import { Badge, Button, Card, EmptyState, Field, Input, Logo, Select, Spinner, Textarea } from '../components/ui'
import { api, ApiError, errorMessage } from '../lib/api'
import { useAuth } from '../lib/auth'
import { fmtDateTime, phoneDigits, timeAgo } from '../lib/format'
import { MAJOR_SUGGESTIONS, YEARS, yearLabel, type OwnVoter, type PromoterSummary, type Year } from '../lib/types'
import { Drawer } from '../components/Drawer'
import { FollowUpPanel, OutcomeBadge } from '../components/FollowUps'

type Form = { fullName: string; phone: string; yearOfStudy: Year; major: string; comment: string }
const EMPTY: Form = { fullName: '', phone: '', yearOfStudy: 'UNKNOWN', major: '', comment: '' }

export default function PromoterHome() {
  const { user, logout } = useAuth()
  const [summary, setSummary] = useState<PromoterSummary | null>(null)
  const [form, setForm] = useState<Form>(EMPTY)
  const [errors, setErrors] = useState<Record<string, string>>({})
  const [saving, setSaving] = useState(false)
  const [cheer, setCheer] = useState<{ id: number; text: string } | null>(null)
  const [following, setFollowing] = useState<OwnVoter | null>(null)
  const nameRef = useRef<HTMLInputElement>(null)

  const load = useCallback(async () => {
    try {
      setSummary(await api<PromoterSummary>('/api/promoter/summary'))
    } catch (err) {
      toast.error(errorMessage(err))
    }
  }, [])

  useEffect(() => { void load() }, [load])

  async function submit(e: FormEvent) {
    e.preventDefault()
    const errs: Record<string, string> = {}
    if (!form.fullName.trim()) errs.fullName = 'Name is required'
    if (phoneDigits(form.phone).length < 6) errs.phone = 'Enter a valid phone number'
    setErrors(errs)
    if (Object.keys(errs).length) return
    setSaving(true)
    try {
      const res = await api<{ message: string; totalSubmitted: number }>('/api/promoter/voters', {
        method: 'POST',
        body: { ...form, major: form.major.trim() || null, comment: form.comment.trim() || null },
      })
      setCheer({ id: Date.now(), text: res.message })
      setForm(EMPTY)
      void load()
      nameRef.current?.focus()
    } catch (err) {
      if (err instanceof ApiError && err.code === 'ALREADY_APPROACHED') {
        // Keep what they typed; show the reason right under the phone field.
        setErrors({ phone: err.message })
        toast.warning(err.message)
        return
      }
      if (err instanceof ApiError && err.fields) setErrors(err.fields)
      toast.error(errorMessage(err))
    } finally {
      setSaving(false)
    }
  }

  const total = summary?.totalSubmitted ?? 0

  return (
    <div className="min-h-screen bg-mesh">
      <header className="sticky top-0 z-20 border-b border-line bg-white/80 backdrop-blur-xl">
        <div className="h-1 bg-gradient-to-r from-brand via-brand-cyan to-brand" />
        <div className="max-w-6xl mx-auto px-4 h-16 flex items-center justify-between">
          <Logo />
          <div className="flex items-center gap-3">
            <span className="hidden sm:block text-sm text-ink-2">{user?.displayName}</span>
            <Button variant="ghost" size="sm" icon={<LogOut className="size-4" />} onClick={() => void logout()}>Sign out</Button>
          </div>
        </div>
      </header>

      <main className="max-w-6xl mx-auto px-4 py-8 grid lg:grid-cols-[1fr_380px] gap-6">
        <section className="space-y-6">
          <div>
            <h1 className="text-2xl sm:text-3xl font-semibold tracking-tight">
              Hey {user?.displayName.split(' ')[0]} <span className="inline-block animate-[wave_2s_ease-in-out_infinite]">👋</span>
            </h1>
            <p className="text-ink-2 mt-1">Add the people who told you they'll vote for our candidate.</p>
          </div>

          <AnimatePresence mode="wait">
            {cheer && (
              <motion.div
                key={cheer.id}
                initial={{ opacity: 0, y: -10, scale: 0.97 }}
                animate={{ opacity: 1, y: 0, scale: 1 }}
                exit={{ opacity: 0, y: -10 }}
                transition={{ type: 'spring', stiffness: 300, damping: 24 }}
                className="relative overflow-hidden rounded-2xl border border-brand/40 bg-gradient-to-r from-brand/20 via-brand-cyan/15 to-white p-4 flex items-start gap-3 shadow-sm"
              >
                <div className="size-10 shrink-0 rounded-xl bg-white shadow-sm grid place-items-center">
                  <Sparkles className="size-5 text-accent" />
                </div>
                <div className="flex-1">
                  <p className="font-medium">{cheer.text}</p>
                  <p className="text-xs text-ink-2 mt-0.5">Saved. Ready for the next one!</p>
                </div>
                <button onClick={() => setCheer(null)} className="text-ink-3 hover:text-ink text-sm cursor-pointer" aria-label="Dismiss">✕</button>
              </motion.div>
            )}
          </AnimatePresence>

          <Card className="p-5 sm:p-6">
            <div className="flex items-center gap-2 mb-5">
              <UserPlus className="size-5 text-accent" />
              <h2 className="font-semibold">New supporter</h2>
            </div>
            <form onSubmit={submit} className="space-y-4" noValidate>
              <div className="grid sm:grid-cols-2 gap-4">
                <Field label="Full name" htmlFor="v-name" error={errors.fullName}>
                  <Input id="v-name" ref={nameRef} value={form.fullName} maxLength={160} invalid={!!errors.fullName}
                    onChange={(e) => setForm({ ...form, fullName: e.target.value })} placeholder="e.g. Jane Doe" />
                </Field>
                <Field label="Phone number" htmlFor="v-phone" error={errors.phone}>
                  <Input id="v-phone" type="tel" value={form.phone} maxLength={32} invalid={!!errors.phone}
                    onChange={(e) => setForm({ ...form, phone: e.target.value })} placeholder="+961 71 123 456" />
                </Field>
                <Field label="Year of study" htmlFor="v-year">
                  <Select id="v-year" value={form.yearOfStudy} onChange={(e) => setForm({ ...form, yearOfStudy: e.target.value as Year })}>
                    {YEARS.map((y) => <option key={y.value} value={y.value}>{y.label}</option>)}
                  </Select>
                </Field>
                <Field label="Major (optional)" htmlFor="v-major" error={errors.major}>
                  <Input id="v-major" list="major-suggestions" value={form.major} maxLength={80} invalid={!!errors.major}
                    onChange={(e) => setForm({ ...form, major: e.target.value })} placeholder="Type the major, e.g. Computer" />
                  <datalist id="major-suggestions">
                    {MAJOR_SUGGESTIONS.map((m) => <option key={m} value={m} />)}
                  </datalist>
                </Field>
              </div>
              <Field label="Comment (optional)" htmlFor="v-comment" hint={`${form.comment.length}/2000`} error={errors.comment}>
                <Textarea id="v-comment" value={form.comment} maxLength={2000}
                  onChange={(e) => setForm({ ...form, comment: e.target.value })}
                  placeholder="Anything worth knowing: how sure they are, when to follow up, etc." />
              </Field>
              <div className="flex justify-end">
                <Button type="submit" size="lg" loading={saving} icon={<Send className="size-4" />} className="w-full sm:w-auto">
                  Add supporter
                </Button>
              </div>
            </form>
          </Card>
        </section>

        <aside className="space-y-6">
          <Card className="p-5 relative overflow-hidden">
            <div className="absolute -top-10 -right-10 size-40 rounded-full bg-brand-cyan/25 blur-2xl" />
            <p className="text-xs uppercase tracking-wide text-ink-3">Your contribution</p>
            <div className="flex items-end gap-2 mt-2">
              <motion.span key={total} initial={{ scale: 1.25, opacity: 0.4 }} animate={{ scale: 1, opacity: 1 }}
                className="text-5xl font-semibold tabular-nums text-accent">{summary ? total : '–'}</motion.span>
              <span className="text-ink-2 pb-1.5">supporters added</span>
            </div>
          </Card>

          {summary && summary.equipment.length > 0 && (
            <Card className="p-0 overflow-hidden">
              <div className="px-5 py-4 border-b border-line flex items-center gap-2">
                <Package className="size-4 text-ink-3" />
                <h3 className="font-medium text-sm">Equipment with you</h3>
              </div>
              <ul className="divide-y divide-line">
                {summary.equipment.map((e) => {
                  const upcoming = new Date(e.checkoutAt) > new Date()
                  return (
                    <li key={e.allocationId} className="px-5 py-3">
                      <div className="flex items-center justify-between gap-2">
                        <p className="font-medium text-sm truncate">{e.name}</p>
                        {e.overdue ? <Badge tone="bad"><AlertTriangle className="size-3" />Overdue</Badge>
                          : upcoming ? <Badge tone="info">Booked</Badge> : <Badge tone="good">With you</Badge>}
                      </div>
                      <p className="text-xs text-ink-3 mt-0.5">
                        {e.category} · {upcoming ? `from ${fmtDateTime(e.checkoutAt)} · ` : ''}return by {fmtDateTime(e.expectedReturnAt)}
                      </p>
                    </li>
                  )
                })}
              </ul>
            </Card>
          )}

          <Card className="p-0 overflow-hidden">
            <div className="px-5 py-4 border-b border-line flex items-center gap-2">
              <Users className="size-4 text-ink-3" />
              <h3 className="font-medium text-sm">Recently added</h3>
            </div>
            {!summary ? (
              <div className="py-10 grid place-items-center"><Spinner /></div>
            ) : summary.recent.length === 0 ? (
              <EmptyState icon={<UserPlus className="size-5" />} title="No one yet" text="Your first supporter will show up here." />
            ) : (
              <ul className="divide-y divide-line max-h-[520px] overflow-y-auto scrollbar-thin">
                <AnimatePresence initial={false}>
                  {summary.recent.map((v) => (
                    <motion.li key={v.id} layout initial={{ opacity: 0, x: 12 }} animate={{ opacity: 1, x: 0 }} className="px-5 py-3">
                      <div className="flex items-center justify-between gap-2">
                        <p className="font-medium text-sm truncate">{v.fullName}</p>
                        <span className="text-[11px] text-ink-3 shrink-0">{timeAgo(v.createdAt)}</span>
                      </div>
                      <p className="text-xs text-ink-3 flex items-center gap-1 mt-0.5"><Phone className="size-3" />{v.phone}</p>
                      <div className="flex flex-wrap items-center gap-1.5 mt-1.5">
                        <OutcomeBadge outcome={v.latestOutcome} />
                        {v.yearOfStudy !== 'UNKNOWN' && <Badge>{yearLabel(v.yearOfStudy)} year</Badge>}
                        {v.major && <Badge tone="accent">{v.major}</Badge>}
                        <button onClick={() => setFollowing(v)}
                          className="ml-auto text-xs text-accent hover:underline flex items-center gap-1 cursor-pointer">
                          <MessageSquarePlus className="size-3.5" />Follow up{v.followUpCount > 0 ? ` (${v.followUpCount})` : ''}
                        </button>
                      </div>
                    </motion.li>
                  ))}
                </AnimatePresence>
              </ul>
            )}
          </Card>
        </aside>
      </main>

      <AnimatePresence>
        {following && (
          <Drawer title={following.fullName} subtitle={following.phone} onClose={() => setFollowing(null)}>
            <FollowUpPanel base={`/api/promoter/voters/${following.id}`} onAdded={() => void load()} />
          </Drawer>
        )}
      </AnimatePresence>
    </div>
  )
}
