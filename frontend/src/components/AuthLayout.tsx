import { motion } from 'framer-motion'
import type { ReactNode } from 'react'
import { Logo } from './ui'

export function AuthLayout({ title, subtitle, children, footer }: { title: string; subtitle?: string; children: ReactNode; footer?: ReactNode }) {
  return (
    <div className="min-h-screen bg-mesh grid lg:grid-cols-[1.05fr_1fr]">
      <div className="hidden lg:flex flex-col justify-between p-12 bg-white border-r border-line relative overflow-hidden">
        <div className="absolute inset-x-0 top-0 h-1.5 bg-gradient-to-r from-brand via-brand-cyan to-brand" />
        <Logo subtitle />
        <div className="relative z-10 flex flex-col items-center text-center">
          <img src="/brand/engineering-tarbawi.png" alt="Engineering Tarbawi" className="w-full max-w-md" />
          <p className="mt-8 max-w-sm text-ink-2 leading-relaxed">
            The private workspace for our promoter team. Log the supporters you reach, and watch the momentum build.
          </p>
        </div>
        <p className="text-xs text-ink-3">Access is limited to approved team members.</p>
        <div className="absolute -bottom-40 -right-40 size-[30rem] rounded-full bg-brand/15 blur-3xl" />
      </div>
      <div className="flex flex-col items-center justify-center p-4 sm:p-8">
        <motion.div
          initial={{ opacity: 0, y: 12 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ duration: 0.35, ease: 'easeOut' }}
          className="w-full max-w-md"
        >
          <div className="lg:hidden mb-6 flex flex-col items-center">
            <img src="/brand/engineering-tarbawi.png" alt="Engineering Tarbawi" className="w-56" />
          </div>
          <div className="glass rounded-3xl p-6 sm:p-8 relative overflow-hidden">
            <div className="absolute inset-x-0 top-0 h-1 bg-gradient-to-r from-brand to-brand-cyan" />
            <h1 className="text-2xl font-semibold tracking-tight">{title}</h1>
            {subtitle && <p className="text-sm text-ink-2 mt-1.5">{subtitle}</p>}
            <div className="mt-6">{children}</div>
          </div>
          {footer && <div className="mt-6 text-center text-sm text-ink-2">{footer}</div>}
        </motion.div>
      </div>
    </div>
  )
}
