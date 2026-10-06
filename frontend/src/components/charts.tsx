import type { ReactNode } from 'react'

/** Shared Recharts styling (light theme): recessive axes/grid, text in ink tokens, series colors from the validated palette. */
export const SERIES = { counted: '#1f8fd0', duplicate: '#eb6834' }
export const AXIS = { stroke: '#6a7f89', fontSize: 11, tickLine: false, axisLine: false } as const
export const GRID = { stroke: '#e6eef4', strokeDasharray: '0', vertical: false } as const

type Payload = { name?: string; value?: number | string; color?: string; dataKey?: string | number }

export function ChartTooltip({ active, payload, label, labelFormatter }: {
  active?: boolean
  payload?: Payload[]
  label?: ReactNode
  labelFormatter?: (l: ReactNode) => ReactNode
}) {
  if (!active || !payload?.length) return null
  return (
    <div className="rounded-xl border border-line bg-white/95 backdrop-blur px-3 py-2 shadow-lg shadow-slate-900/10 text-xs">
      <p className="text-ink-2 mb-1">{labelFormatter ? labelFormatter(label) : label}</p>
      {payload.map((p) => (
        <div key={String(p.dataKey)} className="flex items-center gap-2">
          <span className="size-2 rounded-sm" style={{ background: p.color }} />
          <span className="text-ink-2">{p.name}</span>
          <span className="ml-auto pl-3 font-semibold text-ink tabular-nums">{p.value}</span>
        </div>
      ))}
    </div>
  )
}

export function Legend({ items }: { items: { label: string; color: string }[] }) {
  return (
    <div className="flex items-center gap-4 text-xs text-ink-2">
      {items.map((i) => (
        <span key={i.label} className="flex items-center gap-1.5">
          <span className="size-2.5 rounded-sm" style={{ background: i.color }} />
          {i.label}
        </span>
      ))}
    </div>
  )
}
