import { NavLink, Outlet } from 'react-router-dom'
import clsx from 'clsx'
import { BarChart3, Copy, FileSpreadsheet, LayoutDashboard, LogOut, Trophy, UserCheck, Vote } from 'lucide-react'
import { useAuth } from '../../lib/auth'
import { useApi } from '../../lib/useApi'
import type { UserView } from '../../lib/types'
import { Logo } from '../../components/ui'

const NAV = [
  { to: '/admin', label: 'Overview', icon: LayoutDashboard, end: true },
  { to: '/admin/votes', label: 'Votes', icon: Vote },
  { to: '/admin/duplicates', label: 'Duplicates', icon: Copy },
  { to: '/admin/leaderboard', label: 'Leaderboard', icon: Trophy },
  { to: '/admin/promoters', label: 'Promoters', icon: UserCheck, badge: 'pending' as const },
  { to: '/admin/data', label: 'Import & Export', icon: FileSpreadsheet },
]

export default function AdminLayout() {
  const { user, logout } = useAuth()
  const { data: pending } = useApi<UserView[]>('/api/admin/users?status=PENDING', { pollMs: 30000 })
  const pendingCount = pending?.filter((u) => u.emailVerified).length ?? 0

  return (
    <div className="min-h-screen bg-mesh lg:grid lg:grid-cols-[248px_1fr]">
      <aside className="hidden lg:flex flex-col bg-ink text-white sticky top-0 h-screen p-4 relative overflow-hidden">
        <div className="absolute -bottom-24 -left-24 size-72 rounded-full bg-brand/20 blur-3xl pointer-events-none" />
        <Logo variant="dark" subtitle className="px-2 py-2" />
        <p className="px-2 mt-2 text-[11px] uppercase tracking-wider text-white/45 flex items-center gap-1.5"><BarChart3 className="size-3" />Admin console</p>
        <nav className="mt-6 space-y-1 flex-1 relative">
          {NAV.map((item) => (
            <NavLink key={item.to} to={item.to} end={item.end}
              className={({ isActive }) => clsx(
                'relative flex items-center gap-3 rounded-xl px-3 h-10 text-sm transition-colors',
                isActive ? 'bg-white/10 text-white' : 'text-white/60 hover:text-white hover:bg-white/5',
              )}>
              {({ isActive }) => (
                <>
                  {isActive && <span className="absolute left-0 top-2 bottom-2 w-1 rounded-full bg-gradient-to-b from-brand-cyan to-brand" />}
                  <item.icon className={clsx('size-4', isActive && 'text-brand')} />
                  <span className="flex-1">{item.label}</span>
                  {item.badge && pendingCount > 0 && (
                    <span className="min-w-5 h-5 px-1.5 rounded-full bg-brand text-ink text-[11px] font-semibold grid place-items-center">{pendingCount}</span>
                  )}
                </>
              )}
            </NavLink>
          ))}
        </nav>
        <div className="border-t border-white/10 pt-4 px-2 relative">
          <p className="text-sm font-medium truncate">{user?.displayName}</p>
          <p className="text-xs text-white/50 truncate">{user?.email}</p>
          <button onClick={() => void logout()} className="mt-3 text-sm text-white/70 hover:text-white flex items-center gap-2 cursor-pointer">
            <LogOut className="size-4" />Sign out
          </button>
        </div>
      </aside>

      <div className="min-w-0">
        <header className="lg:hidden sticky top-0 z-30 bg-ink text-white">
          <div className="flex items-center justify-between px-4 h-14">
            <Logo variant="dark" />
            <button onClick={() => void logout()} className="text-white/70 cursor-pointer" aria-label="Sign out"><LogOut className="size-5" /></button>
          </div>
          <nav className="flex gap-1 overflow-x-auto px-3 pb-2 scrollbar-thin">
            {NAV.map((item) => (
              <NavLink key={item.to} to={item.to} end={item.end}
                className={({ isActive }) => clsx('flex items-center gap-1.5 rounded-lg px-3 h-8 text-xs whitespace-nowrap',
                  isActive ? 'bg-brand text-ink font-medium' : 'text-white/65')}>
                <item.icon className="size-3.5" />{item.label}
                {item.badge && pendingCount > 0 && <span className="ml-0.5 rounded-full bg-warn text-ink px-1.5 text-[10px] font-semibold">{pendingCount}</span>}
              </NavLink>
            ))}
          </nav>
        </header>
        <main className="p-4 sm:p-6 lg:p-8 max-w-[1400px] mx-auto">
          <Outlet />
        </main>
      </div>
    </div>
  )
}

export function PageHeader({ title, subtitle, actions }: { title: string; subtitle?: string; actions?: React.ReactNode }) {
  return (
    <div className="flex flex-col sm:flex-row sm:items-end justify-between gap-4 mb-6">
      <div>
        <h1 className="text-2xl font-semibold tracking-tight">{title}</h1>
        {subtitle && <p className="text-sm text-ink-2 mt-1">{subtitle}</p>}
      </div>
      {actions && <div className="flex flex-wrap gap-2">{actions}</div>}
    </div>
  )
}
