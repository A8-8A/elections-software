import { useMemo, useState } from 'react'
import { motion } from 'framer-motion'
import { CheckCircle2, Copy, Phone, Search } from 'lucide-react'
import { Badge, Card, EmptyState, Input, Spinner } from '../../components/ui'
import { fmtDateTime, phoneDigits } from '../../lib/format'
import { useApi } from '../../lib/useApi'
import type { DuplicateGroup } from '../../lib/types'
import { PageHeader } from './AdminLayout'

export default function Duplicates() {
  const { data } = useApi<DuplicateGroup[]>('/api/admin/duplicates', { pollMs: 60000 })
  const [q, setQ] = useState('')

  const filtered = useMemo(() => {
    const needle = q.trim().toLowerCase()
    if (!data || !needle) return data
    const digits = phoneDigits(needle)
    return data.filter((g) => (digits && g.phoneNormalized.includes(digits)) ||
      g.entries.some((e) => e.fullName.toLowerCase().includes(needle) || e.promoterName.toLowerCase().includes(needle)))
  }, [data, q])

  const extra = data?.reduce((n, g) => n + g.entries.length - 1, 0) ?? 0

  return (
    <>
      <PageHeader
        title="Duplicates"
        subtitle="Numbers recorded more than once before duplicates were blocked. New duplicates are refused; for these older ones only the first submission counts."
      />
      {data && data.length > 0 && (
        <div className="grid grid-cols-2 gap-3 mb-4 max-w-md">
          <Card className="p-4"><p className="text-xs text-ink-3 uppercase tracking-wide">Repeated numbers</p><p className="text-2xl font-semibold mt-1">{data.length}</p></Card>
          <Card className="p-4"><p className="text-xs text-ink-3 uppercase tracking-wide">Extra entries</p><p className="text-2xl font-semibold mt-1">{extra}</p></Card>
        </div>
      )}
      <div className="relative mb-4 max-w-md">
        <Search className="size-4 text-ink-3 absolute left-3.5 top-1/2 -translate-y-1/2" />
        <Input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Filter by phone, voter or promoter…" className="pl-10" />
      </div>

      {!filtered ? (
        <div className="py-24 grid place-items-center"><Spinner /></div>
      ) : filtered.length === 0 ? (
        <Card><EmptyState icon={<CheckCircle2 className="size-5" />} title={q ? 'No matches' : 'No duplicates'} text={q ? undefined : 'Every phone number in the database is unique.'} /></Card>
      ) : (
        <div className="grid md:grid-cols-2 gap-4">
          {filtered.map((g, i) => (
            <motion.div key={g.phoneNormalized} initial={{ opacity: 0, y: 6 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: Math.min(i, 10) * 0.03 }}>
              <Card className="p-4">
                <div className="flex items-center justify-between mb-3">
                  <p className="flex items-center gap-2 font-medium tabular-nums"><Phone className="size-4 text-ink-3" />{g.entries[0].phone}</p>
                  <Badge tone="warn"><Copy className="size-3" />{g.entries.length}× submitted</Badge>
                </div>
                <ol className="space-y-2">
                  {g.entries.map((e) => (
                    <li key={e.id} className={`rounded-xl px-3 py-2.5 border text-sm ${e.duplicate ? 'border-line bg-surface-2/50' : 'border-good/25 bg-good/5'}`}>
                      <div className="flex items-center justify-between gap-2">
                        <span className="font-medium truncate">{e.fullName}</span>
                        {e.duplicate ? <Badge tone="warn">Duplicate</Badge> : <Badge tone="good">Counted</Badge>}
                      </div>
                      <div className="flex items-center justify-between gap-2 mt-1 text-xs text-ink-3">
                        <span>by <span className="text-ink-2">{e.promoterName}</span></span>
                        <span>{fmtDateTime(e.createdAt)}</span>
                      </div>
                    </li>
                  ))}
                </ol>
              </Card>
            </motion.div>
          ))}
        </div>
      )}
    </>
  )
}
