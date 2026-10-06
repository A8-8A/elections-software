import clsx from 'clsx'
import { Loader2 } from 'lucide-react'
import { forwardRef, type ButtonHTMLAttributes, type InputHTMLAttributes, type ReactNode, type SelectHTMLAttributes, type TextareaHTMLAttributes } from 'react'

type ButtonProps = ButtonHTMLAttributes<HTMLButtonElement> & {
  variant?: 'primary' | 'secondary' | 'ghost' | 'danger' | 'success'
  size?: 'sm' | 'md' | 'lg'
  loading?: boolean
  icon?: ReactNode
}

export function Button({ variant = 'primary', size = 'md', loading, icon, className, children, disabled, ...rest }: ButtonProps) {
  return (
    <button
      {...rest}
      disabled={disabled || loading}
      className={clsx(
        'inline-flex items-center justify-center gap-2 rounded-xl font-medium transition-all duration-150 select-none',
        'focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-accent disabled:opacity-50 disabled:cursor-not-allowed',
        'active:scale-[0.98] cursor-pointer',
        size === 'sm' && 'h-8 px-3 text-sm',
        size === 'md' && 'h-10 px-4 text-sm',
        size === 'lg' && 'h-12 px-6 text-base',
        variant === 'primary' && 'bg-gradient-to-r from-accent-2 to-accent text-white shadow-lg shadow-accent/20 hover:brightness-110',
        variant === 'secondary' && 'bg-surface-2 text-ink border border-line hover:bg-surface-3',
        variant === 'ghost' && 'text-ink-2 hover:text-ink hover:bg-surface-2',
        variant === 'danger' && 'bg-bad/15 text-red-300 border border-bad/30 hover:bg-bad/25',
        variant === 'success' && 'bg-good/15 text-green-300 border border-good/30 hover:bg-good/25',
        className,
      )}
    >
      {loading ? <Loader2 className="size-4 animate-spin" /> : icon}
      {children}
    </button>
  )
}

const fieldBase =
  'w-full rounded-xl bg-surface-2 border border-line px-3.5 text-sm text-ink placeholder:text-ink-3 ' +
  'transition-colors focus:outline-none focus:border-accent focus:ring-4 focus:ring-accent/15 disabled:opacity-60'

export const Input = forwardRef<HTMLInputElement, InputHTMLAttributes<HTMLInputElement> & { invalid?: boolean }>(
  function Input({ className, invalid, ...rest }, ref) {
    return <input ref={ref} {...rest} className={clsx(fieldBase, 'h-11', invalid && 'border-bad/70', className)} />
  },
)

export function Select({ className, children, ...rest }: SelectHTMLAttributes<HTMLSelectElement>) {
  return (
    <select {...rest} className={clsx(fieldBase, 'h-11 pr-8 appearance-none bg-no-repeat cursor-pointer', className)}
      style={{
        backgroundImage:
          "url(\"data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' viewBox='0 0 24 24' fill='none' stroke='%237c8197' stroke-width='2.5'%3E%3Cpath d='M6 9l6 6 6-6'/%3E%3C/svg%3E\")",
        backgroundPosition: 'right 0.85rem center',
      }}>
      {children}
    </select>
  )
}

export function Textarea({ className, ...rest }: TextareaHTMLAttributes<HTMLTextAreaElement>) {
  return <textarea {...rest} className={clsx(fieldBase, 'py-2.5 min-h-24 resize-y', className)} />
}

export function Field({ label, error, hint, children, htmlFor }: { label: string; error?: string; hint?: string; children: ReactNode; htmlFor?: string }) {
  return (
    <div className="space-y-1.5">
      <label htmlFor={htmlFor} className="block text-xs font-medium text-ink-2 uppercase tracking-wide">{label}</label>
      {children}
      {error ? <p className="text-xs text-red-300">{error}</p> : hint ? <p className="text-xs text-ink-3">{hint}</p> : null}
    </div>
  )
}

export function Card({ className, children }: { className?: string; children: ReactNode }) {
  return <div className={clsx('glass rounded-2xl', className)}>{children}</div>
}

export function Badge({ tone = 'neutral', children, className }: { tone?: 'neutral' | 'good' | 'warn' | 'bad' | 'accent' | 'info'; children: ReactNode; className?: string }) {
  return (
    <span
      className={clsx(
        'inline-flex items-center gap-1 rounded-full px-2 py-0.5 text-[11px] font-medium border whitespace-nowrap',
        tone === 'neutral' && 'bg-surface-3 border-line text-ink-2',
        tone === 'good' && 'bg-good/10 border-good/30 text-green-300',
        tone === 'warn' && 'bg-warn/10 border-warn/30 text-amber-300',
        tone === 'bad' && 'bg-bad/10 border-bad/30 text-red-300',
        tone === 'accent' && 'bg-accent/10 border-accent/30 text-violet-300',
        tone === 'info' && 'bg-series-1/10 border-series-1/30 text-sky-300',
        className,
      )}
    >
      {children}
    </span>
  )
}

export function Spinner({ className }: { className?: string }) {
  return <Loader2 className={clsx('animate-spin text-ink-3', className ?? 'size-6')} />
}

export function EmptyState({ icon, title, text }: { icon: ReactNode; title: string; text?: string }) {
  return (
    <div className="flex flex-col items-center justify-center text-center py-14 px-6">
      <div className="size-12 rounded-2xl bg-surface-3 grid place-items-center text-ink-3 mb-3">{icon}</div>
      <p className="font-medium">{title}</p>
      {text && <p className="text-sm text-ink-3 mt-1 max-w-sm">{text}</p>}
    </div>
  )
}

export function Logo({ className }: { className?: string }) {
  return (
    <div className={clsx('flex items-center gap-2.5', className)}>
      <img src="/favicon.svg" alt="" className="size-8" />
      <span className="font-semibold tracking-tight">Campaign HQ</span>
    </div>
  )
}
