import { useEffect, useMemo, useState } from 'react'
import { useSearchParams } from 'react-router-dom'
import { AnimatePresence, motion } from 'framer-motion'
import { ChevronLeft, ChevronRight, Copy, Download, MessageSquareText, Search, Trash2, X } from 'lucide-react'
import { toast } from 'sonner'
import { Badge, Button, Card, EmptyState, Input, Select, Spinner } from '../../components/ui'
import { api, download, errorMessage } from '../../lib/api'
import { fmtDateTime } from '../../lib/format'
import { useApi } from '../../lib/useApi'
import { MAJORS, YEARS, majorLabel, yearLabel, type LeaderboardEntry, type Page, type VoterView } from '../../lib/types'
import { PageHeader } from './AdminLayout'

const PAGE_SIZE = 25

export default function Votes() {
  const [params] = useSearchParams()
  const [q, setQ] = useState('')
  const [debouncedQ, setDebouncedQ] = useState('')
  const [status, setStatus] = useState(params.get('status') ?? 'all')
  const [year, setYear] = useState('')
  const [major, setMajor] = useState('')
  const [promoterId, setPromoterId] = useState(params.get('promoterId') ?? '')
  const [withComment, setWithComment] = useState(params.get('withComment') === '1')
  const [sort, setSort] = useState('newest')
  const [page, setPage] = useState(0)
  const [selected, setSelected] = useState<VoterView | null>(null)
  const [exporting, setExporting] = useState(false)

  useEffect(() => {
    const t = setTimeout(() => setDebouncedQ(q), 250)
    return () => clearTimeout(t)
  }, [q])
  useEffect(() => setPage(0), [debouncedQ, status, year, major, promoterId, withComment, sort])

  const path = useMemo(() => {
    const p = new URLSearchParams({ q: debouncedQ, status, sort, page: String(page), size: String(PAGE_SIZE) })
    if (year) p.set('year', year)
    if (major) p.set('major', major)
    if (promoterId) p.set('promoterId', promoterId)
    if (withComment) p.set('withComment', 'true')
    return `/api/admin/voters?${p}`
  }, [debouncedQ, status, year, major, promoterId, withComment, sort, page])

  const { data, loading, reload } = useApi<Page<VoterView>>(path)
  const { data: promoters } = useApi<LeaderboardEntry[]>('/api/admin/leaderboard')
  const pages = data ? Math.max(1, Math.ceil(data.total / PAGE_SIZE)) : 1
  const filtersActive = q || status !== 'all' || year || major || promoterId || withComment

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
    if (!confirm(`Delete the entry for ${v.fullName}? This cannot be undone.`)) return
    try {
      await api(`/api/admin/voters/${v.id}`, { method: 'DELETE' })
      toast.success('Entry deleted')
      setSelected(null)
      void reload()
    } catch (e) {
      toast.error(errorMessage(e))
    }
  }

  function clearFilters() {
    setQ(''); setStatus('all'); setYear(''); setMajor(''); setPromoterId(''); setWithComment(false)
  }

  return (
    <>
      <PageHeader
        title="Votes"
        subtitle="Search every entry, read comments and see who brought each voter."
        actions={<Button variant="secondary" size="sm" loading={exporting} icon={<Download className="size-4" />} onClick={exportXlsx}>Export Excel</Button>}
      />

      <Card className="p-3 sm:p-4 mb-4">
        <div className="flex flex-col 2xl:flex-row gap-3">
          <div className="relative flex-1 min-w-0 2xl:min-w-72">
            <Search className="size-4 text-ink-3 absolute left-3.5 top-1/2 -translate-y-1/2" />
            <Input value={q} onChange={(e) => setQ(e.target.value)} placeholder="Search name, phone, comment or promoter…" className="pl-10" />
          </div>
          <div className="grid grid-cols-2 sm:grid-cols-3 lg:flex lg:flex-wrap gap-2">
            <Select value={status} onChange={(e) => setStatus(e.target.value)} className="lg:w-36" aria-label="Status">
              <option value="all">All entries</option>
              <option value="counted">Counted only</option>
              <option value="duplicate">Duplicates only</option>
            </Select>
            <Select value={promoterId} onChange={(e) => setPromoterId(e.target.value)} className="lg:w-44" aria-label="Promoter">
              <option value="">All promoters</option>
              {promoters?.map((p) => <option key={p.promoterId} value={p.promoterId}>{p.name}</option>)}
            </Select>
            <Select value={year} onChange={(e) => setYear(e.target.value)} className="lg:w-32" aria-label="Year">
              <option value="">Any year</option>
              {YEARS.map((y) => <option key={y.value} value={y.value}>{y.label}</option>)}
            </Select>
            <Select value={major} onChange={(e) => setMajor(e.target.value)} className="lg:w-36" aria-label="Major">
              <option value="">Any major</option>
              {MAJORS.map((m) => <option key={m.value} value={m.value}>{m.label}</option>)}
            </Select>
            <Select value={sort} onChange={(e) => setSort(e.target.value)} className="lg:w-32" aria-label="Sort">
              <option value="newest">Newest</option>
              <option value="oldest">Oldest</option>
              <option value="name">Name A–Z</option>
              <option value="promoter">Promoter</option>
            </Select>
            <button onClick={() => setWithComment(!withComment)}
              className={`h-11 px-3 rounded-xl border text-sm flex items-center justify-center gap-1.5 cursor-pointer transition-colors ${withComment ? 'border-brand bg-brand/15 text-accent' : 'border-line bg-surface text-ink-2 hover:text-ink'}`}>
              <MessageSquareText className="size-4" />Comments
            </button>
          </div>
        </div>
        {filtersActive && (
          <div className="flex items-center justify-between mt-3 text-xs text-ink-3">
            <span>{data ? `${data.total} matching entr${data.total === 1 ? 'y' : 'ies'}` : ''}</span>
            <button onClick={clearFilters} className="flex items-center gap-1 hover:text-ink cursor-pointer"><X className="size-3" />Clear filters</button>
          </div>
        )}
      </Card>

      <Card className="overflow-hidden">
        {!data ? (
          <div className="py-24 grid place-items-center"><Spinner /></div>
        ) : data.items.length === 0 ? (
          <EmptyState icon={<Search className="size-5" />} title="No entries found" text={filtersActive ? 'Try adjusting your search or filters.' : 'Entries will appear here as promoters add them.'} />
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
                        {v.comment && <MessageSquareText className="size-3.5 text-accent shrink-0" aria-label="Has comment" />}
                      </div>
                      {v.comment && <p className="text-xs text-ink-3 truncate max-w-64">{v.comment}</p>}
                    </td>
                    <td className="px-4 py-3 tabular-nums text-ink-2 whitespace-nowrap">{v.phone}</td>
                    <td className="px-4 py-3 text-ink-2 hidden md:table-cell">{yearLabel(v.yearOfStudy)}</td>
                    <td className="px-4 py-3 text-ink-2 hidden md:table-cell">{majorLabel(v.major)}</td>
                    <td className="px-4 py-3 whitespace-nowrap">{v.promoterName}</td>
                    <td className="px-4 py-3 text-ink-3 text-xs hidden xl:table-cell whitespace-nowrap">{fmtDateTime(v.createdAt)}</td>
                    <td className="px-4 py-3">
                      {v.duplicate ? <Badge tone="warn"><Copy className="size-3" />Duplicate</Badge> : <Badge tone="good">Counted</Badge>}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
        {data && data.total > PAGE_SIZE && (
          <div className="flex items-center justify-between px-4 py-3 border-t border-line text-sm">
            <span className="text-ink-3 text-xs">Page {page + 1} of {pages} · {data.total} entries</span>
            <div className="flex gap-2">
              <Button variant="secondary" size="sm" disabled={page === 0} onClick={() => setPage(page - 1)} icon={<ChevronLeft className="size-4" />}>Prev</Button>
              <Button variant="secondary" size="sm" disabled={page + 1 >= pages} onClick={() => setPage(page + 1)}>Next<ChevronRight className="size-4" /></Button>
            </div>
          </div>
        )}
      </Card>

      <AnimatePresence>
        {selected && <VoterDrawer voter={selected} onClose={() => setSelected(null)} onDelete={() => void remove(selected)} />}
      </AnimatePresence>
    </>
  )
}

function VoterDrawer({ voter: v, onClose, onDelete }: { voter: VoterView; onClose: () => void; onDelete: () => void }) {
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => e.key === 'Escape' && onClose()
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [onClose])

  const rows: [string, React.ReactNode][] = [
    ['Phone', v.phone],
    ['Year of study', yearLabel(v.yearOfStudy)],
    ['Major', majorLabel(v.major)],
    ['Brought by', <>{v.promoterName}{v.promoterEmail && <span className="block text-xs text-ink-3">{v.promoterEmail}</span>}{v.promoterPhone && <span className="block text-xs text-ink-3">{v.promoterPhone}</span>}</>],
    ['Source', v.source === 'IMPORT' ? 'Spreadsheet import' : 'Promoter form'],
    ['Added', fmtDateTime(v.createdAt)],
  ]

  return (
    <>
      <motion.div className="fixed inset-0 bg-slate-900/30 backdrop-blur-sm z-40" initial={{ opacity: 0 }} animate={{ opacity: 1 }} exit={{ opacity: 0 }} onClick={onClose} />
      <motion.aside role="dialog" aria-label="Entry details"
        className="fixed right-0 top-0 bottom-0 w-full sm:w-[420px] bg-surface border-l border-line z-50 flex flex-col"
        initial={{ x: '100%' }} animate={{ x: 0 }} exit={{ x: '100%' }} transition={{ type: 'spring', stiffness: 320, damping: 34 }}>
        <div className="flex items-center justify-between px-5 h-16 border-b border-line">
          <h2 className="font-semibold truncate">{v.fullName}</h2>
          <button onClick={onClose} className="text-ink-3 hover:text-ink cursor-pointer" aria-label="Close"><X className="size-5" /></button>
        </div>
        <div className="flex-1 overflow-y-auto p-5 space-y-5 scrollbar-thin">
          {v.duplicate ? (
            <div className="rounded-xl border border-warn/30 bg-warn/10 p-3 text-sm">
              <p className="font-medium text-amber-800 flex items-center gap-1.5"><Copy className="size-4" />Duplicate entry</p>
              <p className="text-ink-2 mt-1">This number was first added by <b className="text-ink">{v.originalPromoterName}</b>. It is not counted for {v.promoterName}.</p>
            </div>
          ) : v.duplicateGroupSize > 1 ? (
            <div className="rounded-xl border border-series-1/30 bg-series-1/10 p-3 text-sm text-ink-2">
              Counted entry. This number was also submitted {v.duplicateGroupSize - 1} more time{v.duplicateGroupSize > 2 ? 's' : ''}.
            </div>
          ) : null}
          <dl className="space-y-3">
            {rows.map(([k, val]) => (
              <div key={k} className="grid grid-cols-[120px_1fr] gap-3 text-sm">
                <dt className="text-ink-3">{k}</dt>
                <dd>{val}</dd>
              </div>
            ))}
          </dl>
          <div>
            <p className="text-xs uppercase tracking-wide text-ink-3 mb-2">Comment</p>
            {v.comment ? (
              <p className="text-sm leading-relaxed whitespace-pre-wrap rounded-xl bg-surface-2 border border-line p-3">{v.comment}</p>
            ) : (
              <p className="text-sm text-ink-3">No comment.</p>
            )}
          </div>
        </div>
        <div className="p-5 border-t border-line">
          <Button variant="danger" className="w-full" icon={<Trash2 className="size-4" />} onClick={onDelete}>Delete entry</Button>
        </div>
      </motion.aside>
    </>
  )
}
