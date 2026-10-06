import { useState, type FormEvent } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { toast } from 'sonner'
import { Lock, Mail, ShieldCheck } from 'lucide-react'
import { AuthLayout } from '../components/AuthLayout'
import { Button, Field, Input } from '../components/ui'
import { api, ApiError, errorMessage } from '../lib/api'
import { useAuth } from '../lib/auth'
import type { SessionUser } from '../lib/types'

export default function Login({ mode }: { mode: 'promoter' | 'admin' }) {
  const isAdmin = mode === 'admin'
  const { setUser } = useAuth()
  const navigate = useNavigate()
  const [email, setEmail] = useState('')
  const [password, setPassword] = useState('')
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)
  const [needsVerification, setNeedsVerification] = useState(false)
  const [resending, setResending] = useState(false)

  async function submit(e: FormEvent) {
    e.preventDefault()
    setError(null)
    setNeedsVerification(false)
    setLoading(true)
    try {
      const res = await api<{ user: SessionUser }>(isAdmin ? '/api/admin/auth/login' : '/api/auth/login', {
        method: 'POST',
        body: { email, password },
      })
      setUser(res.user)
      navigate(isAdmin ? '/admin' : '/app', { replace: true })
    } catch (err) {
      setError(errorMessage(err))
      if (err instanceof ApiError && err.code === 'EMAIL_NOT_VERIFIED') setNeedsVerification(true)
    } finally {
      setLoading(false)
    }
  }

  async function resend() {
    setResending(true)
    try {
      const res = await api<{ message: string }>('/api/auth/resend-verification', { method: 'POST', body: { email } })
      toast.success(res.message)
    } catch (err) {
      toast.error(errorMessage(err))
    } finally {
      setResending(false)
    }
  }

  return (
    <AuthLayout
      title={isAdmin ? 'Admin sign in' : 'Welcome back'}
      subtitle={isAdmin ? 'Restricted to campaign administrators.' : 'Sign in to keep adding supporters.'}
      footer={
        isAdmin ? (
          <Link to="/login" className="text-ink-2 hover:text-ink">← Promoter sign in</Link>
        ) : (
          <div className="space-y-2">
            <p>New promoter? <Link to="/register" className="text-accent hover:underline font-medium">Request access</Link></p>
            <p><Link to="/admin/login" className="text-ink-3 hover:text-ink-2 text-xs inline-flex items-center gap-1"><ShieldCheck className="size-3.5" />Admin sign in</Link></p>
          </div>
        )
      }
    >
      <form onSubmit={submit} className="space-y-4" noValidate>
        <Field label="Email" htmlFor="email">
          <div className="relative">
            <Mail className="size-4 text-ink-3 absolute left-3.5 top-1/2 -translate-y-1/2" />
            <Input id="email" type="email" autoComplete="email" required value={email}
              onChange={(e) => setEmail(e.target.value)} className="pl-10" placeholder="you@example.com" />
          </div>
        </Field>
        <Field label="Password" htmlFor="password">
          <div className="relative">
            <Lock className="size-4 text-ink-3 absolute left-3.5 top-1/2 -translate-y-1/2" />
            <Input id="password" type="password" autoComplete="current-password" required value={password}
              onChange={(e) => setPassword(e.target.value)} className="pl-10" placeholder="••••••••" />
          </div>
        </Field>
        {error && (
          <div role="alert" className="rounded-xl border border-bad/30 bg-bad/10 px-3.5 py-2.5 text-sm text-red-700">
            {error}
            {needsVerification && (
              <button type="button" onClick={resend} disabled={resending}
                className="block mt-1.5 text-accent hover:underline font-medium cursor-pointer disabled:opacity-50">
                {resending ? 'Sending…' : 'Resend verification email'}
              </button>
            )}
          </div>
        )}
        <Button type="submit" size="lg" className="w-full" loading={loading} disabled={!email || !password}>
          Sign in
        </Button>
      </form>
    </AuthLayout>
  )
}
