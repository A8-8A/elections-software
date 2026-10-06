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
