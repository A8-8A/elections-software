import { Link } from 'react-router-dom'
import { motion } from 'framer-motion'
import { Bar, BarChart, CartesianGrid, Cell, ResponsiveContainer, Tooltip, XAxis, YAxis } from 'recharts'
import { ArrowRight, CalendarDays, Crown, MessageSquareText, PhoneCall, RefreshCw, TrendingUp, Users, Vote, Wallet } from 'lucide-react'
import type { ReactNode } from 'react'
import { Button, Card, Spinner } from '../../components/ui'
import { AXIS, ChartTooltip, GRID, Legend, OUTCOME_COLORS, SERIES } from '../../components/charts'
import { useApi } from '../../lib/useApi'
import { fmtMoney, fmtNum, fmtShortDate, timeAgo } from '../../lib/format'
import type { FinanceSummary, Stats } from '../../lib/types'
import { PageHeader } from './AdminLayout'

function Kpi({ label, value, icon, hint, accent, delay = 0 }: { label: string; value: number; icon: ReactNode; hint?: ReactNode; accent?: boolean; delay?: number }) {
  return (
    <motion.div className="h-full" initial={{ opacity: 0, y: 8 }} animate={{ opacity: 1, y: 0 }} transition={{ delay }}>
      <Card className={`p-4 sm:p-5 h-full relative overflow-hidden ${accent ? 'border-brand/40 flex flex-col justify-center' : ''}`}>
        {accent && <><div className="absolute inset-x-0 top-0 h-1 bg-gradient-to-r from-brand to-brand-cyan" /><div className="absolute -bottom-16 -right-12 size-48 rounded-full bg-brand-cyan/25 blur-3xl" /></>}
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
  const { data: money, reload: reloadMoney } = useApi<FinanceSummary>('/api/admin/finance/summary', { pollMs: 60000 })

  if (!s) {
    return <div className="py-32 grid place-items-center">{loading ? <Spinner className="size-8" /> : <p className="text-ink-2">Could not load statistics.</p>}</div>
  }

  const maxTop = Math.max(1, ...s.topPromoters.map((p) => p.votes))
  const majors = s.byMajor.slice(0, 10)
  const confirmed = s.byOutcome.find((o) => o.key === 'CONFIRMED')?.value ?? 0

  return (
    <>
      <PageHeader
        title="Overview"
        subtitle="Live campaign statistics. Each phone number is one voter. Refreshes every 30 seconds."
        actions={<Button variant="secondary" size="sm" icon={<RefreshCw className="size-4" />} onClick={() => { void reload(); void reloadMoney() }}>Refresh</Button>}
      />

      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3 sm:gap-4">
        <div className="col-span-2 lg:row-span-2">
          <Kpi accent label="Votes secured" value={s.uniqueVotes} icon={<Vote className="size-5" />}
            hint={<>{fmtNum(confirmed)} confirmed on their latest follow-up</>} />
        </div>
        <Kpi label="Today" value={s.votesToday} icon={<CalendarDays className="size-4" />} delay={0.05} />
        <Kpi label="Last 7 days" value={s.votesLast7Days} icon={<TrendingUp className="size-4" />} delay={0.1} />
        <Kpi label="Active promoters" value={s.activePromoters} icon={<Users className="size-4" />} hint={`of ${s.approvedPromoters} signed up`} delay={0.15} />
        <Kpi label="Followed up" value={s.followedUp} icon={<PhoneCall className="size-4" />}
          hint={`${s.uniqueVotes ? Math.round((s.followedUp / s.uniqueVotes) * 100) : 0}% of voters`} delay={0.2} />
      </div>

      <div className="grid xl:grid-cols-3 gap-4 mt-4">
        <div className="xl:col-span-2">
          <ChartCard title="Activity over time" subtitle="New voters and follow-ups per day"
            right={<Legend items={[{ label: 'New voters', color: SERIES.counted }, { label: 'Follow-ups', color: SERIES.secondary }]} />}>
            <div className="h-72">
              <ResponsiveContainer width="100%" height="100%">
                <BarChart data={s.timeline} margin={{ left: -20, right: 4, top: 4 }} barCategoryGap="20%" barGap={2}>
                  <CartesianGrid {...GRID} />
                  <XAxis dataKey="date" {...AXIS} tickFormatter={fmtShortDate} minTickGap={24} />
                  <YAxis {...AXIS} allowDecimals={false} />
                  <Tooltip cursor={{ fill: 'rgba(31,143,208,0.06)' }} content={<ChartTooltip labelFormatter={(l) => fmtShortDate(String(l))} />} />
                  <Bar dataKey="votes" name="New voters" fill={SERIES.counted} radius={[4, 4, 0, 0]} />
                  <Bar dataKey="followUps" name="Follow-ups" fill={SERIES.secondary} radius={[4, 4, 0, 0]} />
                </BarChart>
              </ResponsiveContainer>
            </div>
          </ChartCard>
        </div>

        <ChartCard title="Top promoters" subtitle="By voters brought"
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
                  <p className="ml-8 text-[11px] text-ink-3 mt-1">{p.confirmed} confirmed · last active {timeAgo(p.lastActivity)}</p>
                </li>
              ))}
            </ul>
          )}
        </ChartCard>

        <ChartCard title="Status" subtitle="Outcome of each voter's latest follow-up">
          <div className="h-72">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={s.byOutcome} layout="vertical" margin={{ left: 8, right: 16 }} barCategoryGap="22%">
                <CartesianGrid {...GRID} vertical horizontal={false} />
                <XAxis type="number" {...AXIS} allowDecimals={false} />
                <YAxis type="category" dataKey="label" {...AXIS} width={104} tick={{ fill: '#3f5761', fontSize: 12 }} />
                <Tooltip cursor={{ fill: 'rgba(31,143,208,0.06)' }} content={<ChartTooltip />} />
                <Bar dataKey="value" name="Voters" radius={[0, 4, 4, 0]}>
                  {s.byOutcome.map((o) => <Cell key={o.key} fill={OUTCOME_COLORS[o.key] ?? SERIES.counted} />)}
                </Bar>
              </BarChart>
            </ResponsiveContainer>
          </div>
        </ChartCard>

        <ChartCard title="By major" subtitle={s.byMajor.length > 10 ? 'Top 10 majors as typed by promoters' : 'As typed by promoters'}>
          <div className="h-72">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={majors} layout="vertical" margin={{ left: 8, right: 16 }} barCategoryGap="22%">
                <CartesianGrid {...GRID} vertical horizontal={false} />
                <XAxis type="number" {...AXIS} allowDecimals={false} />
                <YAxis type="category" dataKey="label" {...AXIS} width={104} tick={{ fill: '#3f5761', fontSize: 12 }} />
                <Tooltip cursor={{ fill: 'rgba(31,143,208,0.06)' }} content={<ChartTooltip />} />
                <Bar dataKey="value" name="Voters" fill={SERIES.counted} radius={[0, 4, 4, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </ChartCard>

        <ChartCard title="By year of study" subtitle="Voters">
          <div className="h-72">
            <ResponsiveContainer width="100%" height="100%">
              <BarChart data={s.byYear} margin={{ left: -20, right: 4, top: 16 }} barCategoryGap="28%">
                <CartesianGrid {...GRID} />
                <XAxis dataKey="label" {...AXIS} tick={{ fill: '#3f5761', fontSize: 12 }} />
                <YAxis {...AXIS} allowDecimals={false} />
                <Tooltip cursor={{ fill: 'rgba(31,143,208,0.06)' }} content={<ChartTooltip />} />
                <Bar dataKey="value" name="Voters" fill={SERIES.counted} radius={[4, 4, 0, 0]} />
              </BarChart>
            </ResponsiveContainer>
          </div>
        </ChartCard>

        <Card className="p-5 flex flex-col justify-between">
          <div>
            <MessageSquareText className="size-5 text-ink-3" />
            <p className="text-3xl font-semibold mt-3 tabular-nums">{fmtNum(s.withNotes)}</p>
            <p className="text-sm text-ink-2">voters have notes from follow-ups</p>
          </div>
          <Link to="/admin/votes?withNotes=1" className="mt-6 inline-flex items-center gap-1.5 text-sm text-accent hover:underline">
            Read notes <ArrowRight className="size-4" />
          </Link>
        </Card>

        <Card className="p-5 xl:col-span-2">
          <div className="flex items-start justify-between gap-3">
            <div>
              <h3 className="font-medium flex items-center gap-2"><Wallet className="size-4 text-ink-3" />Money</h3>
              <p className="text-xs text-ink-3 mt-0.5">Sponsorships in, expenses out. USD and LBP are kept separate.</p>
            </div>
            <Link to="/admin/expenses" className="text-xs text-accent hover:underline whitespace-nowrap">Details</Link>
          </div>
          {!money ? (
            <div className="py-8 grid place-items-center"><Spinner /></div>
          ) : (
            <div className="grid sm:grid-cols-2 gap-3 mt-4">
              {money.currencies.map((c) => (
                <div key={c.currency} className="rounded-xl border border-line bg-surface-2/60 p-4">
                  <p className="text-xs uppercase tracking-wide text-ink-3">{c.currency} balance</p>
                  <p className={`text-2xl font-semibold tabular-nums mt-1 ${Number(c.balance) < 0 ? 'text-red-700' : ''}`}>{fmtMoney(c.balance, c.currency)}</p>
                  <p className="text-xs text-ink-3 mt-1">{fmtMoney(c.received, c.currency)} received · {fmtMoney(c.spent, c.currency)} spent</p>
                </div>
              ))}
              <p className="text-xs text-ink-3 sm:col-span-2">
                {money.sponsors} sponsor{money.sponsors === 1 ? '' : 's'} · {money.equipment} equipment item{money.equipment === 1 ? '' : 's'} · {money.checkedOut} checked out
                {money.overdue > 0 && <span className="text-red-700"> · {money.overdue} overdue</span>}
              </p>
            </div>
          )}
        </Card>
      </div>
    </>
  )
}
