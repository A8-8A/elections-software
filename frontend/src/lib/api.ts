export class ApiError extends Error {
  status: number
  code: string
  fields?: Record<string, string>

  constructor(status: number, code: string, message: string, fields?: Record<string, string>) {
    super(message)
    this.status = status
    this.code = code
    this.fields = fields
  }
}

function readCookie(name: string): string | null {
  const match = document.cookie.split('; ').find((c) => c.startsWith(name + '='))
  return match ? decodeURIComponent(match.slice(name.length + 1)) : null
}

let csrfReady: Promise<void> | null = null

/** Makes sure the XSRF-TOKEN cookie exists before a state-changing request. */
export function ensureCsrf(force = false): Promise<void> {
  if (force || !csrfReady || !readCookie('XSRF-TOKEN')) {
    csrfReady = fetch('/api/auth/csrf', { credentials: 'same-origin' }).then(() => undefined)
  }
  return csrfReady
}

type Options = {
  method?: string
  body?: unknown
  signal?: AbortSignal
}

async function raw(path: string, opts: Options, retried = false): Promise<Response> {
  const method = opts.method ?? 'GET'
  const headers: Record<string, string> = {}
  let body: BodyInit | undefined
  if (opts.body instanceof FormData) {
    body = opts.body
  } else if (opts.body !== undefined) {
    headers['Content-Type'] = 'application/json'
    body = JSON.stringify(opts.body)
  }
  if (method !== 'GET') {
    await ensureCsrf()
    const token = readCookie('XSRF-TOKEN')
    if (token) headers['X-XSRF-TOKEN'] = token
  }
  const res = await fetch(path, { method, headers, body, credentials: 'same-origin', signal: opts.signal })
  // A missing/stale CSRF cookie produces a 403: refresh the token once and retry.
  if (res.status === 403 && method !== 'GET' && !retried) {
    const code = await res.clone().json().then((d) => d?.code, () => null)
    if (code === 'FORBIDDEN') {
      await ensureCsrf(true)
      return raw(path, opts, true)
    }
  }
  if (!res.ok) {
    let data: { code?: string; message?: string; fields?: Record<string, string> } = {}
    try {
      data = await res.json()
    } catch {
      /* not JSON */
    }
    // Session expired or account revoked: let the app send the user back to the sign-in page.
    if (res.status === 401 && data.code === 'UNAUTHENTICATED') window.dispatchEvent(new Event('session-expired'))
    throw new ApiError(res.status, data.code ?? 'ERROR', data.message ?? 'Something went wrong', data.fields)
  }
  return res
}

export async function api<T>(path: string, opts: Options = {}): Promise<T> {
  const res = await raw(path, opts)
  if (res.status === 204) return undefined as T
  return (await res.json()) as T
}

/** Downloads a file response (e.g. an Excel export) and saves it with the server-provided filename. */
export async function download(path: string, fallbackName: string): Promise<void> {
  const res = await raw(path, {})
  const disposition = res.headers.get('Content-Disposition') ?? ''
  const match = /filename="?([^";]+)"?/.exec(disposition)
  const blob = await res.blob()
  const url = URL.createObjectURL(blob)
  const a = document.createElement('a')
  a.href = url
  a.download = match?.[1] ?? fallbackName
  document.body.appendChild(a)
  a.click()
  a.remove()
  setTimeout(() => URL.revokeObjectURL(url), 1000)
}

export function errorMessage(e: unknown): string {
  if (e instanceof ApiError) return e.message
  if (e instanceof Error && e.name !== 'AbortError') return 'Network error. Check your connection and try again.'
  return 'Something went wrong'
}
