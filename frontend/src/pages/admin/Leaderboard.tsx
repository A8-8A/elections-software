import { Link } from 'react-router-dom'
import { motion } from 'framer-motion'
import { Crown, Medal, Trophy } from 'lucide-react'
import { Card, EmptyState, Spinner } from '../../components/ui'
import { SERIES } from '../../components/charts'
import { timeAgo } from '../../lib/format'
import { useApi } from '../../lib/useApi'
import type { LeaderboardEntry } from '../../lib/types'
import { PageHeader } from './AdminLayout'

const PODIUM = [
  { ring: 'border-amber-400/60', glow: 'bg-amber-300/40', text: 'text-amber-600', icon: Crown, height: 'sm:pt-0' },
  { ring: 'border-slate-300', glow: 'bg-slate-300/40', text: 'text-slate-500', icon: Medal, height: 'sm:pt-8' },
  { ring: 'border-orange-300', glow: 'bg-orange-300/30', text: 'text-orange-600', icon: Medal, height: 'sm:pt-14' },
]

export default function Leaderboard() {
  const { data } = useApi<LeaderboardEntry[]>('/api/admin/leaderboard', { pollMs: 30000 })

  if (!data) return <div className="py-32 grid place-items-center"><Spinner className="size-8" /></div>

  const top = data.slice(0, 3)
  const max = Math.max(1, ...data.map((d) => d.votes))
  // Podium visual order: 2nd, 1st, 3rd
  const podiumOrder = [top[1], top[0], top[2]].map((e, i) => ({ e, style: PODIUM[[1, 0, 2][i]] })).filter((x) => x.e)

  return (
    <>
      <PageHeader title="Leaderboard" subtitle="Ranked by voters brought. Confirmed = the latest follow-up says they will vote." />
      {data.length === 0 ? (
        <Card><EmptyState icon={<Trophy className="size-5" />} title="No promoters yet" /></Card>
      ) : (
        <>
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4 items-start mb-6">
            {podiumOrder.map(({ e, style }, i) => (
              <motion.div key={e.promoterId} className={style.height} initial={{ opacity: 0, y: 20 }} animate={{ opacity: 1, y: 0 }} transition={{ delay: 0.1 * i, type: 'spring', stiffness: 200, damping: 20 }}>
                <Card className={`p-5 text-center relative overflow-hidden ${style.ring}`}>
                  <div className={`absolute -top-16 left-1/2 -translate-x-1/2 size-40 rounded-full blur-3xl ${style.glow}`} />
                  <style.icon className={`size-7 mx-auto ${style.text}`} />
                  <p className={`text-xs mt-2 font-semibold ${style.text}`}>#{e.rank}</p>
                  <p className="font-semibold mt-1 truncate">{e.name}</p>
                  <p className="text-4xl font-semibold mt-2 tabular-nums">{e.votes}</p>
                  <p className="text-xs text-ink-3">voters · {e.confirmed} confirmed</p>
                </Card>
              </motion.div>
            ))}
          </div>

          <Card className="overflow-hidden">
            <div className="overflow-x-auto scrollbar-thin">
              <table className="w-full text-sm">
                <thead>
                  <tr className="text-left text-[11px] uppercase tracking-wide text-ink-3 border-b border-line">
                    <th className="px-4 py-3 font-medium w-14">Rank</th>
                    <th className="px-4 py-3 font-medium">Promoter</th>
                    <th className="px-4 py-3 font-medium w-[35%] hidden md:table-cell">Progress</th>
                    <th className="px-4 py-3 font-medium text-right">Voters</th>
                    <th className="px-4 py-3 font-medium text-right">Confirmed</th>
                    <th className="px-4 py-3 font-medium text-right hidden sm:table-cell">Followed up</th>
                    <th className="px-4 py-3 font-medium text-right hidden sm:table-cell">Declined</th>
                    <th className="px-4 py-3 font-medium text-right hidden sm:table-cell">Last active</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-line/70">
                  {data.map((e) => (
                    <tr key={e.promoterId} className="hover:bg-surface-2/60">
                      <td className="px-4 py-3 font-semibold text-ink-2 tabular-nums">{e.rank}</td>
                      <td className="px-4 py-3">
                        <Link to={`/admin/votes?promoterId=${e.promoterId}`} className="font-medium hover:text-accent">{e.name}</Link>
                        {e.email && <p className="text-xs text-ink-3">{e.email}</p>}
                      </td>
                      <td className="px-4 py-3 hidden md:table-cell">
                        <div className="h-2 rounded-full bg-surface-3 overflow-hidden">
                          <motion.div className="h-full rounded-full" style={{ background: SERIES.counted }} initial={{ width: 0 }} animate={{ width: `${(e.votes / max) * 100}%` }} transition={{ duration: 0.6 }} />
                        </div>
                      </td>
                      <td className="px-4 py-3 text-right font-semibold tabular-nums">{e.votes}</td>
                      <td className="px-4 py-3 text-right tabular-nums">
                        <Link to={`/admin/votes?promoterId=${e.promoterId}&outcome=CONFIRMED`} className="text-green-700 hover:underline">{e.confirmed}</Link>
                      </td>
                      <td className="px-4 py-3 text-right tabular-nums text-ink-2 hidden sm:table-cell">{e.followedUp}</td>
                      <td className="px-4 py-3 text-right tabular-nums hidden sm:table-cell">
                        {e.declined > 0
                          ? <Link to={`/admin/votes?promoterId=${e.promoterId}&outcome=DECLINED`} className="text-red-700 hover:underline">{e.declined}</Link>
                          : <span className="text-ink-3">0</span>}
                      </td>
                      <td className="px-4 py-3 text-right text-ink-3 text-xs hidden sm:table-cell">{timeAgo(e.lastActivity)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </Card>
        </>
      )}
    </>
  )
}
