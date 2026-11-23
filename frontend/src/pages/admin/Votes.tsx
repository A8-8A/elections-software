import { useEffect, useMemo, useState } from 'react'
import { useSearchParams } from 'react-router-dom'
import { AnimatePresence } from 'framer-motion'
import { ChevronLeft, ChevronRight, Download, MessageSquareText, Search, Trash2, X } from 'lucide-react'
import { toast } from 'sonner'
import { Button, Card, EmptyState, Input, Select, Spinner } from '../../components/ui'
import { Drawer } from '../../components/Drawer'
import { FollowUpPanel, OutcomeBadge } from '../../components/FollowUps'
import { api, download, errorMessage } from '../../lib/api'
import { fmtDateTime } from '../../lib/format'
import { useApi } from '../../lib/useApi'
import { OUTCOMES, YEARS, outcomeLabel, yearLabel, type LeaderboardEntry, type Page, type Stats, type VoterView } from '../../lib/types'
import { PageHeader } from './AdminLayout'

const PAGE_SIZE = 25

export default function Votes() {
  const [params] = useSearchParams()
  const [q, setQ] = useState('')
  const [debouncedQ, setDebouncedQ] = useState('')
  const [outcome, setOutcome] = useState(params.get('outcome') ?? '')
  const [year, setYear] = useState('')
  const [major, setMajor] = useState('')
  const [promoterId, setPromoterId] = useState(params.get('promoterId') ?? '')
  const [withNotes, setWithNotes] = useState(params.get('withNotes') === '1')
  const [sort, setSort] = useState('newest')
  const [page, setPage] = useState(0)
  const [selected, setSelected] = useState<VoterView | null>(null)
  const [exporting, setExporting] = useState(false)

  useEffect(() => {
    const t = setTimeout(() => setDebouncedQ(q), 250)
    return () => clearTimeout(t)
  }, [q])
  useEffect(() => setPage(0), [debouncedQ, outcome, year, major, promoterId, withNotes, sort])

  const path = useMemo(() => {
    const p = new URLSearchParams({ q: debouncedQ, outcome, sort, page: String(page), size: String(PAGE_SIZE) })
    if (year) p.set('year', year)
    if (major) p.set('major', major)
    if (promoterId) p.set('promoterId', promoterId)
    if (withNotes) p.set('withNotes', 'true')
    return `/api/admin/voters?${p}`
  }, [debouncedQ, outcome, year, major, promoterId, withNotes, sort, page])

  const { data, loading, reload } = useApi<Page<VoterView>>(path)
  const { data: promoters } = useApi<LeaderboardEntry[]>('/api/admin/leaderboard')
  const { data: stats } = useApi<Stats>('/api/admin/stats')
  const pages = data ? Math.max(1, Math.ceil(data.total / PAGE_SIZE)) : 1
  const filtersActive = q || outcome || year || major || promoterId || withNotes

  async function exportXlsx() {
    setExporting(true)
    try {
      await download('/api/admin/export', 'votes.xlsx')
    } catch (e) {
      toast.error(errorMessage(e))
    } finally {
      setExporting(false)
    }
  }

  async function remove(v: VoterView) {
    if (!confirm(`Delete ${v.fullName} and their follow-ups? This cannot be undone.`)) return
    try {
      await api(`/api/admin/voters/${v.id}`, { method: 'DELETE' })
      toast.success('Voter deleted')
      setSelected(null)
      void reload()
    } catch (e) {
      toast.error(errorMessage(e))
    }
  }

  function clearFilters() {
    setQ(''); setOutcome(''); setYear(''); setMajor(''); setPromoterId(''); setWithNotes(false)
  }

  return (
    <>
      <PageHeader
        title="Votes"
        subtitle="Every voter once, who brought them, and their follow-ups. Status is the outcome of the latest follow-up."
        actions={<Button variant="secondary" size="sm" loading={exporting} icon={<Download className="size-4" />} onClick={exportXlsx}>Export Excel</Button>}
      />

      <Card className="p-3 sm:p-4 mb-4">
        <div className="flex flex-col 2xl:flex-row gap-3">
          <div className="relative flex-1 min-w-0 2xl:min-w-72">
            <Search className="size-4 text-ink-3 absolute left-3.5 top-1/2 -translate-y-1/2" />
            <Input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search name, phone, major, notes or promoter…" className="pl-10" />
          </div>
          <div className="grid grid-cols-2 sm:grid-cols-3 lg:flex lg:flex-wrap gap-2">
            <Select value={outcome} onChange={(e) => setOutcome(e.target.value)} className="lg:w-40" aria-label="Status">
              <option value="">Any status</option>
              {OUTCOMES.map((o) => <option key={o.value} value={o.value}>{o.label}</option>)}
              <option value="NONE">Not followed up</option>
            </Select>
            <Select value={promoterId} onChange={(e) => setPromoterId(e.target.value)} className="lg:w-44" aria-label="Promoter">
              <option value="">All promoters</option>
              {promoters?.map((p) => <option key={p.promoterId} value={p.promoterId}>{p.name}</option>)}
            </Select>
            <Select value={year} onChange={(e) => setYear(e.target.value)} className="lg:w-32" aria-label="Year">
              <option value="">Any year</option>
              {YEARS.map((y) => <option key={y.value} value={y.value}>{y.label}</option>)}
            </Select>
            <Select value={major} onChange={(e) => setMajor(e.target.value)} className="lg:w-44" aria-label="Major">
              <option value="">Any major</option>
              {stats?.byMajor.map((m) => <option key={m.key} value={m.key}>{m.label} ({m.value})</option>)}
            </Select>
            <Select value={sort} onChange={(e) => setSort(e.target.value)} className="lg:w-40" aria-label="Sort">
              <option value="newest">Newest</option>
              <option value="oldest">Oldest</option>
              <option value="name">Name A–Z</option>
              <option value="promoter">Promoter</option>
              <option value="followup">Latest follow-up</option>
            </Select>
            <button onClick={() => setWithNotes(!withNotes)}
              className={`h-11 px-3 rounded-xl border text-sm flex items-center justify-center gap-1.5 cursor-pointer transition-colors ${withNotes ? 'border-brand bg-brand/15 text-accent' : 'border-line bg-surface text-ink-2 hover:text-ink'}`}>
              <MessageSquareText className="size-4" />Notes
            </button>
          </div>
        </div>
        {filtersActive && (
          <div className="flex items-center justify-between mt-3 text-xs text-ink-3">
            <span>{data ? `${data.total} matching voter${data.total === 1 ? '' : 's'}` : ''}</span>
            <button onClick={clearFilters} className="flex items-center gap-1 hover:text-ink cursor-pointer"><X className="size-3" />Clear filters</button>
          </div>
        )}
      </Card>

      <Card className="overflow-hidden">
        {!data ? (
          <div className="py-24 grid place-items-center"><Spinner /></div>
        ) : data.items.length === 0 ? (
          <EmptyState icon={<Search className="size-5" />} title="No voters found" text={filtersActive ? 'Try adjusting your search or filters.' : 'Voters will appear here as promoters add them.'} />
        ) : (
          <div className={`overflow-x-auto scrollbar-thin transition-opacity ${loading ? 'opacity-60' : ''}`}>
            <table className="w-full text-sm">
              <thead>
                <tr className="text-left text-[11px] uppercase tracking-wide text-ink-3 border-b border-line">
                  <th className="px-4 py-3 font-medium">Voter</th>
                  <th className="px-4 py-3 font-medium">Phone</th>
                  <th className="px-4 py-3 font-medium hidden md:table-cell">Year</th>
                  <th className="px-4 py-3 font-medium hidden md:table-cell">Major</th>
                  <th className="px-4 py-3 font-medium">Brought by</th>
                  <th className="px-4 py-3 font-medium hidden xl:table-cell">Added</th>
                  <th className="px-4 py-3 font-medium">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-line/70">
                {data.items.map((v) => (
                  <tr key={v.id} onClick={() => setSelected(v)} className="hover:bg-surface-2/60 cursor-pointer transition-colors">
                    <td className="px-4 py-3">
                      <div className="font-medium flex items-center gap-1.5">
                        {v.fullName}
                        {v.latestNote && <MessageSquareText className="size-3.5 text-accent shrink-0" aria-label="Has notes" />}
                      </div>
                      {v.latestNote && <p className="text-xs text-ink-3 truncate max-w-64">{v.latestNote}</p>}
                    </td>
                    <td className="px-4 py-3 tabular-nums text-ink-2 whitespace-nowrap">{v.phone}</td>
                    <td className="px-4 py-3 text-ink-2 hidden md:table-cell">{yearLabel(v.yearOfStudy)}</td>
                    <td className="px-4 py-3 text-ink-2 hidden md:table-cell">{v.major ?? <span className="text-ink-3">Unknown</span>}</td>
                    <td className="px-4 py-3 whitespace-nowrap">{v.promoterName}</td>
                    <td className="px-4 py-3 text-ink-3 text-xs hidden xl:table-cell whitespace-nowrap">{fmtDateTime(v.createdAt)}</td>
                    <td className="px-4 py-3">
                      <OutcomeBadge outcome={v.latestOutcome} />
                      {v.followUpCount > 0 && <span className="block text-[11px] text-ink-3 mt-0.5">{v.followUpCount} follow-up{v.followUpCount > 1 ? 's' : ''}</span>}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
        {data && data.total > PAGE_SIZE && (
          <div className="flex items-center justify-between px-4 py-3 border-t border-line text-sm">
            <span className="text-ink-3 text-xs">Page {page + 1} of {pages} · {data.total} voters</span>
            <div className="flex gap-2">
              <Button variant="secondary" size="sm" disabled={page === 0} onClick={() => setPage(page - 1)} icon={<ChevronLeft className="size-4" />}>Prev</Button>
              <Button variant="secondary" size="sm" disabled={page + 1 >= pages} onClick={() => setPage(page + 1)}>Next<ChevronRight className="size-4" /></Button>
            </div>
          </div>
        )}
      </Card>

      <AnimatePresence>
        {selected && <VoterDrawer voter={selected} onClose={() => setSelected(null)} onDelete={() => void remove(selected)} onFollowUp={() => void reload()} />}
      </AnimatePresence>
    </>
  )
}

function VoterDrawer({ voter: v, onClose, onDelete, onFollowUp }: { voter: VoterView; onClose: () => void; onDelete: () => void; onFollowUp: () => void }) {
  const rows: [string, React.ReactNode][] = [
    ['Phone', v.phone],
    ['Year of study', yearLabel(v.yearOfStudy)],
    ['Major', v.major ?? 'Unknown'],
    ['Brought by', <>{v.promoterName}{v.promoterEmail && <span className="block text-xs text-ink-3">{v.promoterEmail}</span>}{v.promoterPhone && <span className="block text-xs text-ink-3">{v.promoterPhone}</span>}</>],
    ['Source', v.source === 'IMPORT' ? 'Spreadsheet import' : 'Promoter form'],
    ['Added', fmtDateTime(v.createdAt)],
  ]

  return (
    <Drawer title={v.fullName} subtitle={`Status: ${outcomeLabel(v.latestOutcome)}`} onClose={onClose}
      footer={<Button variant="danger" className="w-full" icon={<Trash2 className="size-4" />} onClick={onDelete}>Delete voter</Button>}>
      <dl className="space-y-3">
        {rows.map(([k, val]) => (
          <div key={k} className="grid grid-cols-[120px_1fr] gap-3 text-sm">
            <dt className="text-ink-3">{k}</dt>
            <dd>{val}</dd>
          </div>
        ))}
      </dl>
      <FollowUpPanel base={`/api/admin/voters/${v.id}`} onAdded={onFollowUp} />
    </Drawer>
  )
}
