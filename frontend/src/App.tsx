import { lazy, Suspense, type ReactNode } from 'react'
import { Navigate, Route, Routes } from 'react-router-dom'
import { RequireRole } from './components/RequireRole'
import { Spinner } from './components/ui'
import { useAuth } from './lib/auth'
import Login from './pages/Login'
import Register from './pages/Register'
import PromoterHome from './pages/PromoterHome'

// The admin console (charts etc.) is split out so promoters never download it.
const AdminLayout = lazy(() => import('./pages/admin/AdminLayout'))
const Overview = lazy(() => import('./pages/admin/Overview'))
const Votes = lazy(() => import('./pages/admin/Votes'))
const Leaderboard = lazy(() => import('./pages/admin/Leaderboard'))
const Promoters = lazy(() => import('./pages/admin/Promoters'))
const DataTools = lazy(() => import('./pages/admin/DataTools'))
const Sponsors = lazy(() => import('./pages/admin/Sponsors'))
const Equipment = lazy(() => import('./pages/admin/Equipment'))
const Expenses = lazy(() => import('./pages/admin/Expenses'))

const Loading = () => <div className="py-32 grid place-items-center"><Spinner className="size-8" /></div>
const L = ({ children }: { children: ReactNode }) => <Suspense fallback={<Loading />}>{children}</Suspense>

function Home() {
  const { user, loading } = useAuth()
  if (loading) return <div className="min-h-screen grid place-items-center bg-mesh"><Spinner className="size-8" /></div>
  if (user?.role === 'ADMIN') return <Navigate to="/admin" replace />
  if (user?.role === 'PROMOTER') return <Navigate to="/app" replace />
  return <Navigate to="/login" replace />
}

export default function App() {
  return (
    <Routes>
      <Route path="/" element={<Home />} />
      <Route path="/login" element={<Login mode="promoter" />} />
      <Route path="/admin/login" element={<Login mode="admin" />} />
      <Route path="/register" element={<Register />} />
      <Route path="/app" element={<RequireRole role="PROMOTER"><PromoterHome /></RequireRole>} />
      <Route path="/admin" element={<RequireRole role="ADMIN"><L><AdminLayout /></L></RequireRole>}>
        <Route index element={<L><Overview /></L>} />
        <Route path="votes" element={<L><Votes /></L>} />
        <Route path="leaderboard" element={<L><Leaderboard /></L>} />
        <Route path="promoters" element={<L><Promoters /></L>} />
        <Route path="sponsors" element={<L><Sponsors /></L>} />
        <Route path="equipment" element={<L><Equipment /></L>} />
        <Route path="expenses" element={<L><Expenses /></L>} />
        <Route path="data" element={<L><DataTools /></L>} />
      </Route>
      <Route path="*" element={<Navigate to="/" replace />} />
    </Routes>
  )
}
