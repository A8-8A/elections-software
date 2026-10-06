import { useState, type FormEvent } from 'react'
import { Link } from 'react-router-dom'
import { motion } from 'framer-motion'
import { MailCheck } from 'lucide-react'
import { AuthLayout } from '../components/AuthLayout'
import { Button, Field, Input } from '../components/ui'
import { api, ApiError, errorMessage } from '../lib/api'
import { phoneDigits } from '../lib/format'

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
  const [loading, setLoading] = useState(false)
  const [done, setDone] = useState(false)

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
    if (!validate()) return
    setLoading(true)
    try {
      const { confirm: _confirm, ...body } = form
      void _confirm
      await api('/api/auth/register', { method: 'POST', body })
      setDone(true)
    } catch (err) {
      if (err instanceof ApiError && err.fields) setErrors(err.fields as Partial<Record<keyof Form, string>>)
      setError(errorMessage(err))
    } finally {
      setLoading(false)
    }
  }

  if (done) {
    return (
      <AuthLayout title="Check your inbox" footer={<Link to="/login" className="text-accent hover:underline">Back to sign in</Link>}>
        <motion.div initial={{ scale: 0.9, opacity: 0 }} animate={{ scale: 1, opacity: 1 }} className="text-center space-y-4">
          <div className="mx-auto size-16 rounded-2xl bg-accent/15 grid place-items-center text-accent">
            <MailCheck className="size-8" />
          </div>
          <p className="text-ink-2 text-sm leading-relaxed">
            We sent a verification link to <span className="text-ink font-medium">{form.email}</span>.
            Verify your email, then an admin will review your request. You'll receive an email once you're approved.
          </p>
          <ol className="text-left text-sm space-y-2 bg-surface-2 rounded-xl p-4 border border-line">
            <li className="flex gap-2"><span className="text-good">✓</span> Account created</li>
            <li className="flex gap-2"><span className="text-ink-3">2</span> Verify your email</li>
            <li className="flex gap-2"><span className="text-ink-3">3</span> Wait for admin approval</li>
          </ol>
        </motion.div>
      </AuthLayout>
    )
  }

  return (
    <AuthLayout
      title="Request access"
      subtitle="Join the promoter team. An admin will approve your account."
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
        {error && <div role="alert" className="rounded-xl border border-bad/30 bg-bad/10 px-3.5 py-2.5 text-sm text-red-700">{error}</div>}
        <Button type="submit" size="lg" className="w-full" loading={loading}>Create account</Button>
      </form>
    </AuthLayout>
  )
}
