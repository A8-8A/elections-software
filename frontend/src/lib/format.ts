const dateTime = new Intl.DateTimeFormat(undefined, { dateStyle: 'medium', timeStyle: 'short' })
const shortDate = new Intl.DateTimeFormat(undefined, { month: 'short', day: 'numeric' })

export const fmtDateTime = (iso: string | null) => (iso ? dateTime.format(new Date(iso)) : '—')
export const fmtShortDate = (iso: string) => shortDate.format(new Date(iso + (iso.length === 10 ? 'T00:00:00' : '')))

export function timeAgo(iso: string | null): string {
  if (!iso) return 'never'
  const s = Math.round((Date.now() - new Date(iso).getTime()) / 1000)
  if (s < 60) return 'just now'
  const m = Math.round(s / 60)
  if (m < 60) return `${m}m ago`
  const h = Math.round(m / 60)
  if (h < 24) return `${h}h ago`
  const d = Math.round(h / 24)
  return `${d}d ago`
}

export const fmtNum = (n: number) => n.toLocaleString()

/** Arabic-Indic (٠-٩) and Persian (۰-۹) digits -> ASCII, matching the server's phone handling. */
export const toAsciiDigits = (s: string) =>
  s.replace(/[٠-٩]/g, (d) => String(d.charCodeAt(0) - 0x0660)).replace(/[۰-۹]/g, (d) => String(d.charCodeAt(0) - 0x06f0))

export const phoneDigits = (s: string) => toAsciiDigits(s).replace(/\D/g, '')

const money = {
  USD: new Intl.NumberFormat(undefined, { style: 'currency', currency: 'USD', maximumFractionDigits: 2 }),
  LBP: new Intl.NumberFormat(undefined, { style: 'currency', currency: 'LBP', currencyDisplay: 'code', maximumFractionDigits: 0 }),
}

/** USD and LBP are always shown separately and never converted. */
export const fmtMoney = (amount: number | string, currency: 'USD' | 'LBP') => money[currency].format(Number(amount))

const dateOnly = new Intl.DateTimeFormat(undefined, { dateStyle: 'medium' })
export const fmtDate = (iso: string | null) => (iso ? dateOnly.format(new Date(iso.length === 10 ? iso + 'T00:00:00' : iso)) : '—')

/** Value for <input type="datetime-local"> in the browser's timezone. */
export function toLocalInput(d: Date): string {
  const pad = (n: number) => String(n).padStart(2, '0')
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}T${pad(d.getHours())}:${pad(d.getMinutes())}`
}

export const todayInput = () => toLocalInput(new Date()).slice(0, 10)
