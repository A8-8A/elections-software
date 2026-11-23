import { useMemo, useState } from 'react'
import { AnimatePresence, motion } from 'framer-motion'
import { RotateCcw, Search, UserCheck, UserX } from 'lucide-react'
import { toast } from 'sonner'
import clsx from 'clsx'
import { Button, Card, EmptyState, Input, Spinner } from '../../components/ui'
import { api, errorMessage } from '../../lib/api'
import { fmtDateTime } from '../../lib/format'
import { useApi } from '../../lib/useApi'
import type { PromoterView } from '../../lib/types'
import { PageHeader } from './AdminLayout'

type Tab = 'active' | 'revoked'

const TABS: { id: Tab; label: string; filter: (u: PromoterView) => boolean }[] = [
  { id: 'active', label: 'Active', filter: (u) => u.status === 'APPROVED' },
  { id: 'revoked', label: 'Revoked', filter: (u) => u.status === 'REJECTED' },
]

export default function Promoters() {
  const { data, setData } = useApi<PromoterView[]>('/api/admin/promoters')
  const [tab, setTab] = useState<Tab>('active')
  const [q, setQ] = useState('')
  const [busy, setBusy] = useState<number | null>(null)

  const counts = useMemo(() => Object.fromEntries(TABS.map((t) => [t.id, data?.filter(t.filter).length ?? 0])), [data])
  const list = useMemo(() => {
    const needle = q.trim().toLowerCase()
    return (data ?? []).filter(TABS.find((t) => t.id === tab)!.filter).filter((u) => !needle ||
      `${u.firstName} ${u.lastName} ${u.email} ${u.phone}`.toLowerCase().includes(needle))
  }, [data, tab, q])

  async function act(u: PromoterView, action: 'revoke' | 'restore') {
    if (action === 'revoke' && !confirm(`Revoke access for ${u.firstName} ${u.lastName}? They will be signed out immediately and can't sign in until restored.`)) return
    setBusy(u.id)
    try {
      const updated = await api<PromoterView>(`/api/admin/promoters/${u.id}/${action}`, { method: 'POST' })
      setData((prev) => prev?.map((x) => (x.id === updated.id ? updated : x)) ?? null)
      toast.success(action === 'revoke' ? `${u.firstName}'s access was revoked.` : `${u.firstName} can sign in again.`)
    } catch (e) {
      toast.error(errorMessage(e))
    } finally {
      setBusy(null)
    }
  }

  return (
    <>
      <PageHeader title="Promoters" subtitle="Anyone can sign up and start right away. Every promoter is reviewed by one admin: revoking or restoring makes you their reviewer." />
      <div className="flex flex-col sm:flex-row gap-3 mb-4">
        <div className="flex gap-1 p-1 rounded-xl bg-surface-2 border border-line w-full sm:w-fit">
          {TABS.map((t) => (
            <button key={t.id} onClick={() => setTab(t.id)}
              className={clsx('relative flex-1 sm:flex-none px-3 h-9 rounded-lg text-sm whitespace-nowrap cursor-pointer transition-colors', tab === t.id ? 'text-ink' : 'text-ink-3 hover:text-ink-2')}>
              {tab === t.id && <motion.span layoutId="tab" className="absolute inset-0 rounded-lg bg-white shadow-sm border border-line" transition={{ type: 'spring', stiffness: 400, damping: 32 }} />}
              <span className="relative flex items-center justify-center gap-2">
                {t.label}
                <span className="text-[11px] rounded-full px-1.5 bg-surface-3 text-ink-3">{counts[t.id]}</span>
              </span>
            </button>
          ))}
        </div>
        <div className="relative flex-1 sm:max-w-xs">
          <Search className="size-4 text-ink-3 absolute left-3.5 top-1/2 -translate-y-1/2" />
          <Input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search name, email or phone…" className="pl-10" />
        </div>
      </div>

      <Card className="overflow-hidden">
        {!data ? (
          <div className="py-20 grid place-items-center"><Spinner /></div>
        ) : list.length === 0 ? (
          <EmptyState icon={<UserCheck className="size-5" />} title={q ? 'No matches' : tab === 'active' ? 'No promoters yet' : 'No revoked accounts'}
            text={!q && tab === 'active' ? 'Promoters appear here as soon as they sign up.' : undefined} />
        ) : (
          <ul className="divide-y divide-line/70">
            <AnimatePresence initial={false}>
              {list.map((u) => (
                <motion.li key={u.id} layout initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0, height: 0 }}
                  className="px-4 py-4 flex flex-col sm:flex-row sm:items-center gap-3">
                  <div className="flex items-center gap-3 flex-1 min-w-0">
                    <div className="size-10 rounded-xl bg-gradient-to-br from-brand to-brand-cyan text-white grid place-items-center font-semibold text-sm shrink-0">
                      {u.firstName[0]}{u.lastName[0]}
                    </div>
                    <div className="min-w-0">
                      <p className="font-medium truncate">{u.firstName} {u.lastName}</p>
                      <p className="text-xs text-ink-3 truncate">{u.email} · {u.phone}</p>
                    </div>
                  </div>
                  <div className="text-xs text-ink-3 sm:w-56">
                    <p>{u.votes} voter{u.votes === 1 ? '' : 's'} · joined {fmtDateTime(u.createdAt)}</p>
                    <p>Reviewed by {u.reviewedByName}{u.reviewedAt ? ` · ${fmtDateTime(u.reviewedAt)}` : ''}</p>
                  </div>
                  <div className="flex gap-2 sm:justify-end sm:w-32">
                    {u.status === 'APPROVED' ? (
                      <Button size="sm" variant="danger" icon={<UserX className="size-4" />} loading={busy === u.id}
                        onClick={() => void act(u, 'revoke')}>Revoke</Button>
                    ) : (
                      <Button size="sm" variant="success" icon={<RotateCcw className="size-4" />} loading={busy === u.id}
                        onClick={() => void act(u, 'restore')}>Restore</Button>
                    )}
                  </div>
                </motion.li>
              ))}
            </AnimatePresence>
          </ul>
        )}
      </Card>
    </>
  )
}
