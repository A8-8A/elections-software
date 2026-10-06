import { useMemo, useState } from 'react'
import { AnimatePresence, motion } from 'framer-motion'
import { Check, Clock, MailWarning, UserCheck, UserX, X } from 'lucide-react'
import { toast } from 'sonner'
import clsx from 'clsx'
import { Badge, Button, Card, EmptyState, Spinner } from '../../components/ui'
import { api, errorMessage } from '../../lib/api'
import { fmtDateTime } from '../../lib/format'
import { useApi } from '../../lib/useApi'
import type { UserView } from '../../lib/types'
import { PageHeader } from './AdminLayout'

type Tab = 'pending' | 'unverified' | 'approved' | 'rejected'

const TABS: { id: Tab; label: string; filter: (u: UserView) => boolean }[] = [
  { id: 'pending', label: 'Awaiting approval', filter: (u) => u.status === 'PENDING' && u.emailVerified },
  { id: 'unverified', label: 'Email not verified', filter: (u) => u.status === 'PENDING' && !u.emailVerified },
  { id: 'approved', label: 'Approved', filter: (u) => u.status === 'APPROVED' },
  { id: 'rejected', label: 'Rejected', filter: (u) => u.status === 'REJECTED' },
]

export default function Promoters() {
  const { data, setData } = useApi<UserView[]>('/api/admin/users')
  const [tab, setTab] = useState<Tab>('pending')
  const [busy, setBusy] = useState<number | null>(null)

  const counts = useMemo(() => Object.fromEntries(TABS.map((t) => [t.id, data?.filter(t.filter).length ?? 0])), [data])
  const list = data?.filter(TABS.find((t) => t.id === tab)!.filter) ?? []

  async function act(u: UserView, action: 'approve' | 'reject') {
    if (action === 'reject' && u.status === 'APPROVED' && !confirm(`Revoke access for ${u.firstName} ${u.lastName}? They will be signed out immediately.`)) return
    setBusy(u.id)
    try {
      const updated = await api<UserView>(`/api/admin/users/${u.id}/${action}`, { method: 'POST' })
      setData((prev) => prev?.map((x) => (x.id === updated.id ? updated : x)) ?? null)
      toast.success(action === 'approve' ? `${u.firstName} approved. They've been notified by email.` : `${u.firstName} ${u.status === 'APPROVED' ? 'revoked' : 'rejected'}.`)
    } catch (e) {
      toast.error(errorMessage(e))
    } finally {
      setBusy(null)
    }
  }

  return (
    <>
      <PageHeader title="Promoters" subtitle="Approve sign-up requests. Approved promoters are notified by email and can sign in right away." />
      <div className="flex gap-1 p-1 rounded-xl bg-surface-2 border border-line w-full sm:w-fit overflow-x-auto mb-4 scrollbar-thin">
        {TABS.map((t) => (
          <button key={t.id} onClick={() => setTab(t.id)}
            className={clsx('relative px-3 h-9 rounded-lg text-sm whitespace-nowrap cursor-pointer transition-colors', tab === t.id ? 'text-ink' : 'text-ink-3 hover:text-ink-2')}>
            {tab === t.id && <motion.span layoutId="tab" className="absolute inset-0 rounded-lg bg-white shadow-sm border border-line" transition={{ type: 'spring', stiffness: 400, damping: 32 }} />}
            <span className="relative flex items-center gap-2">
              {t.label}
              <span className={clsx('text-[11px] rounded-full px-1.5', t.id === 'pending' && counts[t.id] > 0 ? 'bg-warn text-black font-semibold' : 'bg-surface-3 text-ink-3')}>{counts[t.id]}</span>
            </span>
          </button>
        ))}
      </div>

      {tab === 'unverified' && list.length > 0 && (
        <p className="text-xs text-ink-3 mb-3 flex items-center gap-1.5"><MailWarning className="size-3.5" />These users haven't clicked their verification link yet, so they can't be approved.</p>
      )}

      <Card className="overflow-hidden">
        {!data ? (
          <div className="py-20 grid place-items-center"><Spinner /></div>
        ) : list.length === 0 ? (
          <EmptyState icon={tab === 'pending' ? <Clock className="size-5" /> : <UserCheck className="size-5" />} title={tab === 'pending' ? 'No pending requests' : 'Nobody here'} text={tab === 'pending' ? "You're all caught up." : undefined} />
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
                  <div className="flex items-center gap-2 text-xs text-ink-3 sm:w-48">
                    {u.emailVerified ? <Badge tone="good">Email verified</Badge> : <Badge tone="warn">Unverified</Badge>}
                    <span className="hidden md:inline">{fmtDateTime(u.createdAt)}</span>
                  </div>
                  <div className="flex gap-2 sm:justify-end sm:w-56">
                    {u.status !== 'APPROVED' && (
                      <Button size="sm" variant="success" icon={<Check className="size-4" />} disabled={!u.emailVerified} loading={busy === u.id}
                        onClick={() => void act(u, 'approve')}>Approve</Button>
                    )}
                    {u.status !== 'REJECTED' && (
                      <Button size="sm" variant="danger" icon={u.status === 'APPROVED' ? <UserX className="size-4" /> : <X className="size-4" />} disabled={busy === u.id}
                        onClick={() => void act(u, 'reject')}>{u.status === 'APPROVED' ? 'Revoke' : 'Reject'}</Button>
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
