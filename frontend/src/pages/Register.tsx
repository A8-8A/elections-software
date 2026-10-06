import { useState, type FormEvent } from 'react'
import { Link, useNavigate } from 'react-router-dom'
import { toast } from 'sonner'
import { AuthLayout } from '../components/AuthLayout'
import { Button, Field, Input } from '../components/ui'
import { api, ApiError, errorMessage } from '../lib/api'
import { useAuth } from '../lib/auth'
import { phoneDigits } from '../lib/format'
import type { SessionUser } from '../lib/types'

type Form = { firstName: string; lastName: string; email: string; phone: string; password: string; confirm: string }

function passwordStrength(p: string): { score: number; label: string } {
  let score = 0
  if (p.length >= 8) score++
  if (p.length >= 12) score++
  if (/[A-Z]/.test(p) && /[a-z]/.test(p)) score++
  if (/\d/.test(p)) score++
  if (/[^A-Za-z0-9]/.test(p)) score++
  const labels = ['Too weak', 'Weak', 'Fair', 'Good', 'Strong', 'Excellent']
  return { score, label: labels[score] }
}

export default function Register() {
  const [form, setForm] = useState<Form>({ firstName: '', lastName: '', email: '', phone: '', password: '', confirm: '' })
  const [errors, setErrors] = useState<Partial<Record<keyof Form, string>>>({})
  const [error, setError] = useState<string | null>(null)
  const [exists, setExists] = useState(false)
  const [loading, setLoading] = useState(false)
  const { setUser } = useAuth()
  const navigate = useNavigate()

  const set = (k: keyof Form) => (e: React.ChangeEvent<HTMLInputElement>) => setForm({ ...form, [k]: e.target.value })
  const strength = passwordStrength(form.password)

  function validate(): boolean {
    const errs: Partial<Record<keyof Form, string>> = {}
    if (!form.firstName.trim()) errs.firstName = 'Required'
    if (!form.lastName.trim()) errs.lastName = 'Required'
    if (!/^\S+@\S+\.\S+$/.test(form.email)) errs.email = 'Enter a valid email'
    if (phoneDigits(form.phone).length < 6) errs.phone = 'Enter a valid phone number'
    if (form.password.length < 8) errs.password = 'At least 8 characters'
    else if (!/[A-Za-z]/.test(form.password) || !/\d/.test(form.password)) errs.password = 'Use letters and numbers'
    if (form.confirm !== form.password) errs.confirm = 'Passwords do not match'
    setErrors(errs)
    return Object.keys(errs).length === 0
  }

  async function submit(e: FormEvent) {
    e.preventDefault()
    setError(null)
    setExists(false)
    if (!validate()) return
    setLoading(true)
    try {
      const { confirm: _confirm, ...body } = form
      void _confirm
      const res = await api<{ user: SessionUser }>('/api/auth/register', { method: 'POST', body })
      setUser(res.user)
      toast.success(`Welcome to the team, ${form.firstName.trim()}!`)
      navigate('/app', { replace: true })
    } catch (err) {
      if (err instanceof ApiError && err.fields) setErrors(err.fields as Partial<Record<keyof Form, string>>)
      setError(errorMessage(err))
      setExists(err instanceof ApiError && err.code === 'ACCOUNT_EXISTS')
    } finally {
      setLoading(false)
    }
  }

  return (
    <AuthLayout
      title="Create your account"
      subtitle="Join the promoter team and start adding supporters right away."
      footer={<>Already have an account? <Link to="/login" className="text-accent hover:underline font-medium">Sign in</Link></>}
    >
      <form onSubmit={submit} className="space-y-4" noValidate>
        <div className="grid grid-cols-2 gap-3">
          <Field label="First name" htmlFor="fn" error={errors.firstName}>
            <Input id="fn" autoComplete="given-name" value={form.firstName} onChange={set('firstName')} invalid={!!errors.firstName} maxLength={80} />
          </Field>
          <Field label="Last name" htmlFor="ln" error={errors.lastName}>
            <Input id="ln" autoComplete="family-name" value={form.lastName} onChange={set('lastName')} invalid={!!errors.lastName} maxLength={80} />
          </Field>
        </div>
        <Field label="Email" htmlFor="em" error={errors.email}>
          <Input id="em" type="email" autoComplete="email" value={form.email} onChange={set('email')} invalid={!!errors.email} placeholder="you@example.com" />
        </Field>
        <Field label="Phone number" htmlFor="ph" error={errors.phone}>
          <Input id="ph" type="tel" autoComplete="tel" value={form.phone} onChange={set('phone')} invalid={!!errors.phone} placeholder="+961 71 123 456" maxLength={32} />
        </Field>
        <Field label="Password" htmlFor="pw" error={errors.password}>
          <Input id="pw" type="password" autoComplete="new-password" value={form.password} onChange={set('password')} invalid={!!errors.password} maxLength={72} />
          {form.password && (
            <div className="flex items-center gap-2 pt-1">
              <div className="flex-1 flex gap-1">
                {[0, 1, 2, 3, 4].map((i) => (
                  <div key={i} className={`h-1 flex-1 rounded-full transition-colors ${i < strength.score ? (strength.score < 3 ? 'bg-warn' : 'bg-good') : 'bg-surface-3'}`} />
                ))}
              </div>
              <span className="text-[11px] text-ink-3 w-16 text-right">{strength.label}</span>
            </div>
          )}
        </Field>
        <Field label="Confirm password" htmlFor="pw2" error={errors.confirm}>
          <Input id="pw2" type="password" autoComplete="new-password" value={form.confirm} onChange={set('confirm')} invalid={!!errors.confirm} maxLength={72} />
        </Field>
        {error && (
          <div role="alert" className="rounded-xl border border-bad/30 bg-bad/10 px-3.5 py-2.5 text-sm text-red-700">
            {error}
            {exists && <Link to="/login" className="block mt-1.5 font-medium text-accent hover:underline">Go to sign in →</Link>}
          </div>
        )}
        <Button type="submit" size="lg" className="w-full" loading={loading}>Create account & start</Button>
      </form>
    </AuthLayout>
  )
}
