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
        variant === 'primary' && 'bg-accent text-white shadow-md shadow-accent/25 hover:bg-[#0f6a9c]',
        variant === 'secondary' && 'bg-surface text-ink border border-line shadow-sm hover:bg-surface-2',
        variant === 'ghost' && 'text-ink-2 hover:text-ink hover:bg-surface-3',
        variant === 'danger' && 'bg-bad/10 text-red-700 border border-bad/25 hover:bg-bad/15',
        variant === 'success' && 'bg-good/10 text-green-700 border border-good/25 hover:bg-good/15',
        className,
      )}
    >
      {loading ? <Loader2 className="size-4 animate-spin" /> : icon}
      {children}
    </button>
  )
}

const fieldBase =
  'w-full rounded-xl bg-surface border border-line px-3.5 text-sm text-ink placeholder:text-ink-3 ' +
  'transition-colors focus:outline-none focus:border-accent-2 focus:ring-4 focus:ring-accent-2/20 disabled:opacity-60'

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
      {error ? <p className="text-xs text-red-700">{error}</p> : hint ? <p className="text-xs text-ink-3">{hint}</p> : null}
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
        tone === 'good' && 'bg-good/10 border-good/25 text-green-700',
        tone === 'warn' && 'bg-warn/15 border-warn/35 text-amber-800',
        tone === 'bad' && 'bg-bad/10 border-bad/25 text-red-700',
        tone === 'accent' && 'bg-accent-2/15 border-accent-2/40 text-accent',
        tone === 'info' && 'bg-brand-cyan/15 border-brand-cyan/40 text-accent',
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

export function Logo({ className, variant = 'light', subtitle = false }: { className?: string; variant?: 'light' | 'dark'; subtitle?: boolean }) {
  return (
    <div className={clsx('flex items-center gap-2.5', className)}>
      <img src="/brand/tarbawi-mark.png" alt="" className="size-9 shrink-0" />
      <div className="leading-tight">
        <span className={clsx('block font-semibold tracking-tight', variant === 'dark' ? 'text-white' : 'text-ink')}>Engineering Tarbawi</span>
        {subtitle && (
          <span dir="rtl" lang="ar" className={clsx('block text-[11px]', variant === 'dark' ? 'text-white/60' : 'text-ink-2')}>
            التعبئة التربوية
          </span>
        )}
      </div>
    </div>
  )
}
