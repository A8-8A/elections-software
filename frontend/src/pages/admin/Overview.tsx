import { Link } from 'react-router-dom'
import { motion } from 'framer-motion'
import { Bar, BarChart, CartesianGrid, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts'
import { ArrowRight, CalendarDays, Copy, Crown, MessageSquareText, RefreshCw, TrendingUp, UserCheck, Users, Vote } from 'lucide-react'
import type { ReactNode } from 'react'
import { Button, Card, Spinner } from '../../components/ui'
import { AXIS, ChartTooltip, GRID, Legend, SERIES } from '../../components/charts'
import { useApi } from '../../lib/useApi'
import { fmtNum, fmtShortDate, timeAgo } from '../../lib/format'
import type { Stats } from '../../lib/types'
import { PageHeader } from './AdminLayout'

function Kpi({ label, value, icon, hint, accent, delay = 0 }: { label: string; value: number; icon: ReactNode; hint?: ReactNode; accent?: boolean; delay?: number }) {
  return (
    <motion.div className="h-full" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }} transition={{ delay }}>
      <Card className={`p-4 sm:p-5 h-full relative overflow-hidden ${accent ? 'border-brand/40 flex flex-col justify-center' : ''}`}>
        {accent && <><div className="absolute inset-x-0 top-0 h-1 bg-gradient-to-r from-brand to-brand-cyan" /><div className="absolute -bottom-16 -right-12 size-48 rounded-full bg-brand-cyan/25 blur-3xl" /><img src="/brand/tarbawi-mark.png" alt="" className="absolute right-5 bottom-5 size-20 opacity-15" /></>}
        <div className="flex items-center justify-between">
          <p className="text-xs uppercase tracking-wide text-ink-3">{label}</p>
          <span className="text-ink-3">{icon}</span>
        </div>
        <p className={`mt-2 font-semibold tabular-nums tracking-tight ${accent ? 'text-5xl sm:text-7xl text-accent' : 'text-3xl'}`}>{fmtNum(value)}</p>
        {hint && <p className="text-xs text-ink-3 mt-1">{hint}</p>}
      </Card>
    </motion.div>
  )
}

function ChartCard({ title, subtitle, children, right }: { title: string; subtitle?: string; children: ReactNode; right?: ReactNode }) {
  return (
    <Card className="p-4 sm:p-5">
      <div className="flex items-start justify-between gap-3 mb-4">
        <div>
          <h3 className="font-medium">{title}</h3>
          {subtitle && <p className="text-xs text-ink-3 mt-0.5">{subtitle}</p>}
        </div>
        {right}
      </div>
      {children}
    </Card>
  )
}

export default function Overview() {
  const { data: s, loading, reload } = useApi<Stats>('/api/admin/stats', { pollMs: 30000 })

  if (!s) {
    return <div className="py-32 grid place-items-center">{loading ? <Spinner className="size-8" /> : <p className="text-ink-2">Could not load statistics.</p>}</div>
  }

  const maxTop = Math.max(1, ...s.topPromoters.map((p) => p.votes))
  const majors = [...s.byMajor].sort((a, b) => b.value - a.value)

  return (
    <>
      <PageHeader
        title="Overview"
        subtitle="Live campaign statistics. Duplicates are excluded from vote counts. Refreshes every 30 seconds."
        actions={<Button variant="secondary" size="sm" icon={<RefreshCw className="size-4" />} onClick={() => void reload()}>Refresh</Button>}
      />

      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3 sm:gap-4">
        <div className="col-span-2 lg:row-span-2">
          <Kpi accent label="Votes secured" value={s.uniqueVotes} icon={<Vote className="size-5" />}
            hint={<>From {fmtNum(s.totalEntries)} total entries · {fmtNum(s.duplicateEntries)} duplicates filtered out</>} />
        </div>
        <Kpi label="Today" value={s.votesToday} icon={<CalendarDays className="size-4" />} delay={0.05} />
        <Kpi label="Last 7 days" value={s.votesLast7Days} icon={<TrendingUp className="size-4" />} delay={0.1} />
        <Kpi label="Active promoters" value={s.activePromoters} icon={<Users className="size-4" />} hint={`of ${s.approvedPromoters} approved`} delay={0.15} />
        <Kpi label="Duplicates" value={s.duplicateEntries} icon={<Copy className="size-4" />} hint={`${s.duplicateGroups} repeated numbers`} delay={0.2} />
      </div>

      {s.pendingApprovals > 0 && (
        <Link to="/admin/promoters" className="mt-4 flex items-center gap-3 rounded-2xl border border-warn/30 bg-warn/10 px-4 py-3 text-sm hover:bg-warn/15 transition-colors">
          <UserCheck className="size-4 text-amber-700" />
          <span><b>{s.pendingApprovals}</b> promoter{s.pendingApprovals > 1 ? 's are' : ' is'} waiting for approval</span>
          <ArrowRight className="size-4 ml-auto" />
        </Link>
      )}

      <div className="grid xl:grid-cols-3 gap-4 mt-4">
        <div className="xl:col-span-2">
          <ChartCard title="Votes over time" subtitle="Daily entries"
            right={<Legend items={[{ label: 'Counted', color: SERIES.counted }, { label: 'Duplicates', color: SERIES.duplicate }]} />}>
            <div className="h-72">
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={s.timeline} margin={{ left: -20, right: 4, top: 4 }} barCategoryGap="20%">
                  <CartesianGrid {...GRID} />
                  <XAxis dataKey="date" {...AXIS} tickFormatter={fmtShortDate} minTickGap={24} />
                  <YAxis {...AXIS} allowDecimals={false} />
                  <Tooltip cursor={{ fill: 'rgba(31,143,208,0.06)' }} content={<ChartTooltip labelFormatter={(l) => fmtShortDate(String(l))} />} />
                  <Bar dataKey="votes" name="Counted" stackId="a" fill={SERIES.counted} stroke="#ffffff" strokeWidth={1} />
                  <Bar dataKey="duplicates" name="Duplicates" stackId="a" fill={SERIES.duplicate} radius={[4, 4, 0, 0]} stroke="#ffffff" strokeWidth={1} />
                </BarChart>
              </ResponsiveContainer>
            </div>
          </ChartCard>
        </div>

        <ChartCard title="Top promoters" subtitle="By counted votes"
          right={<Link to="/admin/leaderboard" className="text-xs text-accent hover:underline">Full leaderboard</Link>}>
          {s.topPromoters.length === 0 ? (
            <p className="text-sm text-ink-3 py-8 text-center">No promoters yet.</p>
          ) : (
            <ul className="space-y-3.5">
              {s.topPromoters.map((p, i) => (
                <li key={p.promoterId}>
                  <div className="flex items-center gap-2 text-sm">
                    <span className={`size-6 rounded-lg grid place-items-center text-[11px] font-semibold ${i === 0 ? 'bg-amber-400/25 text-amber-700' : 'bg-surface-3 text-ink-2'}`}>
                      {i === 0 ? <Crown className="size-3.5" /> : p.rank}
                    </span>
                    <span className="truncate flex-1">{p.name}</span>
                    <span className="font-semibold tabular-nums">{p.votes}</span>
                  </div>
                  <div className="mt-1.5 ml-8 h-1.5 rounded-full bg-surface-3 overflow-hidden">
                    <motion.div className="h-full rounded-full" style={{ background: SERIES.counted }}
                      initial={{ width: 0 }} animate={{ width: `${(p.votes / maxTop) * 100}%` }} transition={{ duration: 0.6, delay: i * 0.05 }} />
                  </div>
                  <p className="ml-8 text-[11px] text-ink-3 mt-1">Last active {timeAgo(p.lastActivity)}</p>
                </li>
              ))}
            </ul>
          )}
        </ChartCard>

        <ChartCard title="By major" subtitle="Counted votes">
          <div className="h-72">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={majors} layout="vertical" margin={{ left: 8, right: 16 }} barCategoryGap="22%">
                <CartesianGrid {...GRID} vertical horizontal={false} />
                <XAxis type="number" {...AXIS} allowDecimals={false} />
                <YAxis type="category" dataKey="label" {...AXIS} width={92} tick={{ fill: '#3f5761', fontSize: 12 }} />
                <Tooltip cursor={{ fill: 'rgba(31,143,208,0.06)' }} content={<ChartTooltip />} />
                <Bar dataKey="value" name="Votes" fill={SERIES.counted} radius={[0, 4, 4, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </ChartCard>

        <ChartCard title="By year of study" subtitle="Counted votes">
          <div className="h-72">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={s.byYear} margin={{ left: -20, right: 4, top: 16 }} barCategoryGap="28%">
                <CartesianGrid {...GRID} />
                <XAxis dataKey="label" {...AXIS} tick={{ fill: '#3f5761', fontSize: 12 }} />
                <YAxis {...AXIS} allowDecimals={false} />
                <Tooltip cursor={{ fill: 'rgba(31,143,208,0.06)' }} content={<ChartTooltip />} />
                <Bar dataKey="value" name="Votes" fill={SERIES.counted} radius={[4, 4, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </ChartCard>

        <Card className="p-5 flex flex-col justify-between">
          <div>
            <MessageSquareText className="size-5 text-ink-3" />
            <p className="text-3xl font-semibold mt-3 tabular-nums">{fmtNum(s.withComments)}</p>
            <p className="text-sm text-ink-2">entries have comments from promoters</p>
          </div>
          <Link to="/admin/votes?withComment=1" className="mt-6 inline-flex items-center gap-1.5 text-sm text-accent hover:underline">
            Read comments <ArrowRight className="size-4" />
          </Link>
        </Card>
      </div>
    </>
  )
}
