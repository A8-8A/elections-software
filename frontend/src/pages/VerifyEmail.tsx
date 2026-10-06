import { useEffect, useRef, useState } from 'react'
import { Link, useSearchParams } from 'react-router-dom'
import { CheckCircle2, XCircle } from 'lucide-react'
import { AuthLayout } from '../components/AuthLayout'
import { Spinner } from '../components/ui'
import { api, errorMessage } from '../lib/api'

export default function VerifyEmail() {
  const [params] = useSearchParams()
  const token = params.get('token')
  const [state, setState] = useState<'loading' | 'ok' | 'error'>(token ? 'loading' : 'error')
  const [message, setMessage] = useState(token ? '' : 'This verification link is missing its token.')
  const started = useRef(false)

  useEffect(() => {
    if (!token || started.current) return
    started.current = true
    api<{ message: string }>('/api/auth/verify-email', { method: 'POST', body: { token } })
      .then((res) => { setState('ok'); setMessage(res.message) })
      .catch((err) => { setState('error'); setMessage(errorMessage(err)) })
  }, [token])

  return (
    <AuthLayout title="Email verification" footer={<Link to="/login" className="text-accent hover:underline">Go to sign in</Link>}>
      <div className="text-center py-4 space-y-4">
        {state === 'loading' && <><Spinner className="size-10 mx-auto" /><p className="text-ink-2 text-sm">Verifying your email…</p></>}
        {state === 'ok' && (
          <>
            <CheckCircle2 className="size-14 text-good mx-auto" />
            <p className="text-ink">{message}</p>
            <p className="text-ink-3 text-sm">We'll email you as soon as an admin approves your account.</p>
          </>
        )}
        {state === 'error' && (
          <>
            <XCircle className="size-14 text-bad mx-auto" />
            <p className="text-ink-2">{message}</p>
          </>
        )}
      </div>
    </AuthLayout>
  )
}
